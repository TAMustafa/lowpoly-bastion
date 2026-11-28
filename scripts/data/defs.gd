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
	"grunt": {"threat": 1.0, "interval": 0.8, "name": "Grunt", "hp": 60.0, "speed": 2.42, "armor": 0.0, "magic_resist": 0.0, "bounty": 5, "lives": 1, "scale": 1.0,
		"desc": "Plain foot soldier."},
	"runner": {"threat": 0.8, "interval": 0.45, "name": "Runner", "hp": 34.0, "speed": 4.4, "armor": 0.0, "magic_resist": 0.0, "bounty": 4, "lives": 1, "scale": 0.85,
		"desc": "Fast and fragile."},
	"brute": {"threat": 4.0, "interval": 2.2, "name": "Brute", "hp": 240.0, "speed": 1.49, "armor": 0.5, "magic_resist": 0.0, "bounty": 14, "lives": 2, "scale": 1.3,
		"desc": "Heavy armor halves physical damage. Use magic."},
	"swarm": {"threat": 0.3, "interval": 0.25, "name": "Swarmling", "hp": 14.0, "speed": 3.52, "armor": 0.0, "magic_resist": 0.0, "bounty": 2, "lives": 1, "scale": 0.55,
		"desc": "Comes in packs. Splash and fire excel."},
	"shield": {"threat": 3.0, "interval": 1.4, "name": "Shieldbearer", "hp": 160.0, "speed": 1.98, "armor": 0.2, "magic_resist": 0.75, "bounty": 10, "lives": 1, "scale": 1.1,
		"desc": "Magic shield resists magic. Use physical damage."},
	"healer": {"threat": 2.5, "interval": 1.6, "name": "Healer", "hp": 90.0, "speed": 2.2, "armor": 0.0, "magic_resist": 0.2, "bounty": 10, "lives": 1, "scale": 1.0,
		"heal_radius": 3.0, "heal_hps": 10.0, "desc": "Heals nearby enemies. Kill it first."},
	"splitter": {"threat": 3.0, "interval": 1.5, "name": "Splitter", "hp": 140.0, "speed": 2.09, "armor": 0.0, "magic_resist": 0.0, "bounty": 8, "lives": 1, "scale": 1.15,
		"split_type": "swarm", "split_count": 3, "desc": "Bursts into Swarmlings when killed."},
	"flyer": {"threat": 1.5, "interval": 0.8, "name": "Flyer", "hp": 45.0, "speed": 2.42, "armor": 0.0, "magic_resist": 0.0, "bounty": 8, "lives": 1, "scale": 0.9,
		"flying": true, "desc": "Flies straight to the castle. Cannons and fire can't hit it."},
	"burrower": {"threat": 2.5, "interval": 1.0, "name": "Burrower", "hp": 130.0, "speed": 2.64, "armor": 0.3, "magic_resist": 0.0, "bounty": 9, "lives": 1, "scale": 1.0,
		"burrowing": true, "desc": "Digs underground where towers can't reach it."},
	"ghost": {"threat": 2.5, "interval": 1.0, "name": "Ghost", "hp": 100.0, "speed": 2.53, "armor": 0.0, "magic_resist": 0.0, "bounty": 9, "lives": 1, "scale": 1.0,
		"phasing": true, "desc": "While phased, immune to physical and explosive damage."},
	"sapper": {"threat": 3.0, "interval": 1.4, "name": "Sapper", "hp": 110.0, "speed": 2.4, "armor": 0.15, "magic_resist": 0.0, "bounty": 10, "lives": 1, "scale": 1.0,
		"sabotage_radius": 4.5, "sabotage_time": 2.5, "sabotage_every": 6.0,
		"desc": "Lobs bombs that knock nearby towers out for a few seconds. Kill it before it gets close."},
	# Bosses — one per biome finale. Lose 8 lives if they reach the castle.
	"warlord": {"threat": 40.0, "interval": 1.0, "name": "Grunt Warlord", "hp": 2400.0, "speed": 1.0, "armor": 0.4,
		"magic_resist": 0.0, "bounty": 150, "lives": 8, "scale": 2.2, "boss": true,
		"summon_type": "grunt", "summon_count": 4, "summon_every": 5.0, "enrage_at": 0.4,
		"desc": "Boss. Heavily armored; calls in Grunts every few seconds."},
	"colossus": {"threat": 60.0, "interval": 1.0, "name": "Sand Colossus", "hp": 4200.0, "speed": 0.8, "armor": 0.3,
		"magic_resist": 0.3, "bounty": 220, "lives": 8, "scale": 2.4, "boss": true,
		"aura_radius": 4.0, "aura_reduction": 0.5, "enrage_at": 0.35,
		"desc": "Boss. Nearby enemies take 50% less damage. Pull them apart."},
	"wyrm": {"threat": 70.0, "interval": 1.0, "name": "Frost Wyrm", "hp": 3800.0, "speed": 1.0, "armor": 0.0,
		"magic_resist": 0.2, "bounty": 300, "lives": 8, "scale": 2.0, "boss": true, "flying": true,
		"stun_radius": 6.0, "stun_time": 3.0, "stun_every": 9.0, "enrage_at": 0.4,
		"desc": "Boss. Flies, and freezes nearby towers in place every few seconds."},
}

