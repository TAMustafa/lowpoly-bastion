extends Node
## Developer hooks driven by command-line user args (after `--`). Idle (no processing) when unused.
##   --autoplay             a simple bot builds/upgrades towers and plays the level
##   --difficulty=<id>      difficulty for autoplay (default normal)
##   --speed=<x>            game speed for autoplay (default 3)
##   --sim                  print SIM_RESULT and quit when the game ends (use with --headless --fixed-fps 60)
##   --shot=<path.png>      save a screenshot after --frames=<n> frames (default 90) and quit
##   --select               select a tower and preview its upgrade shortly before the screenshot
##   --focus-cannon         keep the camera on the first cannon
##   --fx-markers           draw a red pillar at every explosion point
##   --spec-flip            bot picks the other specialization than usual
##   --inspect              keep the enemy inspector on the newest enemy (screenshots)
##   --win-at=<frame>       end the run as a victory at that frame (end-screen screenshots)
##   --window=<W>x<H>       windowed at that size (layout checks)
##   --level=<id|index>     campaign map for autoplay (default: first)
##   --start-wave=<n>       skip ahead so the next wave is n (boss screenshots)
##   --no-abilities         bot never uses abilities
##   --gold=<n>             extra starting gold for autoplay (exercise late-game specializations)
##   --mode=<id>            campaign (default), endless, maze or sandbox; --level indexes that mode's maps
##   --challenges=a,b       challenge modifiers for autoplay (see Defs.CHALLENGES)
##   --menu-mode=<id>       open the main menu on that tab (screenshots)
##   --menu-map=<id>        open the main menu's setup page for that map (screenshots)
##   --build-preview=<id>   enter build mode for that tower (tile overlay screenshots)

const Defs = preload("res://scripts/data/defs.gd")

var autoplay := false
var sim := false
var shot_path := ""
var shot_frames := 90
var difficulty := "normal"
var speed := 3.0
var select_tower := false
var focus_cannon := false
var fx_markers := false
var extra_gold := 0
var spec_flip := false
var inspect := false
var win_at := -1
var level := "0"
var use_abilities := true
var start_wave := 0
var mode := "campaign"
var challenges: Array = []
var menu_mode := ""
var menu_map := ""
var build_preview := ""

var _frame := 0
var _main
var _think := 0.0
var _cells: Array[Vector2i] = []
## Build order the bot cycles through (mixes damage types so every enemy trait is covered).
const BOT_ORDER := ["bolt", "cannon", "frost", "arcane", "bolt", "mine", "flame", "arcane", "cannon", "bolt", "frost", "flame"]
var _build_count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		match arg:
			"--autoplay": autoplay = true
			"--sim": sim = true
			"--select": select_tower = true
			"--focus-cannon": focus_cannon = true
			"--fx-markers": fx_markers = true
			"--spec-flip": spec_flip = true
			"--inspect": inspect = true
			"--no-abilities": use_abilities = false
			_:
				if arg.begins_with("--shot="):
					shot_path = arg.trim_prefix("--shot=")
				elif arg.begins_with("--frames="):
					shot_frames = int(arg.trim_prefix("--frames="))
				elif arg.begins_with("--difficulty="):
					difficulty = arg.trim_prefix("--difficulty=")
				elif arg.begins_with("--start-wave="):
					start_wave = int(arg.trim_prefix("--start-wave="))
				elif arg.begins_with("--level="):
					level = arg.trim_prefix("--level=")
				elif arg.begins_with("--win-at="):
					win_at = int(arg.trim_prefix("--win-at="))
				elif arg.begins_with("--window="):
					var wh := arg.trim_prefix("--window=").split("x")
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
					DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
				elif arg.begins_with("--gold="):
					extra_gold = int(arg.trim_prefix("--gold="))
				elif arg.begins_with("--mode="):
					mode = arg.trim_prefix("--mode=")
				elif arg.begins_with("--challenges="):
					challenges = Array(arg.trim_prefix("--challenges=").split(","))
				elif arg.begins_with("--menu-mode="):
					menu_mode = arg.trim_prefix("--menu-mode=")
				elif arg.begins_with("--menu-map="):
					menu_map = arg.trim_prefix("--menu-map=")
				elif arg.begins_with("--build-preview="):
					build_preview = arg.trim_prefix("--build-preview=")
				elif arg.begins_with("--speed="):
					speed = float(arg.trim_prefix("--speed="))
	set_process(shot_path != "" or focus_cannon or select_tower or inspect or win_at > 0)
	Game.persist = not (autoplay or menu_map != "" or menu_mode != "")
	if menu_mode != "" or menu_map != "":
		_open_menu.call_deferred()
	set_physics_process(autoplay)
	if autoplay:
		_start_autoplay.call_deferred()

