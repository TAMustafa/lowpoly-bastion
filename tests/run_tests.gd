extends SceneTree
## Headless unit tests: godot --headless --path . -s res://tests/run_tests.gd

const Damage = preload("res://scripts/core/damage.gd")
const Defs = preload("res://scripts/data/defs.gd")
const Campaign = preload("res://scripts/data/campaign.gd")
const WaveGenerator = preload("res://scripts/game/wave_generator.gd")
const LevelMap = preload("res://scripts/map/level_map.gd")
const WaveSpawner = preload("res://scripts/game/wave_spawner.gd")
const Targeting = preload("res://scripts/game/targeting.gd")
const WaveDirector = preload("res://scripts/game/wave_director.gd")
const StatusEffects = preload("res://scripts/core/status_effects.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Palette = preload("res://scripts/core/palette.gd")

class FakeEnemy extends RefCounted:
	var global_position := Vector3.ZERO
	var progress := 0.0
	var hp := 10.0
	var dead := false
	var flying := false
	var untargetable := false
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
	_test_status_effects()
	_test_tower_data()
	_test_meshes()
	_test_campaign()
	_test_modes()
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
	check(approx(Damage.compute(100, "physical", 0.0, 0.0, true), 0.0), "phased: immune to physical")
	check(approx(Damage.compute(100, "explosive", 0.0, 0.0, true), 0.0), "phased: immune to explosive")
	check(approx(Damage.compute(100, "magic", 0.0, 0.75, true), 25.0), "phased still takes magic (minus resist)")
	check(approx(Damage.compute(100, "fire", 0.5), 75.0), "fire half-reduced by armor")
	check(approx(Damage.compute(100, "ice", 0.9, 0.9), 100.0), "ice ignores armor and resist")
	check(Damage.in_cone(Vector3.ZERO, Vector3(0, 0, 1), Vector3(0, 0, 3), 4.0, 40.0), "point ahead is in cone")
	check(not Damage.in_cone(Vector3.ZERO, Vector3(0, 0, 1), Vector3(3, 0, 0), 4.0, 40.0), "point to the side is outside cone")
	check(not Damage.in_cone(Vector3.ZERO, Vector3(0, 0, 1), Vector3(0, 0, 5), 4.0, 40.0), "point beyond range is outside cone")

func _test_map() -> void:
	var m := LevelMap.new()
	check(m.load_layout(Campaign.level(0)["layout"]), "meadow layout parses and has a full path")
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
	for lvl in Campaign.LEVELS:
		for w in Campaign.waves(lvl):
			for g in w:
				check(Defs.ENEMIES.has(g["type"]), "%s: wave enemy type exists: %s" % [lvl["id"], g["type"]])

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
	b.dead = false
	b.flying = true
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "first", false) == a, "ground-only towers skip flyers")
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "first", true) == b, "anti-air towers can target flyers")
	a.untargetable = true
	b.flying = false
	check(Targeting.pick(list, Vector3.ZERO, 5.0, "last", true) == b, "burrowed enemies can't be targeted")
	check(Targeting.all_in_range(list, Vector3.ZERO, 5.0, true).size() == 1, "all_in_range filters untargetable")

func _test_economy() -> void:
	check(Defs.early_call_bonus(10.0) == 15, "early call bonus")
	check(Defs.early_call_bonus(-1.0) == 0, "no negative bonus")
	check(Defs.elite_rate("casual", 12) == 0.0, "no elites on casual")
	check(Defs.elite_rate("normal", 1) == 0.0 and Defs.elite_rate("normal", 10) > 0.0, "elites ramp in on normal")
	check(Defs.elite_rate("nightmare", 12) > Defs.elite_rate("hard", 12), "more elites on harder difficulties")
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
	var prog := WaveDirector.new(waves)
	check(prog.next_summary() == {"grunt": 2}, "next wave summary")
	check(not prog.wave_active() and prog.progress() == 0.0, "no active wave before start")
	prog.call_next()
	prog.update(0.0)
	check(prog.wave_active() and approx(prog.progress(), 0.0), "wave active once started")
	prog.unit_done(1)
	check(approx(prog.progress(), 0.5), "progress after one of two units")
	prog.add_units(1, 2)
	check(approx(prog.progress(), 0.25), "split offspring extend the wave (1 of 4 done)")
	prog.unit_done(1)
	prog.unit_done(1)
	prog.unit_done(1)
	check(not prog.wave_active() and approx(prog.progress(), 1.0), "wave complete")
	check(prog.next_summary() == {"runner": 1}, "summary moves to the next wave")

