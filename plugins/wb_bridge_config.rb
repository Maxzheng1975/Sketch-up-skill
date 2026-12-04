# frozen_string_literal: true
# Bridge path configuration.
# Edit SKILL_DIR to the folder where you installed the sketchup-modeler Skill.
# Default assumes WorkBuddy's standard user-skill location on Windows.
module WBBridgeConfig
  # 修改为你的实际 Skill 安装目录（SKILL.md 所在文件夹）
  SKILL_DIR = ENV['WB_SKILL_DIR'] || File.join(
    ENV['USERPROFILE'] || 'C:/Users/Default',
    '.workbuddy', 'skills', 'sketchup-modeler'
  ).gsub('\\', '/')

  QUEUE = File.join(SKILL_DIR, 'queue')
  HELPER = File.join(SKILL_DIR, 'scripts', 'su_helper.rb')
end
