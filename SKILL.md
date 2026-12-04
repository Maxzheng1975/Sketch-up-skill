---
name: sketchup-modeler
description: 驱动本机 SketchUp Pro 软件自动建模并输出 .skp 文件。当用户要求创建、修改或参数化生成 SketchUp 模型、建筑体块、墙体与门窗洞、楼板、屋顶、组件、材质，或要求把自然语言建筑描述转成 .skp 时使用。通过 Ruby API 在 SketchUp 主进程中执行建模脚本，经本地任务队列提交并回收结果。
agent_created: true
---

# SketchUp Modeler

## Overview

在本机 SketchUp Pro 中通过 Ruby API 自动建模，产出可继续编辑的 `.skp` 文件。
建模脚本在 SketchUp 主进程内执行，因此结果就是原生 SketchUp 几何体（组、面、材质），
不是外部导入的网格。

## Prerequisites

- 本机安装 SketchUp Pro（2021 实测通过；其他版本需验证 Ruby API 差异）。
- 桥接插件 `plugins/wb_sketchup_bridge.rb` 与 `plugins/wb_bridge_config.rb` 已置于
  SketchUp 用户插件目录，且 `wb_bridge_config.rb` 中的 `SKILL_DIR` 指向本 Skill 安装目录。
- **SketchUp 必须已启动并进入主界面**（欢迎页阶段不加载插件、不运行定时器）。
  若欢迎页挡住，需手动选一个模板进入；建议在
  `窗口 → 系统设置 → 常规 → 启动` 中取消“显示欢迎窗口”。
- 插件加载后会在队列目录写入 `_bridge_loaded.txt` 作为就绪标志，
  提交任务前先确认该标志存在。

## Workflow

1. **确认环境**：检查 `_bridge_loaded.txt` 是否存在；不存在则提示用户先打开 SketchUp
   并进入主界面，不要盲目提交任务。
2. **编写 Ruby 建模脚本**：按用户需求生成 Ruby 代码，长度单位统一为**毫米**。
   优先使用 `scripts/su_helper.rb` 提供的图元封装。脚本里**不要**自己 `require` 辅助库——
   `submit_job.py` 会在提交时自动注入 `load` 辅助库与状态路径 `$WB_JOB_STATUS`。
3. **提交任务**：调用 `scripts/submit_job.py`，用 `--file` 传入脚本或用 `--code` 直接传代码，
   等待返回的 JSON 结果。脚本末尾必须调用 `SUHelper.finish(model, out_path)`，
   它会保存 `.skp` 并回写成功状态，否则任务会一直处于 running 直到超时。
4. **核验与汇报**：读取结果中的 `skp` 路径，确认文件存在，向用户说明生成了什么。
   若返回 `ok: false`，把 `error` 与 `backtrace` 作为修复依据重写脚本再试一次。
5. **保留模型**：任务完成后 SketchUp 保持打开，用户可直接在软件里查看、旋转、继续编辑。

## Modelling Script Template

```ruby
# encoding: utf-8
# su_helper 由 submit_job.py 自动加载，无需在此 require

model = Sketchup.active_model
entities = model.active_entities
entities.clear!

concrete = SUHelper.material(model, 'Concrete', [190, 190, 185])
SUHelper.box(entities, [0, 0, 0], [12000, 8000, 300], 'Slab', concrete)
SUHelper.wall(entities, [0, 0, 300], [12000, 0, 300], 3000, 200,
              [{ 'at' => 3000, 'width' => 1800, 'height' => 2200, 'sill' => 0 }],
              'South Wall', concrete)

SUHelper.finish(model, 'C:/path/to/model.skp', 'walls' => 1)
```

## Helper API

定义于 `scripts/su_helper.rb`：

- `SUHelper.box(entities, origin, size, name, material)` — 矩形实体，`origin`/`size` 为 `[x,y,z]` 毫米数组。
- `SUHelper.wall(entities, start_xy, end_xy, height, thickness, openings, name, material)` —
  墙体，`openings` 为 `[{'at'=>沿墙距离, 'width'=>洞宽, 'height'=>洞高, 'sill'=>窗台高}]`。
- `SUHelper.prism(entities, outline, height, name, material)` — 多边形拉伸体。
- `SUHelper.material(model, name, rgb, alpha)` — 创建/复用材质。
- `SUHelper.finish(model, out_path, extra)` — **必须调用**，保存 `.skp` 并写成功状态。
- `SUHelper.abort(message)` — 写失败状态。

更多原生 API 片段见 `references/api_reference.md`。

## Troubleshooting

- **任务一直 running / 超时**：SketchUp 未进入主界面，或桥接插件未加载。检查
  `_bridge_loaded.txt` 与队列目录的 `_bridge_error.log`。
- **返回语法错误**：Ruby 字符串用 ASCII 直引号；中文注释保留 `# encoding: utf-8` 首行；
  SketchUp 的 Face 反转方法是 `reverse!` 而非 `reverse`。
- **模型是空的**：确认 `entities.clear!` 之后确实添加了图元，且最后调用了 `SUHelper.finish`。
- **脚本改了但行为没变**：`submit_job.py` 每次提交都会 `load` 最新辅助库，无需重启 SketchUp。

## Resources

- `scripts/submit_job.py` — 任务提交器（路径自动探测）。
- `scripts/su_helper.rb` — 建模辅助库。
- `scripts/example_model.rb` — 最简示例。
- `references/api_reference.md` — SketchUp Ruby API 速查。
- `plugins/` — SketchUp 桥接插件及路径配置。

---

Author: 郑釜 (Zheng Fu) · MIT License
