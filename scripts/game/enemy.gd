extends Node3D
## An enemy following its waypoints. Handles movement, status effects and its special trait
## (flying, phasing, burrowing, healing). Emits died / leaked exactly once, then frees itself.
## Splitting on death is handled by the main scene (it owns spawning).

const Defs = preload("res://scripts/data/defs.gd")
const Damage = preload("res://scripts/core/damage.gd")
const StatusEffects = preload("res://scripts/core/status_effects.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")

signal died(enemy: Node3D)
signal leaked(enemy: Node3D)
signal healed_allies(enemy: Node3D)
## Boss abilities (handled by the main scene / Combat).
signal summon_requested(enemy: Node3D, type_id: String, count: int)
signal stun_requested(enemy: Node3D, radius: float, duration: float)
## Sapper: wants to knock out a tower within `radius` for `duration` seconds.
signal sabotage_requested(enemy: Node3D, radius: float, duration: float)
## Boss dropped below its enrage threshold (faster from now on).
signal enraged(enemy: Node3D)

const FLY_HEIGHT := 2.4

static var _bar_material: ShaderMaterial
static var _bar_mesh: QuadMesh
static var _overlays := {}

var type_id := ""
var def: Dictionary
var max_hp := 1.0
var hp := 1.0
var speed := 2.0
var armor := 0.0
var magic_resist := 0.0
var bounty := 0
var lives_cost := 1
var unit_scale := 1.0
var wave := 0
var waypoints: Array[Vector3] = []
var wp_index := 1
var progress := 0.0
var dead := false
var flying := false
var phased := false
var untargetable := false   ## burrowed
var status := StatusEffects.new()
var allies: Array = []      ## shared enemy list (for healers / boss auras)
var blockers: Array = []    ## active barricades (ability) that stop ground enemies
var is_boss := false
var shield_t := 0.0         ## > 0 while inside a Sand Colossus aura
var shield_amount := 0.0
var elite := false
var route_length := 0.0     ## Labyrinth: length of the full route (progress = route_length - distance left)
var enrage := false

var _body := MeshInstance3D.new()
var _bar := MeshInstance3D.new()
var _mound := MeshInstance3D.new()
var _bob := 0.0
var _hit_tween: Tween
var _trait_t := 0.0
var _heal_t := 0.0
var _boss_t := 0.0
var _aura_t := 0.0
var _visual := ""
var _sabotage_t := 0.0

static func clear_cache() -> void:
	_bar_material = null
	_bar_mesh = null
	_overlays.clear()

func setup(id: String, p_def: Dictionary, hp_mult: float, speed_mult: float, path: Array[Vector3], mesh: Mesh) -> void:
	type_id = id
	def = p_def
	max_hp = float(def["hp"]) * hp_mult
	hp = max_hp
	speed = float(def["speed"]) * speed_mult
	armor = float(def["armor"])
	magic_resist = float(def.get("magic_resist", 0.0))
	bounty = int(def["bounty"])
	lives_cost = int(def["lives"])
	unit_scale = float(def["scale"])
	flying = bool(def.get("flying", false))
	is_boss = bool(def.get("boss", false))
	# Flyers ignore the road: straight line from the entry point to the exit.
	if flying:
		var direct: Array[Vector3] = [path[0], path[-1]]
		waypoints = direct
	else:
		waypoints = path
	wp_index = 1
	position = waypoints[0]
	_body.mesh = mesh
	_body.scale = Vector3.ONE * unit_scale
	_bob = randf() * TAU
	_trait_t = randf() * 1.5
	_sabotage_t = float(def.get("sabotage_every", 0.0)) * 0.6

