extends RefCounted
## Data-driven balance tables. Tune numbers here.

const TOWER_ORDER := ["bolt", "cannon"]

const TOWERS := {
	"bolt": {
		"name": "Bolt Tower",
		"desc": "Fast single-target bolts. Weak against armor.",
		"damage_type": "physical",
		"projectile": "bolt",
		"projectile_speed": 28.0,
		"tiers": [
			{"cost": 60, "damage": 9.0, "rate": 2.2, "range": 6.5, "splash": 0.0},
			{"cost": 70, "damage": 15.0, "rate": 2.6, "range": 7.0, "splash": 0.0},
			{"cost": 120, "damage": 26.0, "rate": 3.0, "range": 7.8, "splash": 0.0},
		],
	},
	"cannon": {
		"name": "Cannon",
		"desc": "Slow, lobbed shells that damage every enemy in the blast.",
		"damage_type": "explosive",
		"projectile": "shell",
		"projectile_speed": 12.0,
		"tiers": [
			{"cost": 100, "damage": 22.0, "rate": 0.75, "range": 7.5, "splash": 2.0},
			{"cost": 90, "damage": 38.0, "rate": 0.8, "range": 8.0, "splash": 2.3},
			{"cost": 150, "damage": 64.0, "rate": 0.85, "range": 8.8, "splash": 2.7},
		],
	},
}

const ENEMIES := {
	"grunt": {"name": "Grunt", "hp": 60.0, "speed": 2.2, "armor": 0.0, "bounty": 5, "lives": 1, "scale": 1.0},
	"runner": {"name": "Runner", "hp": 34.0, "speed": 4.0, "armor": 0.0, "bounty": 4, "lives": 1, "scale": 0.85},
	"brute": {"name": "Brute", "hp": 240.0, "speed": 1.35, "armor": 0.5, "bounty": 14, "lives": 2, "scale": 1.3},
}

const DIFFICULTY_ORDER := ["casual", "normal", "hard", "nightmare"]

const DIFFICULTIES := {
	"casual": {"name": "Casual", "hp": 0.7, "gold": 1.3, "lives": 30, "speed": 1.0,
		"desc": "Relaxed. Weaker enemies,\nmore gold, 30 lives."},
	"normal": {"name": "Normal", "hp": 1.0, "gold": 1.0, "lives": 20, "speed": 1.0,
		"desc": "The intended challenge.\n20 lives."},
	"hard": {"name": "Hard", "hp": 1.35, "gold": 0.9, "lives": 10, "speed": 1.1,
		"desc": "Tougher, faster enemies.\n10 lives."},
	"nightmare": {"name": "Nightmare", "hp": 1.8, "gold": 0.8, "lives": 1, "speed": 1.15,
		"desc": "One life.\nNo mistakes."},
}

const SELL_RATIO := 0.7
const WAVE_HP_GROWTH := 0.12
const HIGH_GROUND_RANGE_BONUS := 1.15
const BREAK_TIME := 15.0
const EARLY_BONUS_PER_SEC := 1.5

static func build_cost(tower_id: String) -> int:
	return int(TOWERS[tower_id]["tiers"][0]["cost"])

static func effective_range(base_range: float, high_ground: bool) -> float:
	return base_range * (HIGH_GROUND_RANGE_BONUS if high_ground else 1.0)

static func wave_hp_multiplier(difficulty_id: String, wave_number: int) -> float:
	return float(DIFFICULTIES[difficulty_id]["hp"]) * (1.0 + WAVE_HP_GROWTH * float(maxi(wave_number - 1, 0)))

static func wave_clear_bonus(wave_number: int) -> int:
	return 10 + 3 * wave_number

static func early_call_bonus(seconds_left: float) -> int:
	return int(ceil(maxf(seconds_left, 0.0) * EARLY_BONUS_PER_SEC))

static func stars_for(lives_left: int, lives_start: int) -> int:
	if lives_left <= 0:
		return 0
	var ratio := float(lives_left) / float(maxi(lives_start, 1))
	if ratio >= 0.9:
		return 3
	if ratio >= 0.5:
		return 2
	return 1
