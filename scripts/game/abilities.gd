extends Node
## Player abilities (Meteor Strike, Time Freeze, Barricade): unlock checks, cooldowns and effects.
## The main scene handles aiming; this module validates and executes casts.

const Defs = preload("res://scripts/data/defs.gd")
const Effects = preload("res://scripts/game/effects.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const BarricadeScript = preload("res://scripts/game/barricade.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const Damage = preload("res://scripts/core/damage.gd")

const METEOR_FALL := 0.6

var combat
var world: Node3D
var barricades: Array = []
var rig: Node
var wave := 0           ## current wave number (meteor damage scales with it)
var unlock_all := false ## debug/bot: ignore star requirements

var _cooldown := {}

func setup(p_combat, p_world: Node3D, p_barricades: Array, p_rig: Node) -> void:
	combat = p_combat
	world = p_world
	barricades = p_barricades
	rig = p_rig
	reset()

func reset() -> void:
	for id in Defs.ABILITY_ORDER:
		_cooldown[id] = 0.0

func is_unlocked(id: String) -> bool:
	return unlock_all or Game.total_stars() >= int(Defs.ABILITIES[id]["unlock_stars"])

func is_ready(id: String) -> bool:
	return is_unlocked(id) and float(_cooldown[id]) <= 0.0

func remaining(id: String) -> float:
	return maxf(float(_cooldown[id]), 0.0)

## HUD state: one dict per ability.
func states() -> Array:
	var out := []
	for id in Defs.ABILITY_ORDER:
		var d: Dictionary = Defs.ABILITIES[id]
		var state := "ready" if is_ready(id) else ("locked" if not is_unlocked(id) else "cooldown")
		out.append({"id": id, "name": d["name"], "short": d["short"], "key": d["key"], "state": state, "remaining": remaining(id),
			"fraction": 1.0 - remaining(id) / float(d["cooldown"]), "unlock": int(d["unlock_stars"]), "desc": d["desc"]})
	return out

func _physics_process(delta: float) -> void:
	for id in _cooldown:
		if _cooldown[id] > 0.0:
			_cooldown[id] -= delta

## Executes an ability. `pos` is the aimed point (ignored by Time Freeze). Returns false if not allowed.
func cast(id: String, pos: Vector3 = Vector3.ZERO) -> bool:
	if not is_ready(id):
		return false
	var d: Dictionary = Defs.ABILITIES[id]
	match id:
		"meteor":
			_meteor(pos, float(d["radius"]), float(d["damage"]) + float(d["damage_per_wave"]) * wave)
		"freeze":
			_freeze(float(d["duration"]))
		"barricade":
			var b := BarricadeScript.new()
			b.setup(float(d["hp"]), float(d["duration"]))
			world.add_child(b)
			b.global_position = pos
			barricades.append(b)
			b.finished.connect(func(x): barricades.erase(x))
			Audio.play("build", 0.8)
	_cooldown[id] = float(d["cooldown"])
	return true

func _meteor(pos: Vector3, radius: float, amount: float) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = MeshFactory.meteor()
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(rock)
	rock.add_child(Effects.trail(Color(1.0, 0.6, 0.2)))
	var start := pos + Vector3(10, 26, 8)
	rock.global_position = start
	Effects.shockwave(world, pos, radius, Color(1.0, 0.45, 0.2, 0.5))
	var tw := rock.create_tween()
	tw.tween_property(rock, "global_position", pos, METEOR_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		rock.queue_free()
		_meteor_impact(pos, radius, amount))
	Audio.play("orb", 0.5)

func _meteor_impact(pos: Vector3, radius: float, amount: float) -> void:
	var s := {"burn": 25.0, "burn_time": 3.0}
	for e in Targeting.all_in_range(combat.enemies, pos, radius, true):
		var dist := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length()
		combat.hit(e, null, amount * Damage.splash_falloff(dist, radius), s, "fire")
	Effects.explosion(world, pos, radius)
	Effects.burst(world, pos + Vector3(0, 0.5, 0), Color(1.0, 0.75, 0.3), 30, 9.0, 0.3, 0.7, 30.0, radius * 0.5)
	if rig:
		rig.add_shake(0.7)
	Audio.play("explosion", 0.7)

func _freeze(duration: float) -> void:
	for e in combat.enemies:
		if is_instance_valid(e) and not e.dead:
			e.status.apply_freeze(duration * (0.5 if e.is_boss else 1.0))
			Effects.burst(world, e.aim_point(), Color(0.8, 0.95, 1.0), 5, 2.0, 0.12, 0.5, 80.0)
	Audio.play("frost", 0.8)
	if rig:
		rig.add_shake(0.2)
