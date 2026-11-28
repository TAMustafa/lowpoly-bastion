extends Node3D
## Bolts and orbs home in on their target; shells fly a ballistic arc to a predicted point and explode.
## Damage is delivered through Combat with the tower's stats snapshot from the moment of firing.

const Effects = preload("res://scripts/game/effects.gd")

var combat
var tower
var stats: Dictionary = {}
var kind := "bolt"
var damage := 0.0
var damage_type := "physical"
var speed := 20.0
var mesh: Mesh

var _target: Variant = null
var _target_pos := Vector3.ZERO
var _start := Vector3.ZERO
var _flight := 1.0
var _arc := 1.0
var _t := 0.0

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if kind != "shell":
		add_child(Effects.trail(Color(0.8, 0.55, 1.0) if kind == "orb" else Color(1.0, 0.95, 0.8)))

func launch_homing(from: Vector3, target: Variant) -> void:
	position = from
	_target = target
	_target_pos = target.aim_point()

func launch_ballistic(from: Vector3, land: Vector3) -> void:
	position = from
	_start = from
	_target_pos = land
	var dist := Vector2(land.x - from.x, land.z - from.z).length()
	_flight = maxf(0.3, dist / speed)
	_arc = 1.2 + 0.25 * dist

func _physics_process(delta: float) -> void:
	if kind == "shell":
		_update_shell(delta)
	else:
		_update_homing(delta)

func _update_homing(delta: float) -> void:
	var alive: bool = is_instance_valid(_target) and not _target.dead
	if alive:
		_target_pos = _target.aim_point()
	var to := _target_pos - position
	var d := to.length()
	var step := speed * delta
	if d <= step + 0.1:
		if alive:
			combat.on_projectile_hit(_target, tower, kind, damage, stats, damage_type)
		queue_free()
		return
	position += to / d * step
	if d > 0.01 and absf(to.normalized().dot(Vector3.UP)) < 0.99:
		look_at(position + to, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)

func _update_shell(delta: float) -> void:
	_t += delta
	var k := minf(_t / _flight, 1.0)
	var p := _start.lerp(_target_pos, k)
	p.y += _arc * 4.0 * k * (1.0 - k)
	position = p
	rotation.x += delta * 6.0
	if k >= 1.0:
		combat.explode(_target_pos, float(stats.get("splash", 0.0)), damage, damage_type, tower, stats)
		queue_free()
