# su_helper.rb - bridge between WorkBuddy Ruby jobs and the SketchUp Ruby API.
# Encoding: UTF-8
require 'sketchup.rb'
require 'json'
require 'fileutils'

module SUHelper
  STATUS = ENV['SU_STATUS_FILE']

  def self.status_path
    STATUS
  end

  def self.write_report(hash)
    path = STATUS || $WB_JOB_STATUS
    File.write(path, JSON.generate(hash)) if path
    puts JSON.generate(hash)
  end

  def self.log(message)
    File.open(STATUS + '.log', 'a') { |f| f.puts(message.to_s) } if STATUS
    puts message.to_s
  end

  # Save the active model and report success.
  def self.finish(model, out_path, extra = {})
    out_path = File.expand_path(out_path)
    FileUtils.mkdir_p(File.dirname(out_path))
    model.save(out_path)
    write_report({ 'ok' => true, 'skp' => out_path }.merge(extra))
    true
  end

  # Report failure without raising.
  def self.abort(message)
    write_report({ 'ok' => false, 'error' => message.to_s })
    false
  end

  # Schedule a modelling job after SketchUp has fully initialised.
  # Wrap all modelling code inside the block.
  def self.job(delay = 0.8, &block)
    UI.start_timer(delay, false) do
      begin
        block.call
      rescue Exception => e
        write_report({
          'ok' => false,
          'error' => e.message,
          'backtrace' => (e.backtrace || []).first(8)
        })
      end
    end
  end

  # ---- Primitive helpers (all lengths in millimetres) ----

  # Add a rectangular solid. Returns the group.
  def self.box(entities, origin, size, name = nil, material = nil)
    x, y, z = origin
    sx, sy, sz = size
    pts = [
      Geom::Point3d.new(x, y, z),
      Geom::Point3d.new(x + sx, y, z),
      Geom::Point3d.new(x + sx, y + sy, z),
      Geom::Point3d.new(x, y + sy, z)
    ]
    group = entities.add_group
    face = group.entities.add_face(pts)
    face = face.reverse! if face && face.normal.z < 0
    face.pushpull(sz) if face
    group.name = name if name
    group.material = material if material && group.respond_to?(:material=)
    group
  end

  # Add a wall with optional rectangular openings.
  # start/end: [x,y,z] of wall centreline base. openings: [{at:, width:, height:, sill:}]
  def self.wall(entities, start_xy, end_xy, height, thickness, openings = [], name = nil, material = nil)
    x1, y1, z1 = start_xy
    x2, y2, z2 = end_xy
    dx, dy = x2 - x1, y2 - y1
    length = Math.sqrt(dx * dx + dy * dy)
    return nil if length <= 0
    ux, uy = dx / length, dy / length
    nx, ny = -uy, ux
    t = thickness / 2.0

    outer = [
      Geom::Point3d.new(x1 - nx * t, y1 - ny * t, z1),
      Geom::Point3d.new(x2 - nx * t, y2 - ny * t, z1),
      Geom::Point3d.new(x2 + nx * t, y2 + ny * t, z1),
      Geom::Point3d.new(x1 + nx * t, y1 + ny * t, z1)
    ]
    group = entities.add_group
    gents = group.entities
    face = gents.add_face(outer)
    face = face.reverse! if face && face.normal.z < 0
    face.pushpull(height) if face

    openings.each do |op|
      cx = x1 + ux * op['at'].to_f
      cy = y1 + uy * op['at'].to_f
      w = op['width'].to_f
      h = op['height'].to_f
      sill = op['sill'].to_f
      pts = [
        Geom::Point3d.new(cx - ux * w / 2.0 - nx * (t + 1), cy - uy * w / 2.0 - ny * (t + 1), z1 + sill),
        Geom::Point3d.new(cx + ux * w / 2.0 - nx * (t + 1), cy + uy * w / 2.0 - ny * (t + 1), z1 + sill),
        Geom::Point3d.new(cx + ux * w / 2.0 + nx * (t + 1), cy + uy * w / 2.0 + ny * (t + 1), z1 + sill),
        Geom::Point3d.new(cx - ux * w / 2.0 + nx * (t + 1), cy - uy * w / 2.0 + ny * (t + 1), z1 + sill)
      ]
      cut = gents.add_face(pts)
      cut = cut.reverse! if cut && cut.normal.z < 0
      cut.pushpull(h) if cut
    end

    group.name = name if name
    group.material = material if material && group.respond_to?(:material=)
    group
  end

  # Add a solid prism extruded from a polygon outline.
  def self.prism(entities, outline, height, name = nil, material = nil)
    pts = outline.map { |p| Geom::Point3d.new(p[0], p[1], p[2] || 0) }
    group = entities.add_group
    face = group.entities.add_face(pts)
    face = face.reverse! if face && face.normal.z < 0
    face.pushpull(height) if face
    group.name = name if name
    group.material = material if material && group.respond_to?(:material=)
    group
  end

  def self.material(model, name, rgb, alpha = 1.0)
    mat = model.materials[name] || model.materials.add(name)
    mat.color = Sketchup::Color.new(rgb[0], rgb[1], rgb[2])
    mat.alpha = alpha
    mat
  end
end
