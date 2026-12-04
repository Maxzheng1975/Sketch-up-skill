# SketchUp Ruby API 速查（建模用）

## 单位与坐标

- SketchUp 内部长度单位是**英寸**，但 Ruby API 接受以毫米表示的数值；
  用 `Geom::Point3d.new(x_mm, y_mm, z_mm)` 传毫米值。
- 建筑建模统一用毫米：层高 3000、墙厚 200、门洞 900×2100。
- Z 轴向上；XY 为平面。`face.normal` 判断朝向，拉伸前确保法线方向正确。

## 基础图元

```ruby
ents = Sketchup.active_model.active_entities

# 矩形面 + 拉伸
pts = [[0,0,0], [4000,0,0], [4000,3000,0], [0,3000,0]].map { |p| Geom::Point3d.new(*p) }
face = ents.add_face(pts)
face.pushpull(300)              # 正值为沿法线方向

# 分组（便于命名与后续编辑）
group = ents.add_group
gents = group.entities
gents.add_face(pts).pushpull(300)
group.name = 'Floor Slab'

# 圆形柱
circle = gents.add_circle(Geom::Point3d.new(0,0,0), Z_AXIS, 150, 24)
gents.add_face(circle).pushpull(3000)
```

## 材质

```ruby
mat = model.materials['Concrete'] || model.materials.add('Concrete')
mat.color = Sketchup::Color.new(190, 190, 185)
mat.alpha = 1.0
group.material = mat
```

## 标签（原图层）

```ruby
tag = model.tags.add('Structure')   # 2021 以前是 model.layers.add
group.tag = tag
```

## 组件

```ruby
defs = model.definitions
comp = defs.add('Door')
comp.entities.add_face(pts).pushpull(50)
ents.add_component_instance(comp, Geom::Transformation.new([x, y, z]))
```

## 相机与视图

```ruby
view = Sketchup.active_model.active_view
view.camera.set(Geom::Point3d.new(15000, -12000, 9000),
                Geom::Vector3d.new(0, 0, -1),
                Geom::Vector3d.new(0, 1, 0))
view.zoom_extents
```

## 保存与导出

```ruby
model.save('C:/path/to/model.skp')
model.export('C:/path/to/view.png')     # Pro 支持导出当前视图为 PNG
```

## 常见坑

- `entities.clear!` 会清空当前模型的全部图元，执行前确认不需要保留既有内容。
- `add_face` 返回 `nil` 说明点不共面或自相交，需检查点序。
- `pushpull` 的符号取决于面法线方向；用 `face.reverse` 调整。
- 脚本被复制到队列目录执行，必须用绝对路径 `require` 辅助库，
  不要用 `require_relative '../su_helper'`。
- 脚本末尾必须调用 `SUHelper.finish`，否则插件会一直认为任务在运行。
