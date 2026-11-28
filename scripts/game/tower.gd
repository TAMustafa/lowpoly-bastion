extends Node3D
## A placed tower: rotating head, targeting, firing. Projectiles are spawned by the main scene.

const Defs = preload("res://scripts/data/defs.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Effects = preload("res://scripts/game/effects.gd")

var main
var type_id := ""
var def: Dictionary
var tier := 0
var cell := Vector2i.ZERO
var high := false
var target_mode := "first"
var invested := 0
var built_phase := 0
var damage_dealt := 0.0

var _cooldown := 0.0
var _base := MeshInstance3D.new()
var _head := Node3D.new()
var _head_mesh := MeshInstance3D.new()
var _marker := MeshInstance3D.new()
var _bob := randf() * TAU

func setup(p_type: String, p_cell: Vector2i, p_high: bool, p_main: Node, phase: int) -> void:
	type_id = p_type
	def = Defs.TOWERS[p_type]
	cell = p_cell
	high = p_high
	main = p_main
	built_phase = phase
	invested = int(def["tiers"][0]["cost"])

func _ready() -> void:
	add_child(_base)
	add_child(_head)
	_head.add_child(_head_mesh)
	_marker.mesh = MeshFactory.upgrade_marker()
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)
	_refresh_meshes()
	Effects.pop_in(self)

func stats() -> Dictionary:
	return def["tiers"][tier]

func max_tier() -> int:
	return def["tiers"].size() - 1

func get_range() -> float:
	return Defs.effective_range(float(stats()["range"]), high)

func upgrade_cost() -> int:
	return -1 if tier >= max_tier() else int(def["tiers"][tier + 1]["cost"])

func upgrade() -> void:
	tier += 1
	invested += int(stats()["cost"])
	_refresh_meshes()
	Effects.pop_in(self, 0.3)

func _refresh_meshes() -> void:
	_base.mesh = MeshFactory.tower_base(type_id, tier)
	_head_mesh.mesh = MeshFactory.tower_head(type_id, tier)
	_head.position.y = MeshFactory.tower_head_y(type_id, tier)
	_marker.position.y = _head.position.y + 1.6

## Gold marker floating above the tower while its next upgrade is affordable.
func set_upgrade_hint(on: bool) -> void:
	_marker.visible = on

func _process(delta: float) -> void:
	if _marker.visible:
		_bob += delta * 3.0
		_marker.position.y = _head.position.y + 1.6 + sin(_bob) * 0.15
		_marker.rotation.y += delta * 2.0

func next_stats() -> Dictionary:
	return {} if tier >= max_tier() else def["tiers"][tier + 1]

func next_range() -> float:
	var n := next_stats()
	return get_range() if n.is_empty() else Defs.effective_range(float(n["range"]), high)

func muzzle() -> Vector3:
	var fwd := _head.global_transform.basis.z
	return _head.global_position + fwd * (0.9 if def["projectile"] == "shell" else 0.5) + Vector3(0, 0.45, 0)

func _physics_process(delta: float) -> void:
	_cooldown -= delta
	var tgt: Variant = Targeting.pick(main.enemies, global_position, get_range(), target_mode)
	if tgt == null:
		return
	var d: Vector3 = tgt.global_position - global_position
	var want := atan2(d.x, d.z)
	_head.rotation.y = lerp_angle(_head.rotation.y, want, minf(1.0, 14.0 * delta))
	if _cooldown <= 0.0 and absf(angle_difference(_head.rotation.y, want)) < 0.35:
		_cooldown = 1.0 / float(stats()["rate"])
		main.fire_projectile(self, tgt)
		_head_mesh.position.z = -0.18
		var tw := create_tween()
		tw.tween_property(_head_mesh, "position:z", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