## Debug marker at a world position (no-op unless --fx-markers).
func mark(parent: Node3D, pos: Vector3) -> void:
	if not fx_markers:
		return
	var c := CylinderMesh.new()
	c.top_radius = 0.06
	c.bottom_radius = 0.06
	c.height = 2.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	c.material = mat
	var m := MeshInstance3D.new()
	m.mesh = c
	parent.add_child(m)
	m.global_position = pos + Vector3(0, 1.25, 0)
	get_tree().create_timer(1.5).timeout.connect(m.queue_free)

func _start_autoplay() -> void:
	_main = get_tree().current_scene
	_main.game_over.connect(_on_game_over)
	var idx: int = int(level) if level.is_valid_int() else _main.Campaign.index_of(level)
	Game.challenges = challenges
	Game.mode = mode
	_main.start_level(maxi(idx, 0), difficulty)
	_main.abilities.unlock_all = use_abilities
	if start_wave > 1:
		_main.waves.wave_index = start_wave - 1
	_main.set_speed(speed)
	Game.earn(extra_gold)
	if sim:
		_main.waves.wave_started.connect(func(n): print("  wave %d  lives=%d gold=%d%s towers=%s" % [n, Game.lives, Game.gold,
			"  route=%d" % _main.map.path_cells.size() if _main.map.maze else "", _tower_summary()]))
	var map = _main.map
	for y in map.height:
		for x in map.width:
			if map.is_buildable(Vector2i(x, y)):
				_cells.append(Vector2i(x, y))

func _open_menu() -> void:
	var m = get_tree().current_scene.hud._menu
	if menu_mode != "":
		m._select_mode(menu_mode)
	if menu_map != "":
		for entry in m._info["campaign"] + m._info["mazes"]:
			if entry["id"] == menu_map:
				m._choose_map(entry)

func _process(_delta: float) -> void:
	_frame += 1
	if build_preview != "" and _frame == shot_frames - 10 and _main.is_playing():
		_main._set_build_type(build_preview)
		_main._hover = Vector2i(_main.map.width / 2, _main.map.height / 2)
		_main._update_cursor()
	if _main == null:
		_main = get_tree().current_scene
	if focus_cannon:
		for t in _main.towers.values():
			if t.def["projectile"] == "shell":
				_main.rig.focus = t.global_position
				_main.rig.target_distance = 16.0
				break
	if _frame == win_at and _main.is_playing():
		_main.end_run(true)
	if inspect and _main.is_playing() and not _main.enemies.is_empty():
		_main.hover_enemy(_main.enemies[-1])
	if select_tower and _frame == shot_frames - 20 and not _main.towers.is_empty():
		var pick = null
		for t in _main.towers.values():
			if pick == null or (t.upgrade_cost() > 0 and t.tier < pick.tier):
				pick = t
		_main.select_tower(pick)
		_main.preview_upgrade(true)
	if shot_path != "" and _frame == shot_frames:
		get_viewport().get_texture().get_image().save_png(shot_path)
		print("SHOT saved ", shot_path)
		print("AUDIO ", Audio.status())
		get_tree().quit()

func _physics_process(delta: float) -> void:
	if _main == null or not _main.is_playing():
		return
	_think -= delta
	if _think > 0.0:
		return
	_think = 0.5 if extra_gold == 0 else 0.1
	if not _main.waves.spawning and _main.waves.break_timer <= 0.0:
		_main.request_next_wave()
	_bot_spend()
	if use_abilities:
		_bot_abilities()

