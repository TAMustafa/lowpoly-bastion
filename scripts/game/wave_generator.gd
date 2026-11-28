extends RefCounted
## Deterministic wave generator for campaign maps (pure logic, unit-tested).
##
## Each wave gets a "threat budget" that grows geometrically: base * growth^(n-1).
## Enemy types join the roster at their listed wave; on its debut wave a new type gets a large
## share of the budget so the player meets it clearly. The rest is split into 1–2 groups drawn
## from the roster, weighted toward recently introduced types. A boss map ends with the boss
## plus an escort worth half of the final budget. Same level id → same waves, every time.

const Defs = preload("res://scripts/data/defs.gd")

const DEBUT_SHARE := 0.45
const GROUP_DELAY := 1.5
const BOSS_ESCORT := 0.5

## params: count, base, growth, roster ([[type, from_wave], ...]), optional boss.
static func generate(level_id: String, params: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id)
	var count := int(params["count"])
	var waves := []
	for n in range(1, count + 1):
		var budget := float(params["base"]) * pow(float(params["growth"]), n - 1)
		var roster := _roster_at(params["roster"], n)
		var groups := []
		if n == count and params.has("boss"):
			groups.append({"type": params["boss"], "count": 1, "interval": 1.0})
			budget *= BOSS_ESCORT
		var debut := _debuting(params["roster"], n)
		if not debut.is_empty():
			var share := budget * DEBUT_SHARE / debut.size()
			for t in debut:
				groups.append(_group(t, share, groups.is_empty()))
			budget *= 1.0 - DEBUT_SHARE
		var parts := 1 if budget < 10.0 else 2
		for i in parts:
			groups.append(_group(_pick(roster, rng), budget / parts, groups.is_empty()))
		waves.append(groups)
	return waves

## Endless mode: wave `n` of an unbounded run. The budget grows geometrically for 20 waves, then
## linearly (enemy HP keeps scaling on top). Every 10th wave brings a boss from `bosses` in turn.
static func endless_wave(level_id: String, n: int, roster: Array, bosses: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%d" % [level_id, n])
	var budget := 9.0 * pow(1.27, mini(n, 20) - 1) * (1.0 + 0.09 * maxi(n - 20, 0))
	var groups := []
	if n % 10 == 0:
		groups.append({"type": bosses[(n / 10 - 1) % bosses.size()], "count": 1 + (n - 1) / 30, "interval": 4.0})
		budget *= BOSS_ESCORT
	var debut := _debuting(roster, n)
	if not debut.is_empty():
		var share := budget * DEBUT_SHARE / debut.size()
		for t in debut:
			groups.append(_group(t, share, groups.is_empty()))
		budget *= 1.0 - DEBUT_SHARE
	var avail := _roster_at(roster, n)
	var parts := 1 if budget < 10.0 else (2 if budget < 120.0 else 3)
	for i in parts:
		groups.append(_group(_pick(avail, rng), budget / parts, groups.is_empty()))
	return groups

## Total threat of a wave (for tests and tuning).
static func threat(wave: Array) -> float:
	var t := 0.0
	for g in wave:
		t += float(Defs.ENEMIES[g["type"]]["threat"]) * int(g["count"])
	return t

static func _group(type_id: String, budget: float, first: bool) -> Dictionary:
	var e: Dictionary = Defs.ENEMIES[type_id]
	var n := maxi(1, roundi(budget / float(e["threat"])))
	var g := {"type": type_id, "count": n, "interval": float(e["interval"])}
	if not first:
		g["delay"] = GROUP_DELAY
	return g

static func _roster_at(roster: Array, wave: int) -> Array:
	var out := []
	for entry in roster:
		if int(entry[1]) <= wave:
			out.append(entry)
	return out

static func _debuting(roster: Array, wave: int) -> Array:
	var out := []
	for entry in roster:
		if int(entry[1]) == wave and wave > 1:
			out.append(String(entry[0]))
	return out

## Weighted pick favoring types introduced more recently (weight = 1 + intro wave).
static func _pick(roster: Array, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for entry in roster:
		total += 1.0 + float(entry[1])
	var r := rng.randf() * total
	for entry in roster:
		r -= 1.0 + float(entry[1])
		if r <= 0.0:
			return String(entry[0])
	return String(roster[-1][0])
