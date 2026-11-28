extends RefCounted
## Fire-and-forget juice: particle bursts, floating text, shockwave rings.

static var _meshes := {}
static var _shrink: Curve

static func clear_cache() -> void:
	_meshes.clear()
	_shrink = null

## Particle chunk mesh per color/size, shared by all bursts.
static func _chunk(color: Color, size: float) -> BoxMesh:
	var key := "%s_%.3f" % [color.to_html(), size]
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = Vector3.ONE * size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		mat.vertex_color_use_as_albedo = true
		m.material = mat
		_meshes[key] = m
	return _meshes[key]

static func _shrink_curve() -> Curve:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0, 1))
		_shrink.add_point(Vector2(1, 0))
	return _shrink

## spread = cone half-angle around straight up; emit_radius spawns particles across an area (e.g. a blast radius).
static func burst(parent: Node, pos: Vector3, color: Color, amount: int = 12, speed: float = 4.0, size: float = 0.18,
		life: float = 0.6, spread: float = 35.0, emit_radius: float = 0.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.mesh = _chunk(color, size)
	p.direction = Vector3.UP
	p.spread = spread
	if emit_radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = emit_radius
		p.emission_ring_inner_radius = 0.0
		p.emission_ring_height = 0.1
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -16, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	p.scale_amount_curve = _shrink_curve()
	# CPUParticles3D emits on creation by default (in world space). Disable it until it sits at the
	# impact point, otherwise the burst spawns at the world origin.
	p.emitting = false
	parent.add_child(p)
	p.global_position = pos
	p.restart()
	parent.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

static func explosion(parent: Node, pos: Vector3, radius: float) -> void:
	# Fire and debris spawn across the damaged area and rise in a narrow cone, so the effect stays
	# inside the blast instead of skidding a tile away along the ground.
	var r := radius * 0.5
	burst(parent, pos + Vector3(0, 0.25, 0), Color(1.0, 0.6, 0.2), 18, 5.5, 0.22, 0.45, 18.0, r)
	burst(parent, pos + Vector3(0, 0.15, 0), Color(0.35, 0.33, 0.32), 10, 4.0, 0.28, 0.5, 22.0, r * 0.7)
	shockwave(parent, pos, radius, Color(1, 0.8, 0.4, 0.7))

static func popup(parent: Node, pos: Vector3, text: String, color: Color, size: int = 72) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.4, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

static func shockwave(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	t.material = m
	mi.mesh = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.15, 0)
	mi.scale = Vector3(0.2, 0.3, 0.2)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)

static func pop_in(node: Node3D, duration: float = 0.35) -> void:
	node.scale = Vector3(0.3, 0.3, 0.3)
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector3.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Jagged lightning bolt through the given points; fades out quickly.
static func lightning(parent: Node, points: Array[Vector3], color: Color) -> void:
	if points.size() < 2:
		return
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var prev := a
		var steps := 5
		for k in range(1, steps + 1):
			var p := a.lerp(b, float(k) / steps)
			if k < steps:
				p += Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			im.surface_add_vertex(prev)
			im.surface_add_vertex(p)
			prev = p
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	for p in points.slice(1):
		burst(parent, p, color.lightened(0.3), 5, 2.5, 0.08, 0.25, 70.0)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(mi.queue_free)

static func frost_pulse(parent: Node, pos: Vector3, radius: float, freezing: bool) -> void:
	var c := Color(0.85, 0.97, 1.0, 0.8) if freezing else Color(0.5, 0.85, 1.0, 0.7)
	shockwave(parent, pos, radius, c)
	burst(parent, pos + Vector3(0, 0.4, 0), Color(0.85, 0.95, 1.0), 12, 2.0, 0.1, 0.6, 80.0, radius * 0.6)

## Burning ground patch (visual only; Combat applies the damage). Fades after `life` seconds.
static func fire_patch(parent: Node, pos: Vector3, radius: float, life: float) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.05, 0)
	var disc := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.04
	m.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.4, 0.1, 0.45)
	m.material = mat
	disc.mesh = m
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var flames := flame_stream(0.0)
	flames.direction = Vector3.UP
	flames.spread = 15.0
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	flames.emission_ring_axis = Vector3.UP
	flames.emission_ring_radius = radius * 0.8
	flames.emission_ring_inner_radius = 0.0
	flames.emission_ring_height = 0.05
	flames.initial_velocity_min = 0.8
	flames.initial_velocity_max = 1.6
	flames.amount = 18
	root.add_child(flames)
	flames.emitting = true
	var tw := root.create_tween()
	tw.tween_interval(life - 0.5)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(root.queue_free)
	return root

## Continuous flame jet along local +Z (toggle `emitting`). length = how far the flames reach.
static func flame_stream(length: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 40
	p.lifetime = 0.45
	p.mesh = _chunk(Color(1.0, 0.55, 0.15), 0.22)
	p.direction = Vector3(0, 0, 1)
	p.spread = 14.0
	var v := maxf(length, 1.0) / 0.45
	p.initial_velocity_min = v * 0.8
	p.initial_velocity_max = v
	p.gravity = Vector3(0, 2.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.scale_amount_curve = _shrink_curve()
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.5))
	grad.set_color(1, Color(0.9, 0.2, 0.05))
	p.color_ramp = grad
	return p

## Short fading trail for fast projectiles (attach as a child; emits in world space).
static func trail(color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.18
	p.mesh = _chunk(color, 0.09)
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.2
	p.scale_amount_curve = _shrink_curve()
	p.emitting = true
	return p
