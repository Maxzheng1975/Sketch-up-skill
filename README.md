# SketchUp Skill

> 用自然语言驱动本机 SketchUp 自动建模，产出可继续编辑的原生 `.skp` 文件。

作者：郑釜（建筑师 · 小红书「建筑师的生活美学」）

一个 WorkBuddy Skill + SketchUp 桥接插件的组合。你用中文描述建筑需求，Skill 生成 Ruby 建模脚本，通过本地任务队列交给正在运行的 SketchUp 执行，模型直接出现在软件里。

![SketchUp Pro](https://img.shields.io/badge/SketchUp-Pro%202021-blue)
![Python](https://img.shields.io/badge/Python-3.8%2B-green)
![License](https://img.shields.io/badge/license-MIT-orange)

## 它能做什么

- 参数化生成建筑体块、楼板、墙体（带门窗洞）、屋顶、柱子、多边形拉伸体
- 自动赋材质、命名组件，输出原生 SketchUp 几何体（不是导入的网格）
- 保存为 `.skp`，模型保留在 SketchUp 里可继续手工编辑
- 全程无需手动点菜单，一次安装后由 AI 直接驱动

## 工作原理

```
自然语言需求
   ↓
WorkBuddy 生成 Ruby 建模脚本
   ↓
submit_job.py 写入本地队列
   ↓
SketchUp 内的桥接插件轮询到任务 → 在软件进程内执行 Ruby
   ↓
模型保存为 .skp，状态 JSON 回报给调用方
```

建模脚本在 SketchUp 主进程内执行，所以拿到的是地道的原生模型。

## 安装

### 1. 安装 Skill

把整个 `sketchup-modeler/` 目录放到 WorkBuddy 的用户技能目录：

```
~/.workbuddy/skills/sketchup-modeler/
```

即本仓库根目录复制到该路径下。

### 2. 安装桥接插件

把 `plugins/wb_sketchup_bridge.rb` 复制到 SketchUp 的用户插件目录，例如：

```
C:\Users\<你的用户名>\AppData\Roaming\SketchUp\SketchUp 2021\SketchUp\Plugins\
```

然后打开 `plugins/wb_bridge_config.rb`，把 `SKILL_DIR` 改成你实际的 Skill 路径（默认已按标准安装位置设好）。

### 3. 进入软件主界面

启动 SketchUp 后需要**手动选一个模板进入建模界面**——欢迎页阶段不会加载插件。建议在
`窗口 → 系统设置 → 常规 → 启动` 里取消「显示欢迎窗口」，以后就不用再点。

插件加载后会在队列目录写入 `_bridge_loaded.txt`，看到它即表示就绪。

## 使用

安装好之后，直接对 WorkBuddy 说：

> 帮我建一个 12m×8m 的单层小住宅，墙厚 200mm，层高 3000mm，南墙开一个 1800×2200 的门洞和一扇窗。

Skill 会自动完成建模并汇报 `.skp` 路径。

也可以手动提交任务：

```bash
python scripts/submit_job.py --file my_house.rb --timeout 60
```

## 脚本怎么写

长度单位统一用**毫米**。核心 API：

```ruby
model = Sketchup.active_model
entities = model.active_entities
entities.clear!

SUHelper.box(entities, [0, 0, 0], [12000, 8000, 300], '楼板')
SUHelper.wall(entities, [0, 0, 300], [12000, 0, 300], 3000, 200,
              [{ 'at' => 3000, 'width' => 1800, 'height' => 2200, 'sill' => 0 }],
              '南墙')

SUHelper.finish(model, 'C:/path/to/house.skp')   # 必须调用：保存 + 回报状态
```

详见 `references/api_reference.md`。

## 已知限制

- Windows + SketchUp Pro 2021 实测通过；其他版本需自行验证 Ruby API 差异。
- `-RubyStartup` 命令行参数在部分版本的欢迎页下失效，因此采用插件轮询队列的方式。
- 同一时刻只有一个 SketchUp 实例处理队列。

## 目录结构

```
sketchup-modeler/
├── SKILL.md                    # WorkBuddy Skill 定义
├── scripts/
│   ├── submit_job.py           # 任务提交器（Python）
│   ├── su_helper.rb            # 建模辅助库（Ruby）
│   ├── example_model.rb        # 最简示例
│   └── run_sketchup.py         # 旧版命令行启动器（备用）
├── references/
│   └── api_reference.md        # SketchUp Ruby API 速查
├── plugins/
│   ├── wb_sketchup_bridge.rb   # SketchUp 桥接插件
│   └── wb_bridge_config.rb     # 路径配置
└── queue/                      # 运行时任务队列（自动生成）
```

## License

MIT © 郑釜
