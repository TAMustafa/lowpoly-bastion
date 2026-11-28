extends RefCounted
## Shared low-poly color palette. Every procedural mesh pulls from here so the style stays consistent.

const GRASS_A := Color(0.545, 0.765, 0.29)
const GRASS_B := Color(0.486, 0.702, 0.259)
const GRASS_DARK := Color(0.333, 0.545, 0.184)
const HIGH_TOP := Color(0.612, 0.8, 0.396)
const PATH := Color(0.902, 0.788, 0.561)
const DIRT := Color(0.553, 0.431, 0.388)
const DIRT_DARK := Color(0.427, 0.298, 0.255)
const ROCK := Color(0.62, 0.62, 0.62)
const ROCK_DARK := Color(0.46, 0.46, 0.46)
const WATER := Color(0.31, 0.765, 0.969)
const OCEAN := Color(0.25, 0.62, 0.85)
const LEAF_A := Color(0.263, 0.627, 0.278)
const LEAF_B := Color(0.18, 0.49, 0.196)
const LEAF_C := Color(0.4, 0.733, 0.416)
const TRUNK := Color(0.475, 0.333, 0.282)
const STONE := Color(0.69, 0.745, 0.773)
const STONE_DARK := Color(0.47, 0.565, 0.612)
const WOOD := Color(0.631, 0.533, 0.498)
const WOOD_DARK := Color(0.427, 0.298, 0.255)
const IRON := Color(0.27, 0.353, 0.392)
const GOLD := Color(1.0, 0.792, 0.157)
const ROOF := Color(0.898, 0.224, 0.208)
const CRYSTAL := Color(0.302, 0.816, 0.882)
const WHITE := Color(0.96, 0.96, 0.96)
const BLACK := Color(0.08, 0.08, 0.1)

const GRUNT := Color(0.898, 0.451, 0.451)
const RUNNER := Color(1.0, 0.718, 0.302)
const BRUTE := Color(0.584, 0.459, 0.804)

const ENEMY_COLORS := {
	"grunt": GRUNT, "runner": RUNNER, "brute": BRUTE,
	"swarm": Color(0.45, 0.62, 0.25), "shield": Color(0.35, 0.45, 0.75),
	"healer": Color(0.35, 0.75, 0.5), "splitter": Color(0.85, 0.35, 0.7),
	"flyer": Color(0.42, 0.3, 0.55), "burrower": Color(0.55, 0.4, 0.3),
	"ghost": Color(0.85, 0.9, 0.98), "sapper": Color(0.35, 0.58, 0.56),
	"warlord": Color(0.82, 0.25, 0.22), "colossus": Color(0.86, 0.66, 0.42), "wyrm": Color(0.55, 0.78, 0.95),
}

## Per-biome colors for terrain, props and sky. Keys used by MeshFactory.terrain and WorldBuilder.
const BIOMES := {
	"meadow": {
		"grass_a": GRASS_A, "grass_b": GRASS_B, "grass_dark": GRASS_DARK, "high": HIGH_TOP, "path": PATH,
		"dirt": DIRT, "dirt_dark": DIRT_DARK, "water": WATER, "rock": ROCK, "rock_dark": ROCK_DARK,
		"leaf": [LEAF_A, LEAF_B, LEAF_C], "trunk": TRUNK, "prop": "tree",
		"sky_top": Color(0.36, 0.6, 0.9), "sky_horizon": Color(0.75, 0.86, 0.95), "ocean": OCEAN,
		"fog": Color(0.72, 0.84, 0.95), "sun": Color(1.0, 0.95, 0.86),
	},
	"desert": {
		"grass_a": Color(0.93, 0.79, 0.52), "grass_b": Color(0.9, 0.75, 0.48), "grass_dark": Color(0.76, 0.6, 0.38),
		"high": Color(0.84, 0.52, 0.34), "path": Color(0.74, 0.55, 0.4), "dirt": Color(0.72, 0.46, 0.3),
		"dirt_dark": Color(0.56, 0.34, 0.23), "water": Color(0.22, 0.76, 0.78), "rock": Color(0.78, 0.47, 0.33),
		"rock_dark": Color(0.62, 0.36, 0.26), "leaf": [Color(0.36, 0.62, 0.32), Color(0.3, 0.55, 0.3), Color(0.42, 0.66, 0.36)],
		"trunk": Color(0.55, 0.42, 0.3), "prop": "cactus",
		"sky_top": Color(0.42, 0.62, 0.88), "sky_horizon": Color(0.98, 0.86, 0.7), "ocean": Color(0.22, 0.58, 0.72),
		"fog": Color(0.97, 0.87, 0.72), "sun": Color(1.0, 0.9, 0.75),
	},
	"frozen": {
		"grass_a": Color(0.93, 0.96, 0.99), "grass_b": Color(0.87, 0.91, 0.96), "grass_dark": Color(0.7, 0.78, 0.86),
		"high": Color(0.98, 0.99, 1.0), "path": Color(0.5, 0.58, 0.7), "dirt": Color(0.55, 0.62, 0.72),
		"dirt_dark": Color(0.4, 0.46, 0.56), "water": Color(0.6, 0.84, 0.96), "rock": Color(0.62, 0.67, 0.74),
		"rock_dark": Color(0.48, 0.53, 0.6), "leaf": [Color(0.18, 0.4, 0.34), Color(0.15, 0.35, 0.3), Color(0.22, 0.45, 0.38)],
		"trunk": Color(0.4, 0.3, 0.26), "prop": "pine",
		"sky_top": Color(0.52, 0.66, 0.86), "sky_horizon": Color(0.88, 0.92, 0.98), "ocean": Color(0.3, 0.46, 0.62),
		"fog": Color(0.86, 0.91, 0.97), "sun": Color(0.92, 0.95, 1.0),
	},
}

static func biome(id: String) -> Dictionary:
	return BIOMES.get(id, BIOMES["meadow"])

static func enemy_color(type_id: String) -> Color:
	return ENEMY_COLORS.get(type_id, GRUNT)
