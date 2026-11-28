extends SceneTree
## Headless unit tests: godot --headless --path . -s res://tests/run_tests.gd

const Damage = preload("res://scripts/core/damage.gd")
const Defs = preload("res://scripts/data/defs.gd")
const Level = preload("res://scripts/data/level_meadow.gd")
const LevelMap = preload("res://scripts/map/level_map.gd")
const WaveSpawner = preload("res://scripts/game/wave_spawner.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const WaveDirector = preload("res://scripts/game/wave_director.gd")

class FakeEnemy extends RefCounted:
	var global_position := Vector3.ZERO
	var progress := 0.0
	var hp := 10.0
	var dead := false
	func _init(pos: Vector3, prog: float, health: float) -> void:
		global_position = pos
		progress = prog
		hp = health

var failures := 0
var passed := 0

func _init() -> void:
	_test_damage()
	_test_map()
	_test_spawner()
	_test_targeting()
	_test_economy()
	_test_wave_director()
	print("\n%d passed, %d failed" % [passed, failures])
	quit(1 if failures > 0 else 0)

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures += 1
		printerr("FAIL: " + msg)

func approx(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001

func _test_damage() -> void:
	check(approx(Damage.compute(100, "physical", 0.5), 50.0), "physical halved by 0.5 armor")
	check(approx(Damage.compute(100, "explosive", 0.5), 75.0), "explosive only half-affected by armor")
	check(approx(Damage.compute(100, "magic", 0.9, 0.0), 100.0), "magic ignores armor")
	check(approx(Damage.compute(100, "physical", 5.0), 10.0), "armor reduction is capped at 90%")
	check(approx(Damage.splash_falloff(0, 2), 1.0), "splash full at center")
	check(approx(Damage.splash_falloff(2, 2), 0.5), "splash half at edge")
	check(approx(Damage.splash_falloff(2.1, 2), 0.0), "no splash outside radius")

func _test_map() -> void:
	var m := LevelMap.new()
	check(m.load_layout(Level.LAYOUT), "meadow layout parses and has a full path")
	check(m.path_cells[0] == m.start and m.path_cells[-1] == m.end, "path runs from S to E")
	check(m.path_cells.size() > 40, "path is long enough (%d tiles)" % m.path_cells.size())
	check(m.waypoints().size() == m.path_cells.size() + 2, "waypoints include entry and exit points")
	var c := Vector2i(3, 4)
	check(m.world_to_cell(m.cell_to_world(c)) == c, "cell/world round trip")
	check(not m.is_buildable(m.start), "spawn is not buildable")
	check(m.is_high(Vector2i(9, 2)) and m.is_buildable(Vector2i(9, 2)), "high ground is buildable")
	var broken := LevelMap.new()
	check(not broken.load_layout(["S.P", "..E"]), "disconnected path is rejected")

func _test_spawner() -> void:
	var s := WaveSpawner.new()
	var groups := [{"type": "grunt", "count": 3, "interval": 1.0}, {"type": "runner", "count": 2, "interval": 0.5, "delay": 2.0}]
	s.start(groups)
	var spawned: Array[String] = []
	var t := 0.0
	while not s.finished and t < 60.0:
		spawned.append_array(s.update(0.1))
		t += 0.1
	check(spawned == ["grunt", "grunt", "grunt", "runner", "runner"], "spawn order: %s" % [spawned])
	check(t > 4.9 and t < 5.6, "spawn timing ~5.0-5.5s (got %.1f)" % t)
	check(WaveSpawner.total_count(groups) == 5, "total count")
	check(WaveSpawner.summary(groups) == {"grunt": 3, "runner": 2}, "summary")
	var big := WaveSpawner.new()
	big.start([{"type": "grunt", "count": 4, "interval": 0.1}])
	check(big.update(1.0).size() == 4, "large timestep spawns all due units")
	for w in Level.WAVES:
		for g in w:
			check(Defs.ENEMIES.has(g["type"]), "wave enemy type exists: %s" % g["type"])

func _test_targeting() -> void:
	var a := FakeEnemy.new(Vector3(1, 0, 0), 10.0, 50.0)
	var b := FakeEnemy.new(Vector3(2, 0, 0), 20.0, 30.0)
	var c := FakeEnemy.new(Vector3(30, 0, 0), 99.0, 500.0)
	var list := [a, b, c]
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "first") == b, "first = furthest along path")
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "last") == a, "last")
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "strong") == a, "strongest in range")
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "weak") == b, "weakest")
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "close") == a, "closest")
	b.dead = true
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "first") == a, "dead enemies are ignored")
	check(Targeting.pick([], Vector3.ZERO, 5.0, "first") == null, "empty list")
	check(Targeting.next_mode("close") == "first", "mode cycling wraps")

func _test_economy() -> void:
	check(Defs.early_call_bonus(10.0) == 15, "early call bonus")
	check(Defs.early_call_bonus(-1.0) == 0, "no negative bonus")
	check(Defs.stars_for(20, 20) == 3 and Defs.stars_for(12, 20) == 2 and Defs.stars_for(3, 20) == 1, "star thresholds")
	check(Defs.stars_for(0, 20) == 0, "no stars on defeat")
	check(approx(Defs.wave_hp_multiplier("normal", 1), 1.0), "wave 1 hp multiplier")
	check(Defs.wave_hp_multiplier("nightmare", 10) > Defs.wave_hp_multiplier("hard", 10), "difficulty scales hp")
	for id in Defs.TOWER_ORDER:
		check(Defs.TOWERS[id]["tiers"].size() == 3, "%s has 3 tiers" % id)

func _test_wave_director() -> void:
	var waves := [[{"type": "grunt", "count": 2, "interval": 1.0}], [{"type": "runner", "count": 1, "interval": 1.0}]]
	var d := WaveDirector.new(waves)
	var log := []
	d.spawn_requested.connect(func(t, w): log.append("%s@%d" % [t, w]))
	d.wave_started.connect(func(n): log.append("start%d" % n))
	d.wave_cleared.connect(func(n): log.append("clear%d" % n))
	check(d.status()[1] and d.can_call_next(), "first wave can be started")
	check(d.call_next() == 0.0, "starting wave 1 skips no break time")
	d.update(0.0)
	d.update(1.0)
	check(log == ["start1", "grunt@1", "grunt@1"], "wave 1 spawns: %s" % [log])
	check(not d.spawning and is_equal_approx(d.break_timer, Defs.BREAK_TIME), "break timer starts after spawning")
	check(not d.status()[0].is_empty() and d.status()[1], "next wave can be called early")
	d.update(5.0)
	var skipped := d.call_next()
	check(is_equal_approx(skipped, Defs.BREAK_TIME - 5.0), "early call reports skipped seconds (%.1f)" % skipped)
	d.unit_done(1)
	check(not log.has("clear1"), "wave not cleared while units remain")
	d.unit_done(1)
	check(log.has("clear1"), "wave cleared when all units done")
	d.update(0.0)
	check(d.all_waves_spawned() and not d.can_call_next(), "all waves spawned")
	check(d.preview_text() == "", "no preview after the last wave")
	var auto := WaveDirector.new(waves)
	auto.call_next()
	auto.update(5.0)
	auto.update(Defs.BREAK_TIME + 0.1)
	check(auto.wave_index == 2, "next wave starts automatically after the break")
	check(WaveDirector.new(waves).preview_text() == "Next: 2 Grunt", "preview text")
