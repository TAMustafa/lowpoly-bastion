extends Node
## All damage delivery: projectiles, splash, frost pulses, chain lightning, flame cones, beams,
## burning ground patches, the War Banner buff and Gold Mine income. Towers decide *when* to attack;
## Combat decides *what gets hit* and applies damage + status effects, effects and sound.

const Damage = preload("res://scripts/core/damage.gd")
const Defs = preload("res://scripts/data/defs.gd")
const Palette = preload("res://scripts/core/palette.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Effects = preload("res://scripts/game/effects.gd")
const ProjectileScript = preload("res://scripts/game/projectile.gd")

const PATCH_RADIUS := 1.4
const PATCH_TIME := 4.0
const CLUSTER_RADIUS := 1.3
const CLUSTER_DAMAGE := 0.4
## Hits at least this big (or 25% of the target's max HP) show a floating damage number.
const BIG_HIT := 30.0
const DAMAGE_COLORS := {
	"physical": Color(1.0, 0.95, 0.85), "explosive": Color(1.0, 0.65, 0.3), "fire": Color(1.0, 0.5, 0.2),
	"magic": Color(0.85, 0.6, 1.0), "ice": Color(0.6, 0.9, 1.0),
}

var world: Node3D
var enemies: Array = []
var towers: Dictionary = {}
var rig: Node   ## camera rig (for screen shake)

var _patches: Array = []   ## {pos, dps, time, tower, node}

func setup(p_world: Node3D, p_enemies: Array, p_towers: Dictionary, p_rig: Node) -> void:
	world = p_world
	enemies = p_enemies
	towers = p_towers
	rig = p_rig

func reset() -> void:
	_patches.clear()

# ---------------------------------------------------------------- core hit

## Applies status effects from the attacker's stats, then damage. Returns damage dealt.
func hit(e: Variant, tower: Variant, amount: float, s: Dictionary, damage_type: String) -> float:
	if not is_instance_valid(e) or e.dead:
		return 0.0
	if float(s.get("slow", 0.0)) > 0.0:
		e.status.apply_slow(float(s["slow"]), float(s.get("slow_time", 1.5)))
	if float(s.get("freeze", 0.0)) > 0.0:
		e.status.apply_freeze(float(s["freeze"]))
	if float(s.get("brittle", 0.0)) > 0.0:
		e.status.apply_brittle(float(s["brittle"]), float(s.get("slow_time", 2.0)))
	if float(s.get("burn", 0.0)) > 0.0:
		e.status.apply_burn(float(s["burn"]), float(s.get("burn_time", 2.5)))
	var max_hp: float = e.max_hp
	var dealt: float = e.take_damage(amount, damage_type)
	if is_instance_valid(tower):
		tower.damage_dealt += dealt
	if dealt >= maxf(BIG_HIT, max_hp * 0.25):
		Effects.popup(world, e.aim_point() + Vector3(randf_range(-0.3, 0.3), 0.6, 0), "%d" % roundi(dealt),
			DAMAGE_COLORS.get(damage_type, Color.WHITE), 56)
	return dealt

## Damage multiplier from War Banners covering this tower.
func damage_mult(tower: Variant) -> float:
	var m := 1.0
	for t in towers.values():
		var buff := float(t.stats().get("buff", 0.0))
		if buff > 0.0 and t != tower and t.global_position.distance_to(tower.global_position) <= t.get_range():
			m = maxf(m, 1.0 + buff)
	return m

func _ground_targets_near(pos: Vector3, radius: float) -> Array:
	return Targeting.all_in_range(enemies, pos, radius, false)

# ---------------------------------------------------------------- attack styles

func fire(tower: Variant, target: Variant) -> void:
	var s: Dictionary = tower.stats()
	var p := ProjectileScript.new()
	p.combat = self
	p.tower = tower
	p.stats = s
	p.kind = tower.projectile_kind()
	p.damage = float(s["damage"]) * damage_mult(tower)
	p.damage_type = tower.def["damage_type"]
	p.speed = float(tower.def["projectile_speed"])
	p.mesh = MeshFactory.projectile(p.kind)
	world.add_child(p)
	var from: Vector3 = tower.muzzle()
	if p.kind == "shell":
		var est := Vector2(target.global_position.x - from.x, target.global_position.z - from.z).length() / p.speed
		p.launch_ballistic(from, target.position_after(maxf(est, 0.3)))
		Effects.burst(world, from, Color(0.9, 0.9, 0.85), 6, 2.0, 0.16, 0.4)
		Audio.play("cannon")
	else:
		p.launch_homing(from, target)
		Audio.play("orb" if p.kind == "orb" else "bolt")
		Effects.burst(world, from, Color(1.0, 0.9, 0.6) if p.kind == "bolt" else Color(0.8, 0.55, 1.0), 4, 1.5, 0.08, 0.15, 60.0)

func on_projectile_hit(target: Variant, tower: Variant, kind: String, amount: float, s: Dictionary, damage_type: String) -> void:
	var pos: Vector3 = target.aim_point()
	hit(target, tower, amount, s, damage_type)
	if kind == "orb":
		Effects.burst(world, pos, Color(0.75, 0.45, 1.0), 8, 3.0, 0.12, 0.3, 60.0)
	else:
		Effects.burst(world, pos, Color(1, 0.95, 0.7), 5, 2.5, 0.08, 0.22, 45.0)
		Audio.play("hit")

## Ground splash (flyers are unaffected). Returns damage dealt.
func explode(pos: Vector3, radius: float, amount: float, damage_type: String, tower: Variant, s: Dictionary) -> float:
	var total := 0.0
	for e in _ground_targets_near(pos, radius):
		var d := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length()
		total += hit(e, tower, amount * Damage.splash_falloff(d, radius), s, damage_type)
	Effects.explosion(world, pos, radius)
	Debug.mark(world, pos)
	if rig:
		rig.add_shake(0.12)
	Audio.play("explosion")
	var bomblets := int(s.get("cluster", 0))
	if bomblets > 0:
		_scatter_bomblets(pos, radius, amount * CLUSTER_DAMAGE, damage_type, tower, bomblets)
	return total

func _scatter_bomblets(center: Vector3, radius: float, amount: float, damage_type: String, tower: Variant, count: int) -> void:
	for i in count:
		var a := TAU * i / count + randf() * 0.5
		var pos := center + Vector3(cos(a), 0, sin(a)) * radius * 0.9
		get_tree().create_timer(0.15 + 0.07 * i).timeout.connect(func():
			if is_instance_valid(world):
				explode(pos, CLUSTER_RADIUS, amount, damage_type, tower, {}))

func pulse(tower: Variant) -> void:
	var s: Dictionary = tower.stats()
	var r: float = tower.get_range()
	var amount := float(s["damage"]) * damage_mult(tower)
	for e in Targeting.all_in_range(enemies, tower.global_position, r, true):
		hit(e, tower, amount, s, tower.def["damage_type"])
	Effects.frost_pulse(world, tower.global_position, r, float(s.get("freeze", 0.0)) > 0.0)
	Audio.play("frost")

func chain(tower: Variant, first: Variant) -> void:
	var s: Dictionary = tower.stats()
	var amount := float(s["damage"]) * damage_mult(tower)
	var falloff := float(s.get("chain_falloff", 0.8))
	var points: Array[Vector3] = [tower.muzzle()]
	var struck := {}
	var current: Variant = first
	for i in int(s.get("chains", 1)):
		if current == null:
			break
		struck[current] = true
		points.append(current.aim_point())
		hit(current, tower, amount, s, tower.def["damage_type"])
		amount *= falloff
		current = _nearest_unstruck(points[-1], struck)
	Effects.lightning(world, points, Color(0.6, 0.8, 1.0))
	Audio.play("zap")

func _nearest_unstruck(from: Vector3, struck: Dictionary) -> Variant:
	var best: Variant = null
	var best_d := Defs.CHAIN_JUMP_RANGE
	for e in enemies:
		if struck.has(e) or not Targeting.can_target(e, true):
			continue
		var d: float = e.aim_point().distance_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best

func cone(tower: Variant) -> void:
	var s: Dictionary = tower.stats()
	var amount := float(s["damage"]) * damage_mult(tower)
	for e in _ground_targets_near(tower.global_position, tower.get_range()):
		if Damage.in_cone(tower.global_position, tower.facing(), e.global_position, tower.get_range(), float(s.get("cone", 40.0))):
			hit(e, tower, amount, s, tower.def["damage_type"])
	Audio.play("flame")

func beam_tick(tower: Variant, target: Variant, amount: float) -> void:
	hit(target, tower, amount * damage_mult(tower), tower.stats(), tower.def["damage_type"])
	Audio.play("beam")

func add_fire_patch(tower: Variant, pos: Vector3) -> void:
	var node := Effects.fire_patch(world, pos, PATCH_RADIUS, PATCH_TIME)
	_patches.append({"pos": pos, "dps": float(tower.stats()["patch_dps"]) * damage_mult(tower),
		"time": PATCH_TIME, "tower": tower, "node": node})

func _physics_process(delta: float) -> void:
	if _patches.is_empty():
		return
	for i in range(_patches.size() - 1, -1, -1):
		var p: Dictionary = _patches[i]
		p["time"] -= delta
		if p["time"] <= 0.0:
			_patches.remove_at(i)
			continue
		var s := {"burn": float(p["dps"]) * 0.5, "burn_time": 1.0}
		for e in _ground_targets_near(p["pos"], PATCH_RADIUS):
			hit(e, p["tower"], float(p["dps"]) * delta, s, "fire")

# ---------------------------------------------------------------- economy & support

## Gold Mines pay out at the start of every wave.
func pay_income() -> void:
	var any := false
	for t in towers.values():
		var income := int(t.stats().get("income", 0))
		if income > 0:
			Game.earn(income)
			Effects.popup(world, t.global_position + Vector3(0, 2.6, 0), "+%d" % income, Palette.GOLD, 72)
			Effects.burst(world, t.global_position + Vector3(0, 1.2, 0), Palette.GOLD, 10, 3.0, 0.14, 0.5)
			any = true
	if any:
		Audio.play("income")

func on_enemy_healed(healer: Node3D) -> void:
	Effects.shockwave(world, healer.global_position, float(healer.def["heal_radius"]), Color(0.4, 1.0, 0.5, 0.6))
	Audio.play("heal")