func _test_status_effects() -> void:
	var st := StatusEffects.new()
	check(approx(st.speed_factor(), 1.0) and st.visual() == "", "no effects by default")
	st.apply_slow(0.4, 2.0)
	st.apply_slow(0.2, 1.0)
	check(approx(st.speed_factor(), 0.6), "stronger slow wins")
	st.apply_freeze(0.5)
	check(approx(st.speed_factor(), 0.0) and st.visual() == "frozen", "freeze stops movement")
	st.tick(0.6)
	check(approx(st.speed_factor(), 0.6), "freeze wears off, slow remains")
	st.apply_burn(10.0, 1.0)
	var dmg := st.tick(0.5) + st.tick(0.5) + st.tick(0.5)
	check(approx(dmg, 10.0), "burn deals dps x duration (got %.2f)" % dmg)
	st.apply_brittle(0.35, 1.0)
	check(approx(st.damage_taken_multiplier(), 1.35), "brittle increases damage taken")
	st.tick(2.0)
	check(approx(st.damage_taken_multiplier(), 1.0) and approx(st.speed_factor(), 1.0), "all effects expire")

func _test_tower_data() -> void:
	check(Defs.TOWER_ORDER.size() == 6, "six towers")
	for id in Defs.TOWER_ORDER:
		var d: Dictionary = Defs.TOWERS[id]
		check(d["specs"].size() == 2, "%s has two specializations" % id)
		for tier in d["tiers"]:
			check(tier.has("cost") and tier.has("range") and tier.has("rate"), "%s tiers have cost/range/rate" % id)
	check(Defs.ENEMIES.size() == 14, "eleven enemy types plus three bosses")
	var seen := {}
	for lvl in Campaign.LEVELS:
		for w in Campaign.waves(lvl):
			for g in w:
				seen[g["type"]] = true
	check(seen.size() == Defs.ENEMIES.size(), "every enemy type appears in the campaign waves")
	for id in Defs.ENEMIES:
		if Defs.ENEMIES[id].has("split_type"):
			check(Defs.ENEMIES.has(Defs.ENEMIES[id]["split_type"]), "%s splits into a known enemy" % id)

func _test_meshes() -> void:
	for id in Defs.TOWER_ORDER:
		var variants := [[0, ""], [1, ""], [2, ""]]
		for spec in Defs.TOWERS[id]["specs"]:
			variants.append([3, spec])
		for v in variants:
			var base := MeshFactory.tower_base(id, v[0], v[1])
			var head := MeshFactory.tower_head(id, v[0], v[1])
			check(base.get_surface_count() == 1 and head.get_surface_count() == 1, "%s level %d %s meshes build" % [id, v[0], v[1]])
	for id in Defs.ENEMIES:
		check(MeshFactory.enemy(id).get_surface_count() == 1, "%s mesh builds" % id)
	for kind in ["bolt", "shell", "orb"]:
		check(MeshFactory.projectile(kind).get_surface_count() == 1, "%s projectile mesh builds" % kind)
	MeshFactory.clear_cache()

