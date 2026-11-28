extends Node3D
## Main game scene: owns the run state and glues the modules together —
## WaveDirector (wave flow), towers/enemies/projectiles (combat), PlacementView (cursor visuals),
## Hud (2D UI) and input. World construction lives in WorldBuilder.

const Defs = preload("res://scripts/data/defs.gd")
const Level = preload("res://scripts/data/level_meadow.gd")
const LevelMap = preload("res://scripts/map/level_map.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Palette = preload("res://scripts/core/palette.gd")
const Damage = preload("res://scripts/core/damage.gd")
const UiStyle = preload("res://scripts/ui/ui_style.gd")
const CameraRig = preload("res://scripts/game/camera_rig.gd")
const EnemyScript = preload("res://scripts/game/enemy.gd")
const TowerScript = preload("res://scripts/game/tower.gd")
const ProjectileScript = preload("res://scripts/game/projectile.gd")
const Effects = preload("res://scripts/game/effects.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const WaveDirector = preload("res://scripts/game/wave_director.gd")
const WorldBuilder = preload("res://scripts/game/world_builder.gd")
const PlacementView = preload("res://scripts/game/placement_view.gd")
const Hud = preload("res://scripts/ui/hud.gd")

signal game_over(won: bool, summary: Dictionary)

enum State { MENU, PLAYING, WON, LOST }

var state := State.MENU
var map := LevelMap.new()
var waypoints: Array[Vector3] = []
var rig: CameraRig
var hud: Hud
var waves: WaveDirector
var enemies: Array = []
var towers := {}
var speed := 1.0

var _world: Node3D
var _view: PlacementView
var _build_type := ""
var _selected: TowerScript = null
var _hover := Vector2i(-1, -1)
var _right_press := Vector2.ZERO
var _stats := {"kills": 0, "leaked": 0}
var _wave_ui_key := ""

# ---------------------------------------------------------------- setup

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not map.load_layout(Level.LAYOUT):
		push_error("Level failed to load")
		return
	waypoints = map.waypoints()
	WorldBuilder.build(self, map)
	rig = CameraRig.new()
	add_child(rig)
	rig.bounds = map.half_extents()
	_world = Node3D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	_view = PlacementView.new()
	add_child(_view)
	hud = Hud.new()
	add_child(hud)
	_connect_hud()
	Game.gold_changed.connect(_on_gold_changed)
	Game.lives_changed.connect(func(v): hud.set_lives(v))
	_show_menu()

func _exit_tree() -> void:
	# Release static caches so the engine exits without "resources still in use" noise.
	MeshFactory.clear_cache()
	Effects.clear_cache()
	EnemyScript.clear_cache()

func _connect_hud() -> void:
	hud.build_selected.connect(_toggle_build)
	hud.next_wave_pressed.connect(request_next_wave)
	hud.speed_pressed.connect(set_speed)
	hud.pause_pressed.connect(func(): _set_paused(true))
	hud.resume_pressed.connect(func(): _set_paused(false))
	hud.restart_pressed.connect(func(): start_game(Game.difficulty_id))
	hud.menu_pressed.connect(_show_menu)
	hud.difficulty_chosen.connect(start_game)
	hud.card.upgrade_pressed.connect(func(): try_upgrade(_selected))
	hud.card.sell_pressed.connect(_sell_selected)
	hud.card.target_set.connect(_set_target)
	hud.card.upgrade_hover.connect(preview_upgrade)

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
	var best := {}
	for id in Defs.DIFFICULTY_ORDER:
		best[id] = Game.best_stars(Level.ID, id)
	hud.show_menu(best)

func _clear_run() -> void:
	for c in _world.get_children():
		c.queue_free()
	enemies.clear()
	towers.clear()
	select_tower(null)
	_set_build_type("")

func start_game(difficulty_id: String) -> void:
	_set_paused(false)
	_clear_run()
	Game.difficulty_id = difficulty_id
	Game.reset_run(Level.START_GOLD)
	waves = WaveDirector.new(Level.WAVES)
	waves.spawn_requested.connect(_spawn_enemy)
	waves.wave_started.connect(_on_wave_started)
	waves.wave_cleared.connect(_on_wave_cleared)
	_stats = {"kills": 0, "leaked": 0}
	_wave_ui_key = ""
	state = State.PLAYING
	set_speed(1.0)
	hud.show_game()
	hud.set_wave(0, waves.total())
	hud.set_lives(Game.lives)
	_on_gold_changed(Game.gold)
	hud.toast("Build towers, then press Space to start!", Palette.GOLD)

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
	waves.update(delta)
	Audio.set_battle(waves.spawning or not enemies.is_empty())
	_update_wave_ui()
	if waves.all_waves_spawned() and enemies.is_empty():
		_end(true)

func _update_wave_ui() -> void:
	var st := waves.status()
	var preview := waves.preview_text()
	var key := "%s|%s|%s" % [st[0], st[1], preview]
	if key != _wave_ui_key:
		_wave_ui_key = key
		hud.set_next_wave(st[0], st[1], preview)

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
		Game.record_stars(Level.ID, Game.difficulty_id, stars)
	var n := waves.wave_index
	var lines := [
		"%s  ·  %s" % [Level.NAME, Game.difficulty()["name"]],
		"Waves survived: %d / %d" % [n if won else maxi(n - 1, 0), waves.total()],
		"Lives left: %d / %d" % [Game.lives, Game.lives_start],
		"Enemies defeated: %d   ·   Leaked: %d" % [_stats["kills"], _stats["leaked"]],
		"Gold earned: %d" % Game.gold_earned,
	]
	var mvp := _mvp_tower()
	if mvp:
		lines.append("MVP: %s %s (%d damage)" % [mvp.def["name"], "I".repeat(mvp.tier + 1), int(mvp.damage_dealt)])
	hud.show_end(won, stars, "\n".join(lines))
	game_over.emit(won, {"wave": n, "kills": _stats["kills"], "leaked": _stats["leaked"], "stars": stars})

func _mvp_tower() -> TowerScript:
	var best: TowerScript = null
	for t in towers.values():
		if t.damage_dealt > 0.0 and (best == null or t.damage_dealt > best.damage_dealt):
			best = t
	return best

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

func _spawn_enemy(type_id: String, wave: int) -> void:
	var e := EnemyScript.new()
	e.setup(type_id, Defs.ENEMIES[type_id], Defs.wave_hp_multiplier(Game.difficulty_id, wave),
		float(Game.difficulty()["speed"]), waypoints, MeshFactory.enemy(type_id))
	e.wave = wave
	e.died.connect(_on_enemy_died)
	e.leaked.connect(_on_enemy_leaked)
	enemies.append(e)
	_world.add_child(e)

func _on_enemy_died(e: EnemyScript) -> void:
	enemies.erase(e)
	_stats["kills"] += 1
	Game.earn(e.bounty)
	Audio.play("pop")
	Audio.play("coin", 1.1)
	var p: Vector3 = e.global_position + Vector3(0, 0.6, 0)
	Effects.burst(_world, p, Palette.enemy_color(e.type_id), 14, 4.0, 0.2, 0.45, 30.0, 0.25)
	Effects.popup(_world, p + Vector3(0, 0.8, 0), "+%d" % e.bounty, Palette.GOLD, 64)
	waves.unit_done(e.wave)

func _on_enemy_leaked(e: EnemyScript) -> void:
	enemies.erase(e)
	_stats["leaked"] += 1
	Game.lose_lives(e.lives_cost)
	Audio.play("leak")
	rig.add_shake(0.5)
	hud.flash_lives()
	Effects.burst(_world, map.cell_to_world(map.end) + Vector3(0, 1.2, 0), Color(1, 0.3, 0.25), 10, 4.0)
	waves.unit_done(e.wave)
	if Game.lives <= 0:
		_end(false)

# ---------------------------------------------------------------- combat

func fire_projectile(tower: TowerScript, target: EnemyScript) -> void:
	var st: Dictionary = tower.stats()
	var p := ProjectileScript.new()
	p.main = self
	p.tower = tower
	p.kind = tower.def["projectile"]
	p.damage = float(st["damage"])
	p.damage_type = tower.def["damage_type"]
	p.speed = float(tower.def["projectile_speed"])
	p.splash = float(st["splash"])
	p.mesh = MeshFactory.projectile(p.kind)
	_world.add_child(p)
	Audio.play("bolt" if p.kind == "bolt" else "cannon")
	var from: Vector3 = tower.muzzle()
	if p.kind == "bolt":
		p.launch_homing(from, target)
	else:
		var est := Vector2(target.global_position.x - from.x, target.global_position.z - from.z).length() / p.speed
		p.launch_ballistic(from, target.position_after(maxf(est, 0.3)))
		Effects.burst(_world, from, Color(0.9, 0.9, 0.85), 6, 2.0, 0.16, 0.4)

func on_bolt_hit(pos: Vector3) -> void:
	Audio.play("hit")
	Effects.burst(_world, pos, Color(1, 0.95, 0.7), 5, 2.5, 0.08, 0.22, 45.0)

## Splash damage at pos; returns total damage dealt.
func explode(pos: Vector3, radius: float, damage: float, damage_type: String) -> float:
	var total := 0.0
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e.dead:
			continue
		var d := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length()
		var k := Damage.splash_falloff(d, radius)
		if k > 0.0:
			total += e.take_damage(damage * k, damage_type)
	Effects.explosion(_world, pos, radius)
	Debug.mark(_world, pos)
	rig.add_shake(0.12)
	Audio.play("explosion")
	return total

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
	t.setup(type_id, cell, map.is_high(cell), self, waves.wave_index)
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
	Effects.popup(_world, t.global_position + Vector3(0, 3.2, 0), "Tier %s!" % "I".repeat(t.tier + 1), Palette.GOLD, 80)
	_refresh_hints()
	if t == _selected:
		select_tower(t)
	return true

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

## Shows (or hides) the selected tower's next-tier range in gold.
func preview_upgrade(on: bool) -> void:
	if on and _selected != null and _selected.upgrade_cost() > 0:
		_view.show_upgrade_preview(_selected.global_position, _selected.next_range())
	else:
		_view.hide_upgrade_preview()

func _refresh_hints() -> void:
	for t in towers.values():
		var c: int = t.upgrade_cost()
		t.set_upgrade_hint(state == State.PLAYING and c > 0 and Game.gold >= c)

func _toggle_build(type_id: String) -> void:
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
	if _build_type != "" and on_map:
		var ok := map.is_buildable(_hover) and not towers.has(_hover)
		var r := Defs.effective_range(float(Defs.TOWERS[_build_type]["tiers"][0]["range"]), map.is_high(_hover))
		_view.show_ghost(ground, ok, r)
		_view.hide_tile()
		return
	_view.hide_ghost()
	if _build_type == "" and on_map and towers.has(_hover):
		_view.show_tile(ground)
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
		"id": t.get_instance_id(), "name": t.def["name"], "tier": t.tier, "max_tier": t.max_tier(),
		"cur": t.stats(), "next": t.next_stats(), "range_cur": t.get_range(), "range_next": t.next_range(),
		"dealt": t.damage_dealt, "upgrade_cost": t.upgrade_cost(), "gold": Game.gold,
		"sell_value": sell_value(t), "target": t.target_mode, "damage_type": t.def["damage_type"], "high": t.high,
	})

func _on_gold_changed(v: int) -> void:
	hud.set_gold(v)
	_refresh_hints()
	if _selected:
		select_tower(_selected)

func _process(_delta: float) -> void:
	if _selected == null or not is_instance_valid(_selected):
		return
	var anchor: Vector3 = _selected.global_position + Vector3(0, 1.6, 0)
	hud.card.follow(rig.cam.unproject_position(anchor), not rig.cam.is_position_behind(anchor))

# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event as InputEventKey)
		return
	if state != State.PLAYING or get_tree().paused:
		return
	if event is InputEventMouseMotion:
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
			elif _build_type != "" or _selected != null:
				_set_build_type("")
				select_tower(null)
			else:
				_set_paused(true)
		KEY_P:
			_set_paused(not get_tree().paused)
	if state != State.PLAYING or get_tree().paused:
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
