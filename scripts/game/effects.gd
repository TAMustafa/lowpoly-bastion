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