func _test_campaign() -> void:
	check(Campaign.count() == 9, "nine campaign maps")
	var ids := {}
	for lvl in Campaign.LEVELS:
		ids[lvl["id"]] = true
		var m := LevelMap.new()
		check(m.load_layout(lvl["layout"]), "%s: layout loads with a full road" % lvl["id"])
		check(m.path_cells.size() >= 30, "%s: road has %d tiles" % [lvl["id"], m.path_cells.size()])
		var buildable := 0
		for y in m.height:
			for x in m.width:
				if m.is_buildable(Vector2i(x, y)):
					buildable += 1
		check(buildable >= 120, "%s: %d buildable tiles" % [lvl["id"], buildable])
		check(Palette.BIOMES.has(lvl["biome"]), "%s: known biome" % lvl["id"])
		var w := Campaign.waves(lvl)
		check(w.size() >= 12, "%s: %d waves" % [lvl["id"], w.size()])
		var boss := Campaign.boss_of(lvl)
		if boss != "":
			var last_types := []
			for g in w[-1]:
				last_types.append(g["type"])
			check(last_types.has(boss), "%s: boss %s in the final wave" % [lvl["id"], boss])
	check(ids.size() == Campaign.count(), "map ids are unique")
	var lvl2 := Campaign.level(1)
	var a := WaveGenerator.generate(lvl2["id"], lvl2["gen"])
	var b := WaveGenerator.generate(lvl2["id"], lvl2["gen"])
	check(a == b, "wave generation is deterministic")
	check(WaveGenerator.threat(a[-1]) > 4.0 * WaveGenerator.threat(a[0]), "waves get harder (%.0f -> %.0f)" % [WaveGenerator.threat(a[0]), WaveGenerator.threat(a[-1])])
	var bosses := 0
	for id in Defs.ENEMIES:
		if Defs.ENEMIES[id].get("boss", false):
			bosses += 1
			check(MeshFactory.enemy(id).get_surface_count() == 1, "%s boss mesh builds" % id)
	check(bosses == 3, "three bosses")
	var last := -1
	for id in Defs.ABILITY_ORDER:
		var need := int(Defs.ABILITIES[id]["unlock_stars"])
		check(need >= last and need <= Campaign.count() * 3, "%s unlocks at %d stars" % [id, need])
		last = need

func _test_modes() -> void:
	# Labyrinth routing.
	var m := LevelMap.new()
	check(m.load_layout(["S...E", ".....", "....."], true), "open maze field loads")
	check(m.path_cells.size() == 5 and m.is_path(Vector2i(2, 0)), "maze route goes straight across (%d)" % m.path_cells.size())
	check(m.can_block(Vector2i(2, 0)), "blocking one tile leaves a detour")
	m.blocked[Vector2i(2, 0)] = true
	check(m.reroute() and m.path_cells.size() == 7 and not m.is_path(Vector2i(2, 0)), "route detours around a tower (%d)" % m.path_cells.size())
	m.blocked[Vector2i(2, 1)] = true
	check(not m.can_block(Vector2i(2, 2)), "a full wall is refused")
	check(not m.can_block(m.start) and not m.can_block(m.end), "spawn and castle can't be walled")
	check(m.solve(Vector2i(2, 1)).size() > 0, "an enemy standing on a new wall still finds a way out")
	for lvl in Campaign.MAZES:
		var mm := LevelMap.new()
		check(mm.load_layout(lvl["layout"], true), "%s: maze loads with a route" % lvl["id"])
		check(Campaign.waves(lvl).size() >= 12, "%s: has waves" % lvl["id"])
		check(Campaign.find(lvl["id"]) == lvl, "%s: findable by id" % lvl["id"])
	# Endless.
	var w1 := Campaign.endless_wave("meadow", 1)
	var w30 := Campaign.endless_wave("meadow", 30)
	check(w1 == Campaign.endless_wave("meadow", 1), "endless waves are deterministic")
	check(WaveGenerator.threat(w30) > 10.0 * WaveGenerator.threat(w1), "endless waves escalate")
	var has_boss := false
	for g in Campaign.endless_wave("meadow", 10):
		has_boss = has_boss or Defs.ENEMIES[g["type"]].get("boss", false)
	check(has_boss, "endless wave 10 has a boss")
	var d := WaveDirector.new([], func(n): return Campaign.endless_wave("meadow", n))
	check(d.is_endless() and d.total() == -1 and d.waves.size() == 2, "endless director pre-generates the next wave")
	for i in 3:
		d.call_next()
		d.update(100.0)
	check(d.wave_index == 3 and d.waves.size() >= 5 and not d.all_waves_spawned(), "endless never runs out of waves")
	# Challenges and modes.
	for id in Defs.CHALLENGE_ORDER:
		check(Defs.CHALLENGES.has(id), "challenge %s defined" % id)
	for id in Defs.CHALLENGES["arsenal"]["towers"]:
		check(Defs.TOWERS.has(id), "arsenal tower %s exists" % id)
	for id in Defs.MODE_ORDER:
		check(Defs.MODES.has(id), "mode %s defined" % id)
