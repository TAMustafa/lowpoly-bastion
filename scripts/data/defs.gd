extends RefCounted
## Data-driven balance tables. Tune numbers here.
##
## Tower stat keys (all optional except cost/range/rate):
##   damage, rate (attacks/s), range, splash, slow (fraction), slow_time, freeze (s), burn (dps), burn_time,
##   brittle (+damage taken), chains, chain_falloff, ramp (max beam multiplier), cone (deg), patch_dps,
##   cluster (bomblets), income (gold per wave), buff (+damage to towers in range)
## A tier-4 specialization may override "attack" / "projectile".

const TOWER_ORDER := ["bolt", "cannon", "frost", "arcane", "flame", "mine"]

const TOWERS := {
	"bolt": {
		"name": "Bolt Tower", "desc": "Fast single-target bolts. Hits air. Weak against armor.",
		"attack": "projectile", "projectile": "bolt", "damage_type": "physical", "hits_air": true,
		"projectile_speed": 28.0,
		"tiers": [
			{"cost": 60, "damage": 9.0, "rate": 2.2, "range": 6.5},
			{"cost": 70, "damage": 15.0, "rate": 2.6, "range": 7.0},
			{"cost": 120, "damage": 26.0, "rate": 3.0, "range": 7.8},
		],
		"specs": {
			"gatling": {"name": "Gatling", "desc": "A hail of bolts that shreds swarms.",
				"cost": 220, "damage": 20.0, "rate": 8.0, "range": 7.8},
			"sniper": {"name": "Sniper", "desc": "Massive single shots at extreme range.",
				"cost": 240, "damage": 150.0, "rate": 0.7, "range": 15.0},
		},
	},
	"cannon": {
		"name": "Cannon", "desc": "Lobbed shells damage every ground enemy in the blast.",
		"attack": "projectile", "projectile": "shell", "damage_type": "explosive", "hits_air": false,
		"projectile_speed": 12.0,
		"tiers": [
			{"cost": 100, "damage": 22.0, "rate": 0.75, "range": 7.5, "splash": 2.0},
			{"cost": 90, "damage": 38.0, "rate": 0.8, "range": 8.0, "splash": 2.3},
			{"cost": 150, "damage": 64.0, "rate": 0.85, "range": 8.8, "splash": 2.7},
		],
		"specs": {
			"mortar": {"name": "Mortar", "desc": "Huge blasts from across the map.",
				"cost": 260, "damage": 115.0, "rate": 0.55, "range": 14.0, "splash": 3.4},
			"cluster": {"name": "Cluster", "desc": "Shells burst into a ring of bomblets.",
				"cost": 250, "damage": 70.0, "rate": 0.85, "range": 9.0, "splash": 2.6, "cluster": 4},
		},
	},
	"frost": {
		"name": "Frost Spire", "desc": "Pulses of cold slow every enemy in range, air included.",
		"attack": "pulse", "damage_type": "ice", "hits_air": true,
		"tiers": [
			{"cost": 80, "damage": 4.0, "rate": 0.8, "range": 4.5, "slow": 0.35, "slow_time": 1.5},
			{"cost": 80, "damage": 7.0, "rate": 0.85, "range": 5.0, "slow": 0.45, "slow_time": 1.8},
			{"cost": 130, "damage": 12.0, "rate": 0.9, "range": 5.5, "slow": 0.55, "slow_time": 2.0},
		],
		"specs": {
			"glacier": {"name": "Glacier", "desc": "Pulses freeze enemies solid.",
				"cost": 230, "damage": 16.0, "rate": 0.7, "range": 6.0, "slow": 0.6, "slow_time": 2.2, "freeze": 0.8},
			"shatter": {"name": "Shatter", "desc": "Chilled enemies take +35% damage from everything.",
				"cost": 230, "damage": 14.0, "rate": 0.9, "range": 6.0, "slow": 0.5, "slow_time": 2.0, "brittle": 0.35},
		},
	},
	"arcane": {
		"name": "Arcane Obelisk", "desc": "Magic orbs ignore armor. Hits air.",
		"attack": "projectile", "projectile": "orb", "damage_type": "magic", "hits_air": true,
		"projectile_speed": 16.0,
		"tiers": [
			{"cost": 120, "damage": 26.0, "rate": 1.0, "range": 7.0},
			{"cost": 110, "damage": 44.0, "rate": 1.1, "range": 7.5},
			{"cost": 170, "damage": 72.0, "rate": 1.2, "range": 8.2},
		],
		"specs": {
			"chain": {"name": "Chain Lightning", "desc": "Lightning jumps between up to 5 enemies.",
				"attack": "chain", "cost": 280, "damage": 70.0, "rate": 1.1, "range": 8.5, "chains": 5, "chain_falloff": 0.8},
			"disintegrate": {"name": "Disintegrate", "desc": "A beam that grows stronger the longer it holds a target.",
				"attack": "beam", "cost": 300, "damage": 60.0, "rate": 1.0, "range": 8.5, "ramp": 3.0},
		},
	},
	"flame": {
		"name": "Flame Brazier", "desc": "Short-range fire cone sets ground enemies ablaze.",
		"attack": "cone", "damage_type": "fire", "hits_air": false,
		"tiers": [
			{"cost": 90, "damage": 6.0, "rate": 4.0, "range": 4.0, "burn": 6.0, "burn_time": 2.5, "cone": 40.0},
			{"cost": 80, "damage": 10.0, "rate": 4.0, "range": 4.3, "burn": 10.0, "burn_time": 2.5, "cone": 40.0},
			{"cost": 140, "damage": 16.0, "rate": 4.0, "range": 4.6, "burn": 16.0, "burn_time": 3.0, "cone": 40.0},
		],
		"specs": {
			"inferno": {"name": "Inferno", "desc": "A focused fire beam that melts single targets.",
				"attack": "beam", "cost": 260, "damage": 50.0, "rate": 1.0, "range": 5.2, "ramp": 4.0, "burn": 20.0, "burn_time": 3.0},
			"napalm": {"name": "Napalm", "desc": "Leaves burning patches on the road.",
				"cost": 240, "damage": 16.0, "rate": 4.0, "range": 5.0, "burn": 20.0, "burn_time": 3.0, "cone": 45.0, "patch_dps": 30.0},
		},
	},
	"mine": {
		"name": "Gold Mine", "desc": "Produces gold at the start of every wave. Doesn't attack.",
		"attack": "income", "damage_type": "", "hits_air": false,
		"tiers": [
			{"cost": 100, "rate": 0.0, "range": 0.0, "income": 25},
			{"cost": 100, "rate": 0.0, "range": 0.0, "income": 40},
			{"cost": 150, "rate": 0.0, "range": 0.0, "income": 60},
		],
		"specs": {
			"treasury": {"name": "Treasury", "desc": "A vault that pays out a fortune every wave.",
				"cost": 250, "rate": 0.0, "range": 0.0, "income": 100},
			"banner": {"name": "War Banner", "desc": "Nearby towers deal +25% damage.",
				"cost": 220, "rate": 0.0, "range": 5.0, "income": 25, "buff": 0.25},
		},
	},
}

