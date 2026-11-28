extends RefCounted
## The campaign: 9 maps across 3 biomes, played in order (each map unlocks the next).
## A map has either hand-written "waves" or "gen" parameters for WaveGenerator.
## Layout legend: . build  H high ground (+range)  P road  S spawn  E castle  T trees/props  R rocks  W water

const WaveGenerator = preload("res://scripts/game/wave_generator.gd")

const BIOME_NAMES := {"meadow": "Green Meadows", "desert": "Desert Canyon", "frozen": "Frozen Peaks"}
const BIOME_ORDER := ["meadow", "desert", "frozen"]

const LEVELS := [
	{
		"id": "meadow", "name": "Meadow Crossing", "biome": "meadow", "start_gold": 250,
		"layout": [
			"TT..........TT..WWWW",
			"SPPPPPP.......T..WWW",
			"......P..H.........W",
			".T....P..HH...PPPP..",
			"......P.......P..P..",
			"..R...PPPPPPPPP..P..",
			"...........H.....P.T",
			".TT.......HH.....P..",
			"....PPPPPPPPPPPPPP..",
			"....P..........R....",
			"....P...T..H........",
			"R...PPPPPPPPPPPPPPPE",
			"..T......H.......TT.",
			"TT....R.......TTTTTT",
		],
		"waves": [
			[{"type": "grunt", "count": 6, "interval": 1.2}],
			[{"type": "grunt", "count": 8, "interval": 0.9}, {"type": "runner", "count": 5, "interval": 0.6, "delay": 1.5}],
			[{"type": "swarm", "count": 18, "interval": 0.25}, {"type": "grunt", "count": 6, "interval": 0.8, "delay": 1.5}],
			[{"type": "brute", "count": 3, "interval": 3.0}, {"type": "grunt", "count": 8, "interval": 0.8, "delay": 1.0}],
			[{"type": "flyer", "count": 5, "interval": 1.2}, {"type": "runner", "count": 8, "interval": 0.5, "delay": 2.0}],
			[{"type": "shield", "count": 5, "interval": 1.6}, {"type": "healer", "count": 2, "interval": 2.0}, {"type": "grunt", "count": 10, "interval": 0.6, "delay": 1.0}],
			[{"type": "splitter", "count": 6, "interval": 1.6}, {"type": "swarm", "count": 16, "interval": 0.25, "delay": 2.0}],
			[{"type": "ghost", "count": 8, "interval": 1.1}, {"type": "brute", "count": 3, "interval": 2.5, "delay": 1.0}],
			[{"type": "burrower", "count": 8, "interval": 1.0}, {"type": "flyer", "count": 8, "interval": 0.8, "delay": 2.0}],
			[{"type": "brute", "count": 5, "interval": 2.0}, {"type": "healer", "count": 3, "interval": 1.5}, {"type": "shield", "count": 6, "interval": 1.2}, {"type": "runner", "count": 14, "interval": 0.35, "delay": 2.0}],
			[{"type": "ghost", "count": 10, "interval": 0.8}, {"type": "splitter", "count": 8, "interval": 1.0, "delay": 1.0}, {"type": "flyer", "count": 10, "interval": 0.6, "delay": 2.0}],
			[{"type": "brute", "count": 8, "interval": 1.4}, {"type": "healer", "count": 4, "interval": 1.2}, {"type": "burrower", "count": 10, "interval": 0.7, "delay": 1.0}, {"type": "ghost", "count": 10, "interval": 0.6, "delay": 1.0}, {"type": "flyer", "count": 12, "interval": 0.5, "delay": 2.0}],
		],
	},
	{
		"id": "meadow_riverbend", "name": "Riverbend", "biome": "meadow", "start_gold": 260,
		"layout": [
			"......T..T..WW..TTT.",
			"............WWTT....",
			"T....PPPPPP.WW..R...",
			".T...P....P.WW......",
			"T.R..P....P.WW.PPPPE",
			".....P.HH.P.WW.P....",
			"SPPPPP.HH.P.WW.P....",
			"..........P.WW.P.HTT",
			"T....T....P.WW.P.HT.",
			"..........P.WW.P...T",
			"..R.T.....PPPPPP...T",
			".T....RT....WW....T.",
			"..T...TTT...WW..T...",
			"...TTTT..T..WW.T.T..",
		],
		"gen": {"count": 12, "base": 9.0, "growth": 1.3, "roster": [["grunt", 1], ["runner", 2], ["swarm", 3], ["flyer", 4], ["brute", 5], ["shield", 6], ["healer", 7], ["splitter", 8], ["ghost", 9], ["burrower", 10], ["sapper", 11]]},
	},
	{
		"id": "meadow_hillfort", "name": "Hill Fort", "biome": "meadow", "start_gold": 280,
		"layout": [
			"....................",
			"SPPPPPPPPPPPPPPPPP.T",
			".................P.T",
			"T................P..",
			"T.PPPPPPPPPPPPP..P.T",
			"..P.....HHHHH.P..P..",
			"T.P.H.......T.P.HP..",
			"..P.H.PPPPE.R.P.HP..",
			"..P...P.......P..P.T",
			"T.P.R.PPPPPPPPP..P.T",
			"..P.R............P.T",
			"..P..............P..",
			"R.PPPPPPPPPPPPPPPP..",
			"....................",
		],
		"gen": {"count": 14, "base": 9.0, "growth": 1.28, "boss": "warlord", "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 4], ["shield", 5], ["healer", 6], ["splitter", 7], ["ghost", 8], ["burrower", 9], ["sapper", 9]]},
	},
	{
		"id": "desert_dunes", "name": "Dune Road", "biome": "desert", "start_gold": 300,
		"layout": [
			"...T..TT.....T..T...",
			"..T.................",
			"....PPPPPP....PPPPPE",
			"....P....P....P.....",
			"..R.P.R..P.T..P...TT",
			"T...P....P....P.....",
			"T.R.P.HH.P....P.....",
			"....P....P.HH.P...T.",
			"TT..P..R.P.T..P.HHT.",
			".T..P....P..T.P.....",
			"....P....P....P.....",
			"SPPPP....PPPPPP..WW.",
			"......TT.........WW.",
			".TT.TT.....TTTT.T...",
		],
		"gen": {"count": 14, "base": 9.0, "growth": 1.285, "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 4], ["shield", 5], ["burrower", 6], ["healer", 7], ["splitter", 8], ["ghost", 9], ["sapper", 8]]},
	},
	{
		"id": "desert_canyon", "name": "Canyon Pass", "biome": "desert", "start_gold": 320,
		"layout": [
			".TT.......S.TT..TT.T",
			"TTT.......P.TT.T.T.T",
			"..........P.........",
			"...PPPPPPPP.........",
			"...P.............T..",
			"...P.HHHH...HHH.....",
			".T.P.....T.........T",
			"T..P................",
			".T.PPPPPPPPPPPPPP..T",
			"T...............P...",
			".T.T..HHHR.RHHR.P.T.",
			"...........R....P...",
			"....T.TT.T..T.T.PPPE",
			"..T..TT...T..T......",
		],
		"gen": {"count": 14, "base": 9.0, "growth": 1.285, "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 3], ["shield", 4], ["burrower", 5], ["healer", 5], ["splitter", 6], ["ghost", 7], ["sapper", 7]]},
	},
	{
		"id": "desert_keep", "name": "Sandstone Keep", "biome": "desert", "start_gold": 340,
		"layout": [
			"T.......TT....TT...T",
			"...............T...T",
			"SPPPPPPPP.TRR.....T.",
			"........P...........",
			"T...HH..P...PPPPPP..",
			"T.......P...P....P..",
			"..PPPPPPP...P....P..",
			"..P.........P.HH.P..",
			"..P..HH...H.P....P..",
			"T.P...T.....P..T.P..",
			"..P.........P..R.P.T",
			"..PPPPPPPPPPP..R.P..",
			"T.............TT.P.T",
			"T...TTT..T.T.....E..",
		],
		"gen": {"count": 15, "base": 9.0, "growth": 1.275, "boss": "colossus", "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 3], ["shield", 4], ["burrower", 4], ["healer", 5], ["splitter", 6], ["ghost", 6], ["sapper", 6]]},
	},
	{
		"id": "frozen_icefall", "name": "Icefall", "biome": "frozen", "start_gold": 340,
		"layout": [
			"T...................",
			"...PPPPPPPPPPPPPPPPS",
			"...P................",
			"T..P....HHH........T",
			"T..P...........T.T.T",
			"T..P..............T.",
			"...PPPPPPPPPPPPPP..T",
			"................P..T",
			"T.......HHH.TR..P.W.",
			"TT.........RR.R.PWW.",
			"................P...",
			"EPPPPPPPPPPPPPPPP.TT",
			"..................TT",
			".T..T...........T...",
		],
		"gen": {"count": 15, "base": 9.0, "growth": 1.28, "roster": [["grunt", 1], ["runner", 1], ["swarm", 1], ["flyer", 3], ["brute", 3], ["shield", 4], ["ghost", 4], ["burrower", 5], ["healer", 5], ["splitter", 6], ["sapper", 6]]},
	},
	{
		"id": "frozen_lake", "name": "Glacier Lake", "biome": "frozen", "start_gold": 360,
		"layout": [
			".....T.......T...T..",
			"........T.T.TTT.....",
			"SPPPP.T.....R.....TT",
			"....P...............",
			"....P..R...........T",
			"T...P..T.PPPPPPP..T.",
			".T..P.HH.P.....P..T.",
			"....P.T..P.WWW.P.H..",
			"T...P....P.WWW.P.HTT",
			"....P.R..P.WWW.P...T",
			"....P....P.....P....",
			".T..PPPPPP...R.PPPPE",
			".T..........T.......",
			"T....T..T.T.T..TT..T",
		],
		"gen": {"count": 15, "base": 9.0, "growth": 1.28, "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 3], ["shield", 4], ["ghost", 4], ["burrower", 5], ["healer", 6], ["splitter", 6], ["sapper", 5]]},
	},
	{
		"id": "frozen_citadel", "name": "Frost Citadel", "biome": "frozen", "start_gold": 380,
		"layout": [
			"....................",
			".PPPPPPPPPPPPPPPPPP.",
			".P................P.",
			".P.H..............P.",
			".P.H.PPPPPPPPPPP..P.",
			".P.R.P.........P..P.",
			".P.R.PPPPPPE.R.P..P.",
			".P.R...HHHH.HH.P..P.",
			".P.............P..P.",
			".PPPPPPPPPPPPPPP..P.",
			"................H.P.",
			"..................P.",
			"SPPPPPPPPPPPPPPPPPP.",
			"....................",
		],
		"gen": {"count": 16, "base": 9.0, "growth": 1.265, "boss": "wyrm", "roster": [["grunt", 1], ["runner", 1], ["swarm", 1], ["brute", 2], ["flyer", 3], ["shield", 3], ["ghost", 4], ["burrower", 4], ["healer", 5], ["splitter", 5], ["sapper", 5]]},
	},
]

## Labyrinth mode: open fields with no road. Your towers are the walls; enemies take the shortest
## way from S to E (flyers still cut straight across). One map per biome.
const MAZES := [
	{
		"id": "maze_meadow", "name": "Meadow Maze", "biome": "meadow", "start_gold": 480, "maze": true,
		"layout": [
			"TT..........T.....TT",
			"T...................",
			"....................",
			"......R.......T.....",
			"....................",
			"..T.................",
			"S..................E",
			"....................",
			"..........W.........",
			".....T....WW........",
			"....................",
			"..............R.....",
			"T..................T",
			"TT.....T.......T..TT",
		],
		"gen": {"count": 15, "base": 9.0, "growth": 1.27, "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 4], ["shield", 5], ["healer", 6], ["splitter", 7], ["ghost", 8], ["burrower", 9], ["sapper", 10]]},
	},
	{
		"id": "maze_desert", "name": "Sand Labyrinth", "biome": "desert", "start_gold": 500, "maze": true,
		"layout": [
			"..T.......S.....T...",
			"....................",
			"...R................",
			"..........HH........",
			"......T...HH....R...",
			"....................",
			"..R..............T..",
			"....................",
			"........R...........",
			"...HH...........HH..",
			"...HH...............",
			"..........T.........",
			"....................",
			".T.......E.......T..",
		],
		"gen": {"count": 15, "base": 9.0, "growth": 1.275, "boss": "colossus", "roster": [["grunt", 1], ["runner", 1], ["swarm", 2], ["brute", 3], ["flyer", 3], ["shield", 4], ["burrower", 5], ["healer", 5], ["splitter", 6], ["ghost", 7], ["sapper", 8]]},
	},
	{
		"id": "maze_frozen", "name": "Frozen Maze", "biome": "frozen", "start_gold": 520, "maze": true,
		"layout": [
			"T..................T",
			"S...................",
			"....................",
			"......T......R......",
			"...........WW.......",
			"..R........WW.......",
			"......H.............",
			"......H......T......",
			"....................",
			"..T.........R.......",
			"....................",
			"..........T.........",
			"...................E",
			"T..................T",
		],
		"gen": {"count": 16, "base": 9.0, "growth": 1.265, "boss": "wyrm", "roster": [["grunt", 1], ["runner", 1], ["swarm", 1], ["brute", 2], ["flyer", 3], ["shield", 3], ["ghost", 4], ["burrower", 4], ["healer", 5], ["splitter", 5], ["sapper", 6]]},
	},
]

## Endless mode roster: when each type joins (bosses rotate in every 10th wave).
const ENDLESS_ROSTER := [["grunt", 1], ["runner", 2], ["swarm", 3], ["flyer", 4], ["brute", 5], ["shield", 6],
	["healer", 7], ["splitter", 8], ["ghost", 9], ["burrower", 10], ["sapper", 11]]
const ENDLESS_BOSSES := ["warlord", "colossus", "wyrm"]

static var _wave_cache := {}

static func count() -> int:
	return LEVELS.size()

static func index_of(level_id: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i]["id"] == level_id:
			return i
	return -1

static func level(index: int) -> Dictionary:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)]

## Waves for a level: hand-written ones, or generated (deterministic, cached).
static func waves(lvl: Dictionary) -> Array:
	if lvl.has("waves"):
		return lvl["waves"]
	var id: String = lvl["id"]
	if not _wave_cache.has(id):
		_wave_cache[id] = WaveGenerator.generate(id, lvl["gen"])
	return _wave_cache[id]

## Labyrinth map by index.
static func maze(index: int) -> Dictionary:
	return MAZES[clampi(index, 0, MAZES.size() - 1)]

## Any map (campaign or Labyrinth) by id; empty if unknown.
static func find(level_id: String) -> Dictionary:
	for lvl in LEVELS + MAZES:
		if lvl["id"] == level_id:
			return lvl
	return {}

## Endless wave `n` on a map (deterministic per map and wave).
static func endless_wave(level_id: String, n: int) -> Array:
	return WaveGenerator.endless_wave(level_id, n, ENDLESS_ROSTER, ENDLESS_BOSSES)

static func boss_of(lvl: Dictionary) -> String:
	return String(lvl.get("gen", {}).get("boss", ""))
