extends Node3D
## Main game scene: owns the run state and glues the modules together —
## WaveDirector (wave flow), Combat (damage delivery), towers/enemies, PlacementView (cursor visuals),
## Hud (2D UI) and input. World construction lives in WorldBuilder.

const Defs = preload("res://scripts/data/defs.gd")
const Campaign = preload("res://scripts/data/campaign.gd")
const LevelMap = preload("res://scripts/map/level_map.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Palette = preload("res://scripts/core/palette.gd")
const UiStyle = preload("res://scripts/ui/ui_style.gd")
const CameraRig = preload("res://scripts/game/camera_rig.gd")
const EnemyScript = preload("res://scripts/game/enemy.gd")
const TowerScript = preload("res://scripts/game/tower.gd")
const Combat = preload("res://scripts/game/combat.gd")
const Effects = preload("res://scripts/game/effects.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const WaveDirector = preload("res://scripts/game/wave_director.gd")
const WaveSpawnerScript = preload("res://scripts/game/wave_spawner.gd")
const WorldBuilder = preload("res://scripts/game/world_builder.gd")
const PlacementView = preload("res://scripts/game/placement_view.gd")
const CastleScript = preload("res://scripts/game/castle.gd")
const Abilities = preload("res://scripts/game/abilities.gd")
const Hud = preload("res://scripts/ui/hud.gd")

signal game_over(won: bool, summary: Dictionary)

enum State { MENU, PLAYING, WON, LOST }

var state := State.MENU
var map := LevelMap.new()
## The campaign map being played (an entry of Campaign.LEVELS).
var level: Dictionary = {}
var level_index := -1
var waypoints: Array[Vector3] = []
var rig: CameraRig
var hud: Hud
var waves: WaveDirector
var combat: Combat
var abilities: Abilities
var enemies: Array = []
var towers := {}
var speed := 1.0

var _world: Node3D
var _view: PlacementView
var _castle: CastleScript
var _level_root: Node3D
var _build_type := ""
var _selected: TowerScript = null
var _hover := Vector2i(-1, -1)
var _right_press := Vector2.ZERO
var _stats := {"kills": 0, "leaked": 0, "leaked_types": {}}
var _wave_ui_key := ""
var _seen_enemies := {}
var _hover_enemy: EnemyScript = null
var _mouse := Vector2.ZERO
var _run_time := 0.0
var _boss: EnemyScript = null
var _barricades: Array = []
var _aiming := ""   ## ability being aimed ("" when not aiming)

# ---------------------------------------------------------------- setup

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rig = CameraRig.new()
	add_child(rig)
	load_level(Campaign.index_of(Game.last_level()))
	_world = Node3D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	combat = Combat.new()
	combat.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(combat)
	combat.setup(_world, enemies, towers, rig)
	abilities = Abilities.new()
	abilities.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(abilities)
	abilities.setup(combat, _world, _barricades, rig)
	_view = PlacementView.new()
	add_child(_view)
	hud = Hud.new()
	add_child(hud)
	_connect_hud()
	Game.gold_changed.connect(_on_gold_changed)
	Game.lives_changed.connect(_on_lives_changed)
	_show_menu()

func _exit_tree() -> void:
	# Release static caches so the engine exits without "resources still in use" noise.
	MeshFactory.clear_cache()
	Effects.clear_cache()
	EnemyScript.clear_cache()
	CastleScript.clear_cache()

## Builds the given campaign map (terrain, biome, castle). Safe to call again to switch maps.
func load_level(index: int) -> void:
	index = clampi(index, 0, Campaign.count() - 1)
	if index == level_index:
		return
	level_index = index
	level = Campaign.level(index)
	if _level_root:
		_level_root.free()
	map = LevelMap.new()
	if not map.load_layout(level["layout"]):
		push_error("Map %s failed to load" % level["id"])
		return
	waypoints = map.waypoints()
	_level_root = Node3D.new()
	add_child(_level_root)
	move_child(_level_root, 0)
	WorldBuilder.build(_level_root, map, level["biome"])
	_castle = CastleScript.new()
	_castle.position = map.cell_to_world(map.end)
	_castle.rotation.y = WorldBuilder.facing(map.path_cells[-1] - map.path_cells[-2])
	_level_root.add_child(_castle)
	_castle.show_bar(state == State.PLAYING)
	rig.bounds = map.half_extents()

func _connect_hud() -> void:
	hud.build_selected.connect(_toggle_build)
	hud.next_wave_pressed.connect(request_next_wave)
	hud.speed_pressed.connect(set_speed)
	hud.pause_pressed.connect(func(): _set_paused(true))
	hud.resume_pressed.connect(func(): _set_paused(false))
	hud.restart_pressed.connect(func(): start_game(Game.difficulty_id))
	hud.menu_pressed.connect(_show_menu)
	hud.difficulty_chosen.connect(start_game)
	hud.level_chosen.connect(preview_level)
	hud.ability_pressed.connect(use_ability)
	hud.next_level_pressed.connect(func(): start_level(level_index + 1, Game.difficulty_id))
	hud.help_pressed.connect(_show_help)
	hud.give_up_pressed.connect(func(): end_run(false))
	hud.card.upgrade_pressed.connect(func(): try_upgrade(_selected))
	hud.card.sell_pressed.connect(_sell_selected)
	hud.card.target_set.connect(_set_target)
	hud.card.upgrade_hover.connect(func(on): preview_upgrade(on))
	hud.card.spec_chosen.connect(func(id): try_specialize(_selected, id))
	hud.card.spec_hover.connect(func(id): preview_upgrade(id != "", id))

# ---------------------------------------------------------------- game flow

func is_playing() -> bool:
	return state == State.PLAYING

func wave_index() -> int:
	return waves.wave_index if waves else 0

func _show_menu() -> void:
	_set_paused(false)
	_clear_run()
	state = State.MENU
	Audio.set_battle(false)
	set_speed(1.0)
	rig.auto_orbit = true
	_castle.show_bar(false)
	hud.show_menu(_campaign_info())

func _clear_run() -> void:
	for c in _world.get_children():
		c.queue_free()
	enemies.clear()
	towers.clear()
	combat.reset()
	_seen_enemies.clear()
	_boss = null
	_barricades.clear()
	_aiming = ""
	if abilities:
		abilities.reset()
	select_tower(null)
	_set_build_type("")

## Level-select data for the HUD: one entry per map.
func _campaign_info() -> Array:
	var out := []
	for i in Campaign.count():
		var lvl := Campaign.level(i)
		var per := {}
		for d in Defs.DIFFICULTY_ORDER:
			per[d] = Game.best_stars(lvl["id"], d)
		out.append({"index": i, "id": lvl["id"], "name": lvl["name"], "biome": lvl["biome"],
			"waves": Campaign.waves(lvl).size(), "boss": Campaign.boss_of(lvl), "unlocked": Game.is_unlocked(i),
			"best": Game.best_level_stars(lvl["id"]), "per_difficulty": per})
	return out

## Picks a map from the level select (shows it behind the menu).
func preview_level(index: int) -> void:
	load_level(index)
	Game.set_last_level(level["id"])

func start_level(index: int, difficulty_id: String) -> void:
	load_level(index)
	Game.set_last_level(level["id"])
	start_game(difficulty_id)

func start_game(difficulty_id: String) -> void:
	_set_paused(false)
	_clear_run()
	Game.difficulty_id = difficulty_id
	Game.reset_run(int(level["start_gold"]))
	waves = WaveDirector.new(Campaign.waves(level))
	waves.spawn_requested.connect(_spawn_enemy)
	waves.wave_started.connect(_on_wave_started)
	waves.wave_cleared.connect(_on_wave_cleared)
	_stats = {"kills": 0, "leaked": 0, "leaked_types": {}}
	_wave_ui_key = ""
	_run_time = 0.0
	_hover_enemy = null
	state = State.PLAYING
	rig.auto_orbit = false
	rig.reset_view()
	set_speed(1.0)
	hud.show_game()
	hud.set_wave(0, waves.total())
	_castle.show_bar(true)
	_on_lives_changed(Game.lives)
	_on_gold_changed(Game.gold)
	hud.banner(level["name"], "Build towers, then press Space to start the first wave", Palette.GOLD)

func request_next_wave() -> void:
	if state != State.PLAYING or not waves.can_call_next():
		return
	var bonus := Defs.early_call_bonus(waves.call_next())
	if bonus > 0:
		Game.earn(bonus)
		hud.toast("Called early: +%d gold" % bonus, Palette.GOLD)
		Audio.play("coin")

func _on_wave_started(number: int) -> void:
	Audio.play("wave_start")
	abilities.wave = number
	var fresh := []
	for id in WaveSpawnerScript.summary(waves.waves[number - 1]):
		if not _seen_enemies.has(id):
			fresh.append(Defs.ENEMIES[id]["name"])
	var sub := "Final wave!" if number == waves.total() else ("New: " + ", ".join(fresh) if not fresh.is_empty() else "")
	hud.banner("Wave %d" % number, sub, Color(1.0, 0.45, 0.35) if number == waves.total() else Palette.GOLD)
	combat.pay_income()
	hud.set_wave(number, waves.total())
	if _selected:
		select_tower(_selected)  # sell value drops once a wave has started

func _on_wave_cleared(number: int) -> void:
	if state != State.PLAYING:
		return
	var bonus := Defs.wave_clear_bonus(number)
	Game.earn(bonus)
	hud.toast("Wave %d cleared!  +%d gold" % [number, bonus], Palette.GOLD)
	Audio.play("wave_clear")

func _physics_process(delta: float) -> void:
	if state != State.PLAYING or get_tree().paused:
		return
	_run_time += delta
	waves.update(delta)
	Audio.set_battle(waves.spawning or not enemies.is_empty())
	_update_wave_ui()
	if waves.all_waves_spawned() and enemies.is_empty():
		_end(true)

func _update_wave_ui() -> void:
	hud.set_wave_progress(waves.progress(), waves.wave_active())
	hud.set_break_progress(waves.break_timer / Defs.BREAK_TIME, waves.break_timer > 0.0)
	var st := waves.status()
	var key := "%s|%s|%d" % [st[0], st[1], waves.wave_index]
	if key != _wave_ui_key:
		_wave_ui_key = key
		hud.set_next_wave(st[0], st[1], waves.next_summary())

## Ends the current run now ("Give up" in the pause menu; debug tools use won = true).
func end_run(won: bool) -> void:
	_set_paused(false)
	_end(won)

func _end(won: bool) -> void:
	if state != State.PLAYING:
		return
	state = State.WON if won else State.LOST
	Audio.set_battle(false)
	Audio.play("victory" if won else "defeat")
	_set_build_type("")
	set_speed(1.0)
	_refresh_hints()
	var stars := Defs.stars_for(Game.lives, Game.lives_start) if won else 0
	if won:
		Game.record_stars(level["id"], Game.difficulty_id, stars)
	var n := waves.wave_index
	var lines := [
		"%s  ·  %s" % [level["name"], Game.difficulty()["name"]],
		"Waves survived: %d / %d" % [n if won else maxi(n - 1, 0), waves.total()],
		"Lives left: %d / %d" % [Game.lives, Game.lives_start],
		"Enemies defeated: %d   ·   Leaked: %d" % [_stats["kills"], _stats["leaked"]],
		"Gold earned: %d   ·   Time: %d:%02d" % [Game.gold_earned, int(_run_time) / 60, int(_run_time) % 60],
	]
	var has_next := level_index + 1 < Campaign.count() and Game.is_unlocked(level_index + 1)
	hud.show_end(won, stars, "\n".join(lines), _damage_chart(5), has_next)
	game_over.emit(won, {"wave": n, "kills": _stats["kills"], "leaked": _stats["leaked"], "stars": stars, "leaked_types": _stats["leaked_types"]})

## Top towers by damage dealt, for the end screen.
func _damage_chart(limit: int) -> Array:
	var rows := []
	for t in towers.values():
		if t.damage_dealt > 0.0:
			rows.append({"type": t.type_id, "name": t.display_name(), "damage": t.damage_dealt})
	rows.sort_custom(func(a, b): return a["damage"] > b["damage"])
	return rows.slice(0, limit)

func _on_lives_changed(v: int) -> void:
	hud.set_lives(v)
	_castle.set_health(v, Game.lives_start)
	hud.set_danger(state == State.PLAYING and v <= maxi(1, int(Game.lives_start * 0.25)))

func set_speed(mult: float) -> void:
	speed = mult
	Engine.time_scale = mult
	if hud:
		hud.set_speed(mult)

func _set_paused(on: bool) -> void:
	if on and state != State.PLAYING:
		return
	get_tree().paused = on
	if hud:
		hud.show_pause(on)

# ---------------------------------------------------------------- enemies

func _spawn_enemy(type_id: String, wave: int) -> EnemyScript:
	var e := EnemyScript.new()
	var def: Dictionary = Defs.ENEMIES[type_id]
	e.setup(type_id, def, Defs.wave_hp_multiplier(Game.difficulty_id, wave, def.get("boss", false)),
		float(Game.difficulty()["speed"]), waypoints, MeshFactory.enemy(type_id))
	e.wave = wave
	e.allies = enemies
	e.died.connect(_on_enemy_died)
	e.leaked.connect(_on_enemy_leaked)
	e.healed_allies.connect(combat.on_enemy_healed)
	e.blockers = _barricades
	enemies.append(e)
	_world.add_child(e)
	if e.is_boss:
		_on_boss_arrived(e)
	elif not _seen_enemies.has(type_id):
		_seen_enemies[type_id] = true
		if wave > 1 or type_id != "grunt":
			hud.toast_enemy(type_id, "New enemy: %s. %s" % [def["name"], def["desc"]], Palette.enemy_color(type_id).lightened(0.4))
	return e

func _on_boss_arrived(boss: EnemyScript) -> void:
	_boss = boss
	_seen_enemies[boss.type_id] = true
	boss.summon_requested.connect(_on_boss_summon)
	boss.stun_requested.connect(_on_boss_stun)
	hud.banner("BOSS: %s" % boss.def["name"], boss.def["desc"], Color(1.0, 0.4, 0.35))
	rig.add_shake(0.6)
	Audio.play("wave_start", 0.7)

func _on_boss_summon(boss: EnemyScript, type_id: String, count: int) -> void:
	if state != State.PLAYING:
		return
	waves.add_units(boss.wave, count)
	for i in count:
		_spawn_enemy(type_id, boss.wave).place_like(boss, -0.6 * (i + 1))
	Effects.shockwave(_world, boss.global_position, 2.2, Color(1.0, 0.35, 0.3, 0.7))
	Audio.play("pop", 0.6)

func _on_boss_stun(boss: EnemyScript, radius: float, duration: float) -> void:
	var hit := 0
	for t in towers.values():
		var d := Vector2(t.global_position.x - boss.global_position.x, t.global_position.z - boss.global_position.z).length()
		if d <= radius:
			t.stun(duration)
			hit += 1
	Effects.frost_pulse(_world, boss.global_position, radius, true)
	Audio.play("frost", 0.7)
	if hit > 0:
		hud.toast("%d tower%s frozen by the %s!" % [hit, "" if hit == 1 else "s", boss.def["name"]], Color(0.7, 0.9, 1.0))

func _on_enemy_died(e: EnemyScript) -> void:
	enemies.erase(e)
	_stats["kills"] += 1
	Game.earn(e.bounty)
	Audio.play("pop")
	Audio.play("coin", 1.1)
	var p: Vector3 = e.global_position + Vector3(0, 0.6 + (EnemyScript.FLY_HEIGHT if e.flying else 0.0), 0)
	Effects.burst(_world, p, Palette.enemy_color(e.type_id), 14, 4.0, 0.2, 0.45, 30.0, 0.25)
	Effects.popup(_world, p + Vector3(0, 0.8, 0), "+%d" % e.bounty, Palette.GOLD, 64)
	var split_count := int(e.def.get("split_count", 0))
	if split_count > 0 and state == State.PLAYING:
		waves.add_units(e.wave, split_count)
		for i in split_count:
			_spawn_enemy(e.def["split_type"], e.wave).place_like(e, -0.3 * i)
	waves.unit_done(e.wave)

func _on_enemy_leaked(e: EnemyScript) -> void:
	enemies.erase(e)
	_stats["leaked"] += 1
	_stats["leaked_types"][e.type_id] = int(_stats["leaked_types"].get(e.type_id, 0)) + 1
	Game.lose_lives(e.lives_cost)
	Audio.play("leak")
	rig.add_shake(0.5)
	hud.flash_lives()
	_castle.hit(_world)
	waves.unit_done(e.wave)
	if Game.lives <= 0:
		_end(false)

# ---------------------------------------------------------------- building

func _deny(msg: String) -> void:
	hud.toast(msg, UiStyle.BAD)
	Audio.play("error")

func try_build(type_id: String, cell: Vector2i) -> bool:
	if state != State.PLAYING:
		return false
	if not map.is_buildable(cell) or towers.has(cell):
		_deny("Can't build there")
		return false
	if not Game.spend(Defs.build_cost(type_id)):
		_deny("Not enough gold")
		return false
	var t := TowerScript.new()
	t.setup(type_id, cell, map.is_high(cell), combat, waves.wave_index)
	t.position = map.cell_to_world(cell) + Vector3(0, map.ground_height(cell), 0)
	_world.add_child(t)
	towers[cell] = t
	Audio.play("build")
	Effects.burst(_world, t.position + Vector3(0, 0.2, 0), Palette.DIRT, 10, 3.0, 0.18, 0.5)
	_refresh_hints()
	return true

func try_upgrade(t: TowerScript) -> bool:
	if t == null or not is_instance_valid(t) or state != State.PLAYING:
		return false
	var cost: int = t.upgrade_cost()
	if cost < 0:
		return false
	if not Game.spend(cost):
		_deny("Not enough gold")
		return false
	t.upgrade()
	Audio.play("upgrade")
	Effects.shockwave(_world, t.global_position, 1.6, Color(1, 0.85, 0.3, 0.8))
	Effects.burst(_world, t.global_position + Vector3(0, 1.5, 0), Palette.GOLD, 14, 4.0, 0.14, 0.6)
	_celebrate_upgrade(t, "Tier %s!" % "I".repeat(t.tier + 1))
	return true

func try_specialize(t: TowerScript, spec_id: String) -> bool:
	if t == null or not is_instance_valid(t) or state != State.PLAYING or not t.needs_spec():
		return false
	if not Game.spend(int(t.def["specs"][spec_id]["cost"])):
		_deny("Not enough gold")
		return false
	t.specialize(spec_id)
	Audio.play("upgrade")
	Effects.shockwave(_world, t.global_position, 2.2, Color(1, 0.85, 0.3, 0.9))
	Effects.burst(_world, t.global_position + Vector3(0, 1.5, 0), Palette.GOLD, 22, 5.0, 0.16, 0.7)
	_celebrate_upgrade(t, t.display_name() + "!")
	return true

func _celebrate_upgrade(t: TowerScript, text: String) -> void:
	Effects.popup(_world, t.global_position + Vector3(0, 3.2, 0), text, Palette.GOLD, 80)
	_refresh_hints()
	if t == _selected:
		select_tower(t)

## Full refund until the next wave starts, then SELL_RATIO.
func sell_value(t: TowerScript) -> int:
	if t.built_phase == waves.wave_index:
		return t.invested
	return int(floor(t.invested * Defs.SELL_RATIO))

func _sell_selected() -> void:
	if _selected == null or state != State.PLAYING:
		return
	var t := _selected
	var value := sell_value(t)
	Game.refund(value)
	Audio.play("sell")
	towers.erase(t.cell)
	Effects.burst(_world, t.global_position + Vector3(0, 0.8, 0), Palette.STONE, 14, 4.0, 0.2, 0.6)
	Effects.popup(_world, t.global_position + Vector3(0, 2.2, 0), "+%d" % value, Palette.GOLD, 64)
	select_tower(null)
	t.queue_free()

func _cycle_target() -> void:
	if _selected:
		_set_target(Targeting.next_mode(_selected.target_mode))

func _set_target(mode: String) -> void:
	if _selected:
		_selected.target_mode = mode
		select_tower(_selected)

## Shows (or hides) the selected tower's range after the next tier / the given specialization, in gold.
func preview_upgrade(on: bool, spec_id: String = "") -> void:
	if on and _selected != null and (_selected.upgrade_cost() > 0 or spec_id != ""):
		_view.show_upgrade_preview(_selected.global_position, _selected.next_range(spec_id))
	else:
		_view.hide_upgrade_preview()

func _refresh_hints() -> void:
	for t in towers.values():
		var c: int = t.next_cost()
		t.set_upgrade_hint(state == State.PLAYING and c > 0 and Game.gold >= c)

## Ability button / hotkey: instant abilities fire at once, aimed ones enter aim mode.
func use_ability(id: String) -> void:
	if state != State.PLAYING:
		return
	if not abilities.is_unlocked(id):
		_deny("Unlocks at %d campaign stars" % Defs.ABILITIES[id]["unlock_stars"])
		return
	if not abilities.is_ready(id):
		_deny("%s recharging: %ds" % [Defs.ABILITIES[id]["name"], ceili(abilities.remaining(id))])
		return
	if not Defs.ABILITIES[id]["aim"]:
		abilities.cast(id)
		hud.toast(Defs.ABILITIES[id]["name"] + "!", Color(0.7, 0.9, 1.0))
		return
	_set_build_type("")
	select_tower(null)
	_aiming = "" if _aiming == id else id
	_update_cursor()

## Where an aimed ability would land, and whether that spot is allowed.
func _aim_target() -> Array:
	var c := _hover
	if not map.in_bounds(c):
		return [Vector3.ZERO, false]
	var pos := map.cell_to_world(c)
	if _aiming == "barricade":
		var ok := map.char_at(c) == "P"
		for b in _barricades:
			if is_instance_valid(b) and b.global_position.distance_to(pos) < 1.0:
				ok = false
		return [pos, ok]
	return [pos, true]

func _cast_aimed() -> void:
	var t := _aim_target()
	if not t[1]:
		_deny("Barricades go on the road" if _aiming == "barricade" else "Can't target there")
		return
	if abilities.cast(_aiming, t[0]):
		_aiming = ""
		_update_cursor()

func _toggle_build(type_id: String) -> void:
	_aiming = ""
	_set_build_type("" if _build_type == type_id else type_id)

func _set_build_type(type_id: String) -> void:
	if type_id != "" and Game.gold < Defs.build_cost(type_id):
		_deny("Not enough gold")
		type_id = ""
	_build_type = type_id
	if type_id != "":
		select_tower(null)
		_view.set_ghost_type(type_id)
	if hud:
		hud.set_build_mode(type_id)
	_update_cursor()

## Ghost + range while building; tile highlight over towers otherwise.
func _update_cursor() -> void:
	var on_map := map.in_bounds(_hover)
	var ground := map.cell_to_world(_hover) + Vector3(0, map.ground_height(_hover), 0)
	if _aiming != "" and on_map:
		var t := _aim_target()
		var r: float = Defs.ABILITIES[_aiming].get("radius", 1.0)
		_view.show_aim(t[0], r, t[1])
		_view.hide_ghost()
		_view.hide_tile()
		return
	_view.hide_aim()
	if _build_type != "" and on_map:
		var ok := map.is_buildable(_hover) and not towers.has(_hover)
		var r := Defs.effective_range(float(Defs.TOWERS[_build_type]["tiers"][0]["range"]), map.is_high(_hover))
		_view.show_ghost(ground, ok, r)
		_view.hide_tile()
		return
	_view.hide_ghost()
	if _build_type == "" and on_map and towers.has(_hover):
		_view.show_tile(ground)
		if _selected == null:
			var hovered: TowerScript = towers[_hover]
			if hovered.get_range() > 0.0:
				_view.show_range(hovered.global_position, hovered.get_range())
			return
	else:
		_view.hide_tile()
	if _selected == null:
		_view.hide_range()

func select_tower(t: TowerScript) -> void:
	_selected = t if t != null and is_instance_valid(t) else null
	if _selected == null:
		hud.card.show_info({})
		_view.hide_selection()
		_view.hide_upgrade_preview()
		if _build_type == "":
			_view.hide_range()
		return
	_view.show_selection(t.global_position)
	_view.show_range(t.global_position, t.get_range())
	hud.card.show_info({
		"id": t.get_instance_id(), "name": t.display_name(), "level": t.level(), "max_level": 3,
		"cur": t.stats(), "next": t.next_stats(), "range_cur": t.get_range(), "range_next": t.next_range(),
		"dealt": t.damage_dealt, "upgrade_cost": t.upgrade_cost(), "specs": t.spec_options(), "gold": Game.gold,
		"sell_value": sell_value(t), "target": t.target_mode, "targeting": t.uses_targeting(),
		"damage_type": t.def["damage_type"], "hits_air": t.hits_air(), "high": t.high,
	})

func _on_gold_changed(v: int) -> void:
	hud.set_gold(v)
	_refresh_hints()
	if _selected:
		select_tower(_selected)

func _process(_delta: float) -> void:
	_update_inspector()
	if state == State.PLAYING:
		hud.set_abilities(abilities.states())
	if _boss != null and (not is_instance_valid(_boss) or _boss.dead):
		_boss = null
	hud.set_boss(_boss.def["name"] if _boss else "", _boss.hp if _boss else 0.0, _boss.max_hp if _boss else 1.0)
	if _selected == null or not is_instance_valid(_selected):
		return
	var anchor: Vector3 = _selected.global_position + Vector3(0, 1.6, 0)
	hud.card.follow(rig.cam.unproject_position(anchor), not rig.cam.is_position_behind(anchor))

## Enemy under the cursor (screen-space pick, 48 px), shown in the inspector panel.
func _pick_enemy(mouse: Vector2) -> EnemyScript:
	var best: EnemyScript = null
	var best_d := 48.0
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var p: Vector3 = e.aim_point()
		if rig.cam.is_position_behind(p):
			continue
		var d := rig.cam.unproject_position(p).distance_to(mouse)
		if d < best_d:
			best_d = d
			best = e
	return best

## Points the inspector at an enemy as if hovered (used by debug screenshots).
func hover_enemy(e: EnemyScript) -> void:
	_hover_enemy = e
	_mouse = rig.cam.unproject_position(e.aim_point())

func _update_inspector() -> void:
	if state != State.PLAYING or _build_type != "":
		_hover_enemy = null
	elif _hover_enemy == null or not is_instance_valid(_hover_enemy) or _hover_enemy.dead:
		_hover_enemy = _pick_enemy(_mouse)
	if _hover_enemy == null or not is_instance_valid(_hover_enemy) or _hover_enemy.dead:
		hud.inspector.show_enemy({}, _mouse)
		return
	var e := _hover_enemy
	var traits := []
	if e.armor > 0.0:
		traits.append("Armor %d%%" % roundi(e.armor * 100))
	if e.magic_resist > 0.0:
		traits.append("Magic resist %d%%" % roundi(e.magic_resist * 100))
	if e.flying:
		traits.append("Flying")
	if e.def.get("phasing", false):
		traits.append("PHASED: immune to physical" if e.phased else "Phases out")
	if e.def.get("burrowing", false):
		traits.append("Underground" if e.untargetable else "Burrows")
	if e.def.has("heal_radius"):
		traits.append("Heals allies")
	if e.def.has("split_type"):
		traits.append("Splits on death")
	var st: String = e.status.visual()
	if st != "":
		traits.append(st.capitalize())
	hud.inspector.show_enemy({"name": e.def["name"], "color": Palette.enemy_color(e.type_id), "hp": e.hp,
		"max_hp": e.max_hp, "bounty": e.bounty, "traits": traits, "icon": hud.portraits.enemy(e.type_id)},
		_to_canvas(_mouse))

func _to_canvas(p: Vector2) -> Vector2:
	return hud.inspector.get_parent().get_global_transform_with_canvas().affine_inverse() * p

func _notification(what: int) -> void:
	# Auto-pause when the window loses focus mid-game.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING and not get_tree().paused \
			and not Debug.autoplay:
		_set_paused(true)

func _show_help() -> void:
	if state != State.PLAYING:
		return
	get_tree().paused = true
	hud.show_help(true)

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event as InputEventKey)
		return
	if state != State.PLAYING or get_tree().paused:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		_hover_enemy = _pick_enemy(_mouse)
		_update_hover(event.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_update_hover(mb.position)
			_left_click(mb.shift_pressed)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_press = mb.position
			elif mb.position.distance_to(_right_press) < 6.0:
				_aiming = ""
				_set_build_type("")
				select_tower(null)

func _update_hover(mouse: Vector2) -> void:
	_hover = Vector2i(-1, -1)
	var hit: Variant = rig.mouse_to_ground(mouse, 0.0)
	if hit != null:
		var c := map.world_to_cell(hit)
		if map.in_bounds(c):
			_hover = c
		# High-ground tiles are raised; re-test against their top surface.
		var hit_high: Variant = rig.mouse_to_ground(mouse, 0.5)
		if hit_high != null and map.is_high(map.world_to_cell(hit_high)):
			_hover = map.world_to_cell(hit_high)
	_update_cursor()

func _left_click(keep_building: bool) -> void:
	if _aiming != "":
		_cast_aimed()
		return
	if _build_type == "":
		select_tower(towers.get(_hover, null))
		return
	if not map.in_bounds(_hover) or not try_build(_build_type, _hover):
		return
	if keep_building and Game.gold >= Defs.build_cost(_build_type):
		_update_cursor()
	else:
		var built: TowerScript = towers[_hover]
		_set_build_type("")
		select_tower(built)

func _handle_key(k: InputEventKey) -> void:
	match k.keycode:
		KEY_ESCAPE:
			if state != State.PLAYING:
				return
			if get_tree().paused:
				_set_paused(false)
			elif _aiming != "" or _build_type != "" or _selected != null:
				_aiming = ""
				_set_build_type("")
				select_tower(null)
			else:
				_set_paused(true)
		KEY_P:
			_set_paused(not get_tree().paused)
	if state != State.PLAYING or get_tree().paused:
		return
	var ability := k.keycode - KEY_7
	if ability >= 0 and ability < Defs.ABILITY_ORDER.size():
		use_ability(Defs.ABILITY_ORDER[ability])
		return
	var slot := k.keycode - KEY_1
	if slot >= 0 and slot < Defs.TOWER_ORDER.size():
		_toggle_build(Defs.TOWER_ORDER[slot])
		return
	match k.keycode:
		KEY_SPACE:
			request_next_wave()
		KEY_U:
			try_upgrade(_selected)
		KEY_X, KEY_DELETE, KEY_BACKSPACE:
			_sell_selected()
		KEY_T:
			_cycle_target()
		KEY_F:
			set_speed(1.0 if speed >= 3.0 else speed + 1.0)
		KEY_H, KEY_SLASH:
			_show_help()
		KEY_HOME:
			rig.reset_view()
		KEY_C:
			if _selected:
				rig.glide_to(_selected.global_position)
