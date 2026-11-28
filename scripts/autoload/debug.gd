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

var _frame := 0
var _main
var _think := 0.0
var _candidates: Array[Vector2i] = []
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
			_:
				if arg.begins_with("--shot="):
					shot_path = arg.trim_prefix("--shot=")
				elif arg.begins_with("--frames="):
					shot_frames = int(arg.trim_prefix("--frames="))
				elif arg.begins_with("--difficulty="):
					difficulty = arg.trim_prefix("--difficulty=")
				elif arg.begins_with("--speed="):
					speed = float(arg.trim_prefix("--speed="))
	set_process(shot_path != "" or focus_cannon or select_tower)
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
	_main.start_game(difficulty)
	_main.set_speed(speed)
	var map = _main.map
	var cells: Array[Vector2i] = []
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if map.is_buildable(c):
				cells.append(c)
	cells.sort_custom(func(a, b): return map.path_coverage(a, 6.5) > map.path_coverage(b, 6.5))
	_candidates = cells

func _process(_delta: float) -> void:
	_frame += 1
	if _main == null:
		_main = get_tree().current_scene
	if focus_cannon:
		for t in _main.towers.values():
			if t.def["projectile"] == "shell":
				_main.rig.focus = t.global_position
				_main.rig.target_distance = 16.0
				break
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
	_think = 0.5
	if _main.wave_index() == 0:
		_main.request_next_wave()
	_bot_spend()

func _bot_spend() -> void:
	var towers: Dictionary = _main.towers
	if towers.size() < 3 + _main.wave_index():
		var type_id: String = Defs.TOWER_ORDER[1] if _build_count % 3 == 1 else Defs.TOWER_ORDER[0]
		if Game.gold < Defs.build_cost(type_id):
			return
		for c in _candidates:
			if not towers.has(c):
				if _main.try_build(type_id, c):
					_build_count += 1
				return
	var cheapest = null
	for t in towers.values():
		if t.upgrade_cost() > 0 and (cheapest == null or t.upgrade_cost() < cheapest.upgrade_cost()):
			cheapest = t
	if cheapest != null and Game.gold >= cheapest.upgrade_cost():
		_main.try_upgrade(cheapest)

func _on_game_over(won: bool, summary: Dictionary) -> void:
	print("SIM_RESULT difficulty=%s won=%s lives=%d wave=%d towers=%d kills=%d leaked=%d gold_earned=%d" % [
		difficulty, won, Game.lives, summary["wave"], _main.towers.size(), summary["kills"], summary["leaked"], Game.gold_earned])
	if sim:
		get_tree().quit()
