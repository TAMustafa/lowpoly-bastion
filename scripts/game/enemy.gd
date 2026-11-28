extends Node3D
## A creep walking the path. Emits died / leaked exactly once, then frees itself.

const Damage = preload("res://scripts/core/damage.gd")

signal died(enemy: Node3D)
signal leaked(enemy: Node3D)

static var _bar_material: ShaderMaterial
static var _bar_mesh: QuadMesh

var type_id := ""
var max_hp := 1.0
var hp := 1.0
var speed := 2.0
var armor := 0.0
var bounty := 0
var lives_cost := 1
var unit_scale := 1.0
var wave := 0
var waypoints: Array[Vector3] = []
var wp_index := 1
var progress := 0.0
var dead := false

var _body := MeshInstance3D.new()
var _bar := MeshInstance3D.new()
var _bob := 0.0
var _hit_tween: Tween

static func clear_cache() -> void:
	_bar_material = null
	_bar_mesh = null

func setup(id: String, def: Dictionary, hp_mult: float, speed_mult: float, path: Array[Vector3], mesh: Mesh) -> void:
	type_id = id
	max_hp = float(def["hp"]) * hp_mult
	hp = max_hp
	speed = float(def["speed"]) * speed_mult
	armor = float(def["armor"])
	bounty = int(def["bounty"])
	lives_cost = int(def["lives"])
	unit_scale = float(def["scale"])
	waypoints = path
	wp_index = 1
	position = waypoints[0]
	_body.mesh = mesh
	_body.scale = Vector3.ONE * unit_scale
	_bob = randf() * TAU

func _ready() -> void:
	add_child(_body)
	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = load("res://shaders/health_bar.gdshader")
		_bar_mesh = QuadMesh.new()
		_bar_mesh.size = Vector2(1.0, 0.14)
		_bar_mesh.material = _bar_material
	_bar.mesh = _bar_mesh
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position = Vector3(0, 1.75 * unit_scale + 0.1, 0)
	_bar.visible = false
	add_child(_bar)
	if waypoints.size() > 1:
		var d := waypoints[1] - waypoints[0]
		rotation.y = atan2(d.x, d.z)

func _physics_process(delta: float) -> void:
	if dead:
		return
	var remaining := speed * delta
	var dir := Vector3.ZERO
	while remaining > 0.0 and wp_index < waypoints.size():
		var target := waypoints[wp_index]
		var to := Vector3(target.x - position.x, 0.0, target.z - position.z)
		var dist := to.length()
		if dist > 0.0001:
			dir = to / dist
		if dist <= remaining:
			position = Vector3(target.x, position.y, target.z)
			remaining -= dist
			progress += dist
			wp_index += 1
		else:
			position += dir * remaining
			progress += remaining
			remaining = 0.0
	if dir != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, 10.0 * delta))
	_bob += delta * speed * 3.2
	_body.position.y = absf(sin(_bob)) * 0.12 * unit_scale
	_body.rotation.z = sin(_bob) * 0.08
	if wp_index >= waypoints.size():
		dead = true
		leaked.emit(self)
		queue_free()

func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.7 * unit_scale, 0)

## Where this enemy will be after `t` seconds, following the path (used to lead cannon shots).
func position_after(t: float) -> Vector3:
	var pos := global_position
	var remaining := speed * t
	var i := wp_index
	while remaining > 0.0 and i < waypoints.size():
		var target := waypoints[i]
		var to := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
		var dist := to.length()
		if dist <= remaining:
			pos = Vector3(target.x, pos.y, target.z)
			remaining -= dist
			i += 1
		else:
			pos += to / dist * remaining
			remaining = 0.0
	return pos

func take_damage(amount: float, damage_type: String) -> float:
	if dead:
		return 0.0
	var dealt := minf(Damage.compute(amount, damage_type, armor), hp)
	hp -= dealt
	_bar.visible = true
	_bar.set_instance_shader_parameter("fill", clampf(hp / max_hp, 0.0, 1.0))
	_body.scale = Vector3(1.15, 0.85, 1.15) * unit_scale
	if _hit_tween and _hit_tween.is_valid():
		_hit_tween.kill()
	_hit_tween = create_tween()
	_hit_tween.tween_property(_body, "scale", Vector3.ONE * unit_scale, 0.12)
	if hp <= 0.001:
		dead = true
		died.emit(self)
		queue_free()
	return dealt
