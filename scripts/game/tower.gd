extends Node3D
## A placed tower: tiers I–III, then a choice of two specializations (level IV).
## Picks targets and drives its attack style; damage delivery lives in Combat.
## Attack styles: projectile, chain, pulse (frost), cone (flame), beam, income (no attack).

const Defs = preload("res://scripts/data/defs.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Effects = preload("res://scripts/game/effects.gd")

const BEAM_RAMP_TIME := 3.0
const PATCH_INTERVAL := 2.0

var combat
var type_id := ""
var def: Dictionary
var tier := 0          ## 0..2 = tiers I–III
var spec := ""         ## specialization id once chosen (level IV)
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
var _beam_target: Variant = null
var _beam_time := 0.0
var _beam: MeshInstance3D
var _flames: CPUParticles3D
var _patch_cd := 0.0
var _stun_t := 0.0
static var _stun_overlay: StandardMaterial3D
static var _sabotage_overlay: StandardMaterial3D

func setup(p_type: String, p_cell: Vector2i, p_high: bool, p_combat, phase: int) -> void:
	type_id = p_type
	def = Defs.TOWERS[p_type]
	cell = p_cell
	high = p_high
	combat = p_combat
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

# ---------------------------------------------------------------- stats & upgrades

## 0..3 (3 = specialized).
func level() -> int:
	return tier + (1 if spec != "" else 0)

func stats() -> Dictionary:
	return def["specs"][spec] if spec != "" else def["tiers"][tier]

func display_name() -> String:
	return String(stats().get("name", def["name"]))

func attack() -> String:
	return String(stats().get("attack", def["attack"]))

func projectile_kind() -> String:
	return String(stats().get("projectile", def.get("projectile", "")))

func hits_air() -> bool:
	return bool(def["hits_air"]) and attack() != "cone"

func uses_targeting() -> bool:
	return attack() in ["projectile", "chain", "beam", "cone"]

func range_of(s: Dictionary) -> float:
	return Defs.effective_range(float(s["range"]), high)

func get_range() -> float:
	return range_of(stats())

## Cost of the next tier, or -1 if the next step is a specialization (or nothing).
func upgrade_cost() -> int:
	return int(def["tiers"][tier + 1]["cost"]) if spec == "" and tier < def["tiers"].size() - 1 else -1

func needs_spec() -> bool:
	return spec == "" and tier == def["tiers"].size() - 1 and def.has("specs")

## Cheapest available next step (tier or specialization), -1 when fully upgraded.
func next_cost() -> int:
	if upgrade_cost() > 0:
		return upgrade_cost()
	if needs_spec():
		var best := -1
		for id in def["specs"]:
			var c := int(def["specs"][id]["cost"])
			best = c if best < 0 else mini(best, c)
		return best
	return -1

func next_stats() -> Dictionary:
	return def["tiers"][tier + 1] if upgrade_cost() > 0 else {}

func spec_options() -> Array:
	var out := []
	if needs_spec():
		for id in def["specs"]:
			var s: Dictionary = def["specs"][id]
			out.append({"id": id, "name": s["name"], "desc": s["desc"], "cost": int(s["cost"])})
	return out

## Range after the next tier or the given specialization (for the gold preview ring).
func next_range(spec_id: String = "") -> float:
	if spec_id != "":
		return range_of(def["specs"][spec_id])
	var n := next_stats()
	return get_range() if n.is_empty() else range_of(n)

func upgrade() -> void:
	tier += 1
	invested += int(stats()["cost"])
	_on_level_changed()

func specialize(spec_id: String) -> void:
	spec = spec_id
	invested += int(stats()["cost"])
	_on_level_changed()

func _on_level_changed() -> void:
	_refresh_meshes()
	_drop_beam()
	Effects.pop_in(self, 0.3)

func _refresh_meshes() -> void:
	_base.mesh = MeshFactory.tower_base(type_id, level(), spec)
	_head_mesh.mesh = MeshFactory.tower_head(type_id, level(), spec)
	_head.position.y = MeshFactory.tower_head_y(type_id, level())
	_marker.position.y = _head.position.y + 1.6

## Gold marker floating above the tower while its next upgrade is affordable.
func set_upgrade_hint(on: bool) -> void:
	_marker.visible = on

func muzzle() -> Vector3:
	var fwd := _head.global_transform.basis.z
	return _head.global_position + fwd * (0.9 if projectile_kind() == "shell" else 0.5) + Vector3(0, 0.45, 0)

func facing() -> Vector3:
	return _head.global_transform.basis.z

# ---------------------------------------------------------------- per-frame

func _process(delta: float) -> void:
	if _marker.visible:
		_bob += delta * 3.0
		_marker.position.y = _head.position.y + 1.6 + sin(_bob) * 0.15
		_marker.rotation.y += delta * 2.0

## Knocked out (frozen by the Frost Wyrm, or bombed by a Sapper): no attacks for `duration` seconds.
func stun(duration: float, sabotaged: bool = false) -> void:
	if _stun_overlay == null:
		_stun_overlay = StandardMaterial3D.new()
		_stun_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_stun_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stun_overlay.albedo_color = Color(0.7, 0.9, 1.0, 0.6)
		_sabotage_overlay = _stun_overlay.duplicate()
		_sabotage_overlay.albedo_color = Color(0.15, 0.1, 0.08, 0.6)
	_stun_t = maxf(_stun_t, duration)
	var ov := _sabotage_overlay if sabotaged else _stun_overlay
	_base.material_overlay = ov
	_head_mesh.material_overlay = ov
	_set_flames(false)
	_drop_beam()

func is_stunned() -> bool:
	return _stun_t > 0.0

func _physics_process(delta: float) -> void:
	if _stun_t > 0.0:
		_stun_t -= delta
		if _stun_t <= 0.0:
			_base.material_overlay = null
			_head_mesh.material_overlay = null
		return
	_cooldown -= delta
	match attack():
		"income":
			return
		"pulse":
			_update_pulse()
		"beam":
			_update_beam(delta)
		"cone":
			_update_cone(delta)
		_:
			_update_shooter(delta)

func _pick() -> Variant:
	return Targeting.pick(combat.enemies, global_position, get_range(), target_mode, hits_air())

func _aim(target: Variant, delta: float) -> bool:
	var d: Vector3 = target.global_position - global_position
	var want := atan2(d.x, d.z)
	_head.rotation.y = lerp_angle(_head.rotation.y, want, minf(1.0, 14.0 * delta))
	return absf(angle_difference(_head.rotation.y, want)) < 0.35

func _rate() -> float:
	return maxf(float(stats()["rate"]), 0.01)

func _update_shooter(delta: float) -> void:
	var tgt: Variant = _pick()
	if tgt == null:
		return
	if _aim(tgt, delta) and _cooldown <= 0.0:
		_cooldown = 1.0 / _rate()
		if attack() == "chain":
			combat.chain(self, tgt)
		else:
			combat.fire(self, tgt)
		_recoil()

func _update_pulse() -> void:
	if _cooldown > 0.0:
		return
	if Targeting.all_in_range(combat.enemies, global_position, get_range(), hits_air()).is_empty():
		return
	_cooldown = 1.0 / _rate()
	combat.pulse(self)
	_head_mesh.scale = Vector3(1.25, 0.8, 1.25)
	var tw := create_tween()
	tw.tween_property(_head_mesh, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _update_cone(delta: float) -> void:
	var tgt: Variant = _pick()
	_set_flames(tgt != null)
	if tgt == null:
		return
	_aim(tgt, delta)
	if _cooldown <= 0.0:
		_cooldown = 1.0 / _rate()
		combat.cone(self)
	if float(stats().get("patch_dps", 0.0)) > 0.0:
		_patch_cd -= delta
		if _patch_cd <= 0.0:
			_patch_cd = PATCH_INTERVAL
			combat.add_fire_patch(self, tgt.global_position)

## Continuous beam: damage per second ramps up while it holds the same target.
func _update_beam(delta: float) -> void:
	var keep: bool = _beam_target != null and Targeting.can_target(_beam_target, hits_air()) \
		and Targeting.in_range(_beam_target, global_position, get_range())
	if not keep:
		_drop_beam()
		_beam_target = _pick()
		if _beam_target == null:
			return
	_aim(_beam_target, delta)
	_beam_time += delta
	var ramp := lerpf(1.0, float(stats().get("ramp", 1.0)), minf(_beam_time / BEAM_RAMP_TIME, 1.0))
	combat.beam_tick(self, _beam_target, float(stats()["damage"]) * ramp * delta)
	_draw_beam(muzzle(), _beam_target.aim_point(), ramp)

func _drop_beam() -> void:
	_beam_target = null
	_beam_time = 0.0
	if _beam:
		_beam.visible = false

func _draw_beam(from: Vector3, to: Vector3, ramp: float) -> void:
	if _beam == null:
		_beam = MeshInstance3D.new()
		_beam.mesh = MeshFactory.beam_mesh(def["damage_type"])
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.top_level = true
		add_child(_beam)
	var dir := to - from
	var length := dir.length()
	if length < 0.01:
		return
	_beam.visible = true
	var width := 0.6 + 0.5 * (ramp - 1.0) / maxf(float(stats().get("ramp", 1.0)) - 1.0, 0.01)
	var basis := Basis(Quaternion(Vector3.UP, dir / length))
	_beam.global_transform = Transform3D(basis * Basis.from_scale(Vector3(width, length, width)), from + dir * 0.5)

func _set_flames(on: bool) -> void:
	if _flames == null:
		if not on:
			return
		_flames = Effects.flame_stream(get_range())
		_flames.position = Vector3(0, 0.45, 0.5)
		_head.add_child(_flames)
	_flames.emitting = on

func _recoil() -> void:
	_head_mesh.position.z = -0.18
	var tw := create_tween()
	tw.tween_property(_head_mesh, "position:z", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