func _bot_spend() -> void:
	var towers: Dictionary = _main.towers
	if towers.size() < 3 + _main.wave_index():
		var type_id: String = BOT_ORDER[_build_count % BOT_ORDER.size()]
		if _main._locked_towers().has(type_id):
			_build_count += 1
			return
		if Game.gold < Defs.build_cost(type_id):
			return
		var cell := _best_cell(type_id)
		if cell.x >= 0 and _main.try_build(type_id, cell):
			_build_count += 1
		return
	var cheapest = null
	for t in towers.values():
		if t.next_cost() > 0 and (cheapest == null or t.next_cost() < cheapest.next_cost()):
			cheapest = t
	if cheapest == null or Game.gold < cheapest.next_cost():
		return
	if cheapest.needs_spec():
		var options: Array = cheapest.spec_options()
		_main.try_specialize(cheapest, options[(cheapest.cell.x + (1 if spec_flip else 0)) % options.size()]["id"])
	else:
		_main.try_upgrade(cheapest)

func _flight_distance(p: Vector3) -> float:
	var a: Vector3 = _main.waypoints[0]
	var b: Vector3 = _main.waypoints[-1]
	var closest := Geometry3D.get_closest_point_to_segment(p, a, b)
	return Vector2(p.x - closest.x, p.z - closest.z).length()

## Most path coverage for the tower's range (mines go where nothing else fits).
func _best_cell(type_id: String) -> Vector2i:
	var map = _main.map
	var r := float(Defs.TOWERS[type_id]["tiers"][0]["range"])
	var best := Vector2i(-1, -1)
	var best_score := -INF
	for c in _cells:
		if _main.towers.has(c) or (map.maze and not map.can_block(c)):
			continue
		var cover: int = map.path_coverage(c, maxf(r, 3.0))
		var score := -float(cover) if type_id == "mine" else float(cover)
		# Anti-air towers also value covering the flyers' straight line from spawn to castle.
		if Defs.TOWERS[type_id]["hits_air"] and _flight_distance(map.cell_to_world(c)) <= r:
			score += 6.0
		if score > best_score:
			best_score = score
			best = c
	return best

func _tower_summary() -> String:
	var parts := []
	for t in _main.towers.values():
		parts.append("%s%d%s" % [t.type_id.left(3), t.level() + 1, ("/" + t.spec) if t.spec != "" else ""])
	return ",".join(parts)

## Meteor the densest cluster, freeze when something is about to leak or a boss is out,
## barricade the road a few tiles before the castle while a wave is running.
func _bot_abilities() -> void:
	var enemies: Array = _main.enemies
	if enemies.is_empty():
		return
	var ab = _main.abilities
	if ab.is_ready("meteor"):
		var best_pos := Vector3.ZERO
		var best_n := 0
		for e in enemies:
			var n := 0
			for o in enemies:
				if e.global_position.distance_to(o.global_position) <= 3.0:
					n += 1
			if n > best_n:
				best_n = n
				best_pos = e.global_position
		if best_n >= 5 or (_main._boss != null and best_n >= 1):
			ab.cast("meteor", best_pos)
	if ab.is_ready("freeze"):
		var path_len: float = _main.map.path_cells.size() * 2.0
		for e in enemies:
			if e.progress > path_len * 0.8 or e.is_boss:
				ab.cast("freeze")
				break
	if ab.is_ready("barricade") and _main.waves.wave_active():
		var cells: Array = _main.map.path_cells
		ab.cast("barricade", _main.map.cell_to_world(cells[maxi(cells.size() - 5, 1)]))

func _on_game_over(won: bool, summary: Dictionary) -> void:
	print("  leaked by type: ", summary["leaked_types"])
	print("SIM_RESULT level=%s difficulty=%s won=%s lives=%d wave=%d towers=%d kills=%d leaked=%d gold_earned=%d" % [
		_main.level["id"], difficulty, won, Game.lives, summary["wave"], _main.towers.size(), summary["kills"], summary["leaked"], Game.gold_earned])
	if sim:
		get_tree().quit()