## Active abilities: unlocked by total campaign stars, used with hotkeys 7–9.
const ABILITY_ORDER := ["meteor", "freeze", "barricade"]
const ABILITIES := {
	"meteor": {"name": "Meteor Strike", "short": "Meteor", "key": "7", "cooldown": 40.0, "radius": 3.0, "damage": 260.0,
		"damage_per_wave": 35.0, "unlock_stars": 0, "aim": true,
		"desc": "Calls down a meteor: heavy fire damage in an area, air included."},
	"freeze": {"name": "Time Freeze", "short": "Freeze", "key": "8", "cooldown": 60.0, "duration": 3.5, "unlock_stars": 4, "aim": false,
		"desc": "Freezes every enemy on the map for a few seconds (bosses for half as long)."},
	"barricade": {"name": "Barricade", "short": "Barricade", "key": "9", "cooldown": 45.0, "hp": 900.0, "duration": 10.0, "unlock_stars": 9,
		"aim": true, "desc": "Blocks the road. Ground enemies stop and batter it until it breaks."},
}

const DIFFICULTY_ORDER := ["casual", "normal", "hard", "nightmare"]

## elite: share of enemies (ramping up to it by wave 10) that spawn as Elites.
## sell: sell refund ratio after the build phase; refund_phase: full refund before the next wave.
const DIFFICULTIES := {
	"casual": {"name": "Casual", "hp": 0.75, "gold": 1.25, "lives": 30, "speed": 1.0, "elite": 0.0,
		"sell": 0.7, "refund_phase": true, "desc": "Relaxed. Weaker enemies,\nno elites."},
	"normal": {"name": "Normal", "hp": 1.0, "gold": 1.0, "lives": 20, "speed": 1.0, "elite": 0.08,
		"sell": 0.7, "refund_phase": true, "desc": "The intended challenge.\nSome elite enemies."},
	"hard": {"name": "Hard", "hp": 1.2, "gold": 0.9, "lives": 10, "speed": 1.1, "elite": 0.15,
		"sell": 0.6, "refund_phase": true, "desc": "Faster enemies,\nmore elites."},
	"nightmare": {"name": "Nightmare", "hp": 1.6, "gold": 0.8, "lives": 1, "speed": 1.15, "elite": 0.25,
		"sell": 0.5, "refund_phase": false, "desc": "Elites everywhere.\nNo free refunds."},
}

## Elite variant: tougher, quicker, worth more gold and costs an extra life.
const ELITE := {"hp": 2.0, "speed": 1.15, "bounty": 2.0, "lives": 1, "scale": 1.18}

## Game modes (menu tabs).
const MODE_ORDER := ["campaign", "endless", "maze", "sandbox"]
const MODES := {
	"campaign": {"name": "Campaign", "desc": "Nine maps across three biomes. Win to unlock the next map and earn stars."},
	"endless": {"name": "Endless", "desc": "Waves never stop. How far can you get? Boss every 10 waves."},
	"maze": {"name": "Labyrinth", "desc": "No road: your towers are the walls. Enemies take the shortest way, so build a long maze."},
	"sandbox": {"name": "Sandbox", "desc": "Unlimited gold, no lives lost. Spawn any enemy and test builds."},
}

## Challenge modifiers (campaign, endless, labyrinth). Clearing a map with one earns its medal.
const CHALLENGE_ORDER := ["tier2", "haste", "arsenal", "fog"]
const CHALLENGES := {
	"tier2": {"name": "No Frills", "desc": "Towers can't be upgraded past Tier II."},
	"haste": {"name": "Haste", "desc": "Enemies move 60% faster.", "speed": 1.6},
	"arsenal": {"name": "Limited Arsenal", "desc": "Only Bolt Tower, Cannon and Frost Spire.", "towers": ["bolt", "cannon", "frost"]},
	"fog": {"name": "Fog of War", "desc": "No preview of the next wave."},
}

const SANDBOX_GOLD := 99999
const SELL_RATIO := 0.7
const WAVE_HP_GROWTH := 0.16
const HIGH_GROUND_RANGE_BONUS := 1.15
const BREAK_TIME := 12.0
const EARLY_BONUS_PER_SEC := 1.5
const CHAIN_JUMP_RANGE := 3.5
const BURROW_CYCLE := [3.0, 2.0]   ## seconds above ground, seconds below
const PHASE_CYCLE := [2.5, 2.0]    ## seconds solid, seconds phased

static func build_cost(tower_id: String) -> int:
	return int(TOWERS[tower_id]["tiers"][0]["cost"])

static func effective_range(base_range: float, high_ground: bool) -> float:
	return base_range * (HIGH_GROUND_RANGE_BONUS if high_ground else 1.0)

## Enemy HP multiplier for a difficulty and wave. Bosses grow at half the per-wave rate
## (their base HP already accounts for appearing at the end of a map).
static func wave_hp_multiplier(difficulty_id: String, wave_number: int, boss: bool = false) -> float:
	var growth := WAVE_HP_GROWTH * (0.5 if boss else 1.0)
	return float(DIFFICULTIES[difficulty_id]["hp"]) * (1.0 + growth * float(maxi(wave_number - 1, 0)))

static func wave_clear_bonus(wave_number: int) -> int:
	return 12 + 3 * wave_number

## Share of a wave's enemies that are Elites on this difficulty.
static func elite_rate(difficulty_id: String, wave_number: int) -> float:
	return float(DIFFICULTIES[difficulty_id]["elite"]) * clampf(float(wave_number - 2) / 8.0, 0.0, 1.0)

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