## Enemy flags: flying, phasing, burrowing, heal_radius/heal_hps, split_type/split_count.
const ENEMIES := {
	"grunt": {"name": "Grunt", "hp": 60.0, "speed": 2.2, "armor": 0.0, "magic_resist": 0.0, "bounty": 5, "lives": 1, "scale": 1.0,
		"desc": "Plain foot soldier."},
	"runner": {"name": "Runner", "hp": 34.0, "speed": 4.0, "armor": 0.0, "magic_resist": 0.0, "bounty": 4, "lives": 1, "scale": 0.85,
		"desc": "Fast and fragile."},
	"brute": {"name": "Brute", "hp": 240.0, "speed": 1.35, "armor": 0.5, "magic_resist": 0.0, "bounty": 14, "lives": 2, "scale": 1.3,
		"desc": "Heavy armor halves physical damage. Use magic."},
	"swarm": {"name": "Swarmling", "hp": 14.0, "speed": 3.2, "armor": 0.0, "magic_resist": 0.0, "bounty": 2, "lives": 1, "scale": 0.55,
		"desc": "Comes in packs. Splash and fire excel."},
	"shield": {"name": "Shieldbearer", "hp": 160.0, "speed": 1.8, "armor": 0.2, "magic_resist": 0.75, "bounty": 10, "lives": 1, "scale": 1.1,
		"desc": "Magic shield resists magic. Use physical damage."},
	"healer": {"name": "Healer", "hp": 90.0, "speed": 2.0, "armor": 0.0, "magic_resist": 0.2, "bounty": 10, "lives": 1, "scale": 1.0,
		"heal_radius": 3.0, "heal_hps": 10.0, "desc": "Heals nearby enemies. Kill it first."},
	"splitter": {"name": "Splitter", "hp": 140.0, "speed": 1.9, "armor": 0.0, "magic_resist": 0.0, "bounty": 8, "lives": 1, "scale": 1.15,
		"split_type": "swarm", "split_count": 3, "desc": "Bursts into Swarmlings when killed."},
	"flyer": {"name": "Flyer", "hp": 45.0, "speed": 2.2, "armor": 0.0, "magic_resist": 0.0, "bounty": 8, "lives": 1, "scale": 0.9,
		"flying": true, "desc": "Flies straight to the castle. Cannons and fire can't hit it."},
	"burrower": {"name": "Burrower", "hp": 130.0, "speed": 2.4, "armor": 0.3, "magic_resist": 0.0, "bounty": 9, "lives": 1, "scale": 1.0,
		"burrowing": true, "desc": "Digs underground where towers can't reach it."},
	"ghost": {"name": "Ghost", "hp": 100.0, "speed": 2.3, "armor": 0.0, "magic_resist": 0.0, "bounty": 9, "lives": 1, "scale": 1.0,
		"phasing": true, "desc": "While phased, immune to physical and explosive damage."},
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
const CHAIN_JUMP_RANGE := 3.5
const BURROW_CYCLE := [3.0, 2.0]   ## seconds above ground, seconds below
const PHASE_CYCLE := [2.5, 2.0]    ## seconds solid, seconds phased

static func build_cost(tower_id: String) -> int:
	return int(TOWERS[tower_id]["tiers"][0]["cost"])

static func effective_range(base_range: float, high_ground: bool) -> float:
	return base_range * (HIGH_GROUND_RANGE_BONUS if high_ground else 1.0)

static func wave_hp_multiplier(difficulty_id: String, wave_number: int) -> float:
	return float(DIFFICULTIES[difficulty_id]["hp"]) * (1.0 + WAVE_HP_GROWTH * float(maxi(wave_number - 1, 0)))

static func wave_clear_bonus(wave_number: int) -> int:
	return 15 + 4 * wave_number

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
