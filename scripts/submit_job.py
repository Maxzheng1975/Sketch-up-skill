#!/usr/bin/env python3
"""Submit a Ruby modelling job to a running SketchUp instance.

The Skill generates Ruby code, this script drops it into a local queue that a
SketchUp plugin polls, then waits for the JSON status report.

Usage:
    python submit_job.py --code "Sketchup.active_model..."
    python submit_job.py --file path/to/job.rb [--timeout 90]

Paths are auto-detected relative to this script's location, so the repository
works after being cloned anywhere. Override with environment variables:
    WB_SKILL_DIR   - skill root (default: parent of this script's folder)
    WB_QUEUE_DIR   - queue directory (default: <skill_root>/queue)
"""
import argparse
import json
import os
import subprocess
import sys
import time
import uuid

SKILL_DIR = os.environ.get(
    "WB_SKILL_DIR",
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
QUEUE = os.environ.get("WB_QUEUE_DIR", os.path.join(SKILL_DIR, "queue"))
HELPER = os.path.join(SKILL_DIR, "scripts", "su_helper.rb")


def parse_args():
    p = argparse.ArgumentParser(description="Submit a Ruby job to SketchUp.")
    src = p.add_mutually_exclusive_group(required=True)
    src.add_argument("--code", help="Ruby code to execute in SketchUp")
    src.add_argument("--file", help="Path to a .rb file to execute")
    p.add_argument("--timeout", type=float, default=90.0)
    p.add_argument("--launch", action="store_true",
                   help="Launch SketchUp.exe if it is not running")
    p.add_argument("--sketchup", default=None,
                   help="Path to SketchUp.exe (used only with --launch)")
    p.add_argument("--keep-job", action="store_true",
                   help="Keep submitted job/status files for debugging")
    return p.parse_args()


def sketchup_running():
    try:
        out = subprocess.check_output(
            ["tasklist", "/FI", "IMAGENAME eq SketchUp.exe", "/NH"],
            text=True, encoding="utf-8", errors="ignore", timeout=10)
        return "SketchUp.exe" in out
    except Exception:
        return False


def find_sketchup():
    candidates = [
        r"C:\Program Files\SketchUp\SketchUp 2021\SketchUp.exe",
        r"C:\Program Files\SketchUp\SketchUp 2022\SketchUp.exe",
        r"C:\Program Files\SketchUp\SketchUp 2023\SketchUp.exe",
        r"C:\Program Files\SketchUp\SketchUp 2024\SketchUp.exe",
        r"C:\Program Files\SketchUp\SketchUp 2025\SketchUp.exe",
        r"C:\Program Files\SketchUp\SketchUp 2026\SketchUp.exe",
    ]
    for path in candidates:
        if os.path.isfile(path):
            return path
    return None


def main():
    args = parse_args()
    os.makedirs(QUEUE, exist_ok=True)

    if args.file:
        with open(args.file, "r", encoding="utf-8") as handle:
            code = handle.read()
    else:
        code = args.code

    job_id = time.strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:6]
    job_path = os.path.join(QUEUE, "job-" + job_id + ".rb")
    status_path = os.path.join(QUEUE, "job-" + job_id + ".status.json")
    with open(job_path, "w", encoding="utf-8") as handle:
        handle.write("# encoding: utf-8\n")
        handle.write("$WB_JOB_STATUS = '%s'\n" % status_path.replace("\\", "/"))
        handle.write("load '%s'\n" % HELPER.replace("\\", "/"))
        handle.write(code)

    if not sketchup_running():
        if not args.launch:
            _cleanup(job_path, status_path, args.keep_job)
            print(json.dumps({"ok": False,
                              "error": "SketchUp is not running. Start it and enter "
                                       "the modelling view, or use --launch."},
                             ensure_ascii=False))
            return 2
        exe = args.sketchup or find_sketchup()
        if not exe:
            _cleanup(job_path, status_path, args.keep_job)
            print(json.dumps({"ok": False,
                              "error": "SketchUp.exe not found. Pass --sketchup."},
                             ensure_ascii=False))
            return 3
        try:
            subprocess.Popen([exe], close_fds=True)
        except Exception as exc:
            _cleanup(job_path, status_path, args.keep_job)
            print(json.dumps({"ok": False, "error": "Cannot launch SketchUp: " + str(exc)},
                             ensure_ascii=False))
            return 3

    deadline = time.time() + args.timeout
    result = None
    while time.time() < deadline:
        if os.path.exists(status_path):
            try:
                with open(status_path, "r", encoding="utf-8", errors="replace") as handle:
                    data = json.loads(handle.read().strip())
                if data.get("state") != "running":
                    result = data
                    break
            except (ValueError, OSError):
                pass
        time.sleep(0.5)

    if result is None:
        result = {"ok": False,
                  "error": "Timed out waiting for SketchUp. Check that the bridge "
                           "plugin is loaded and SketchUp is in the modelling view."}
    _cleanup(job_path, status_path, args.keep_job)
    print(json.dumps(result, ensure_ascii=False))
    return 0 if result.get("ok") else 5


def _cleanup(job_path, status_path, keep):
    if keep:
        return
    for path in (job_path, status_path):
        try:
            os.remove(path)
        except OSError:
            pass


if __name__ == "__main__":
    sys.exit(main())