## Turns this unit into an Elite (call before it enters the tree): tougher, faster, richer, crowned.
func make_elite() -> void:
	elite = true
	var e: Dictionary = Defs.ELITE
	max_hp *= float(e["hp"])
	hp = max_hp
	speed *= float(e["speed"])
	bounty = roundi(bounty * float(e["bounty"]))
	lives_cost += int(e["lives"])
	unit_scale *= float(e["scale"])
	_body.scale = Vector3.ONE * unit_scale
	var crown := MeshInstance3D.new()
	crown.mesh = MeshFactory.elite_crown()
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.position.y = 1.55
	_body.add_child(crown)
	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.elite_ring()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.05
	_body.add_child(ring)

## Labyrinth: switch to a new route from the current spot (towers changed the maze).
func follow_route(points: Array[Vector3], total_len: float) -> void:
	if points.size() < 2:
		return
	waypoints = points
	wp_index = 1
	var left := 0.0
	for i in range(1, points.size()):
		left += points[i - 1].distance_to(points[i])
	route_length = maxf(total_len, left)
	progress = route_length - left

## Removed without a kill or leak (sandbox "Clear").
func vanish() -> void:
	dead = true
	queue_free()

## Continue from another enemy's spot on the path (used for split-spawned units).
func place_like(other: Node3D, offset: float) -> void:
	position = other.global_position + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	wp_index = other.wp_index
	progress = other.progress + offset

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
	_bar.position = Vector3(0, 1.75 * unit_scale + 0.1 + (FLY_HEIGHT if flying else 0.0), 0)
	if is_boss:
		_bar.scale = Vector3(2.2, 1.6, 1.0)
	_bar.visible = false
	add_child(_bar)
	if def.get("burrowing", false):
		_mound.mesh = MeshFactory.dirt_mound()
		_mound.visible = false
		add_child(_mound)
	if waypoints.size() > 1:
		var d := waypoints[1] - waypoints[0]
		rotation.y = atan2(d.x, d.z)

func _physics_process(delta: float) -> void:
	if dead:
		return
	var burn := status.tick(delta)
	if burn > 0.0:
		_apply_damage(burn)
		if dead:
			return
	_update_trait(delta)
	_move(delta)
	_update_visual()
	if wp_index >= waypoints.size():
		dead = true
		leaked.emit(self)
		queue_free()

func _move(delta: float) -> void:
	var move_speed := speed * status.speed_factor() * (1.3 if untargetable else 1.0)
	if not flying and not untargetable:
		for b in blockers:
			if is_instance_valid(b) and b.blocks(global_position):
				b.batter(delta * (60.0 if is_boss else 20.0))
				move_speed = 0.0
				break
	var remaining := move_speed * delta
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
	if move_speed > 0.0:
		_bob += delta * move_speed * 3.2
	var base_y := FLY_HEIGHT if flying else (-1.0 if untargetable else 0.0)
	_body.position.y = base_y + absf(sin(_bob)) * 0.12 * unit_scale
	_body.rotation.z = sin(_bob) * 0.08

func _update_trait(delta: float) -> void:
	_trait_t += delta
	if def.get("phasing", false):
		var cycle: Array = Defs.PHASE_CYCLE
		phased = fmod(_trait_t, cycle[0] + cycle[1]) >= cycle[0]
	if def.get("burrowing", false):
		var cycle: Array = Defs.BURROW_CYCLE
		var under: bool = fmod(_trait_t, cycle[0] + cycle[1]) >= cycle[0]
		if under != untargetable:
			untargetable = under
			_mound.visible = under
			_bar.visible = _bar.visible and not under
	if shield_t > 0.0:
		shield_t -= delta
	if def.has("sabotage_every") and not untargetable:
		_sabotage_t -= delta
		if _sabotage_t <= 0.0:
			_sabotage_t = float(def["sabotage_every"])
			sabotage_requested.emit(self, float(def["sabotage_radius"]), float(def["sabotage_time"]))
	if is_boss:
		_update_boss(delta)
	if def.has("heal_radius"):
		_heal_t -= delta
		if _heal_t <= 0.0:
			_heal_t = 1.0
			if _heal_allies():
				healed_allies.emit(self)

func _update_boss(delta: float) -> void:
	var rage := 1.6 if enrage else 1.0
	_boss_t += delta * rage
	if not enrage and def.has("enrage_at") and hp <= max_hp * float(def["enrage_at"]):
		enrage = true
		speed *= 1.45
		enraged.emit(self)
	if def.has("summon_every") and _boss_t >= float(def["summon_every"]):
		_boss_t = 0.0
		summon_requested.emit(self, def["summon_type"], int(def["summon_count"]))
	if def.has("stun_every") and _boss_t >= float(def["stun_every"]):
		_boss_t = 0.0
		stun_requested.emit(self, float(def["stun_radius"]), float(def["stun_time"]))
	if def.has("aura_radius"):
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = 0.25
			var r2 := float(def["aura_radius"]) * float(def["aura_radius"])
			for a in allies:
				if is_instance_valid(a) and a != self and not a.dead \
						and a.global_position.distance_squared_to(global_position) <= r2:
					a.shield_t = 0.5
					a.shield_amount = float(def["aura_reduction"])

## Heals wounded allies in range by heal_hps (scaled like hp). Returns true if anyone was healed.
func _heal_allies() -> bool:
	var amount := float(def["heal_hps"]) * (max_hp / float(def["hp"]))
	var r2 := float(def["heal_radius"]) * float(def["heal_radius"])
	var any := false
	for a in allies:
		if is_instance_valid(a) and not a.dead and a != self and a.hp < a.max_hp \
				and a.global_position.distance_squared_to(global_position) <= r2:
			a.heal(amount)
			any = true
	return any

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	_bar.set_instance_shader_parameter("fill", hp / max_hp)

func _update_visual() -> void:
	var v := "phased" if phased else status.visual()
	if v == "" and shield_t > 0.0:
		v = "shielded"
	if v == _visual:
		return
	_visual = v
	_body.material_overlay = _overlay(v) if v != "" else null

static func _overlay(kind: String) -> StandardMaterial3D:
	if not _overlays.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = {
			"frozen": Color(0.7, 0.92, 1.0, 0.6), "slowed": Color(0.45, 0.8, 1.0, 0.35),
			"burning": Color(1.0, 0.45, 0.1, 0.4), "brittle": Color(0.75, 0.5, 1.0, 0.4),
			"phased": Color(0.9, 0.95, 1.0, 0.55), "shielded": Color(1.0, 0.82, 0.35, 0.45),
		}[kind]
		_overlays[kind] = m
	return _overlays[kind]

func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.7 * unit_scale + (FLY_HEIGHT if flying else 0.0), 0)

## Where this enemy will be after `t` seconds, following its path (used to lead cannon shots).
func position_after(t: float) -> Vector3:
	var pos := global_position
	var remaining := speed * status.speed_factor() * t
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

## Applies a hit; returns the damage actually dealt (after resistances, immunity, brittle).
func take_damage(amount: float, damage_type: String) -> float:
	if dead:
		return 0.0
	var dealt := Damage.compute(amount, damage_type, armor, magic_resist, phased) * status.damage_taken_multiplier()
	if shield_t > 0.0:
		dealt *= 1.0 - shield_amount
	if dealt <= 0.0:
		return 0.0
	dealt = _apply_damage(dealt)
	if not dead:
		_body.scale = Vector3(1.15, 0.85, 1.15) * unit_scale
		if _hit_tween and _hit_tween.is_valid():
			_hit_tween.kill()
		_hit_tween = create_tween()
		_hit_tween.tween_property(_body, "scale", Vector3.ONE * unit_scale, 0.12)
	return dealt

func _apply_damage(amount: float) -> float:
	var dealt := minf(amount, hp)
	hp -= dealt
	_bar.visible = not untargetable
	_bar.set_instance_shader_parameter("fill", clampf(hp / max_hp, 0.0, 1.0))
	if hp <= 0.001:
		dead = true
		died.emit(self)
		queue_free()
	return dealt
