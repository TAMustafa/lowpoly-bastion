extends Node
## Global run state (gold, lives, difficulty) and persistent progress.

const Defs = preload("res://scripts/data/defs.gd")
const Campaign = preload("res://scripts/data/campaign.gd")
const SAVE_PATH := "user://progress.cfg"

signal gold_changed(value: int)
signal lives_changed(value: int)

var difficulty_id := "normal"
## "campaign", "endless", "maze" (Labyrinth) or "sandbox".
var mode := "campaign"
## Active challenge modifier ids (see Defs.CHALLENGES).
var challenges: Array = []
## False for bot runs and debug screenshots: nothing is written to the player's save.
var persist := true
var gold := 0
var lives := 0
var lives_start := 0
var gold_earned := 0
var _progress := ConfigFile.new()

func _ready() -> void:
	_progress.load(SAVE_PATH)

func difficulty() -> Dictionary:
	return Defs.DIFFICULTIES[difficulty_id]

func has_challenge(id: String) -> bool:
	return active_challenges().has(id)

## Challenges that apply to this run (none in Sandbox).
func active_challenges() -> Array:
	return [] if is_sandbox() else challenges

func challenge_names() -> String:
	return ", ".join(active_challenges().map(func(id): return Defs.CHALLENGES[id]["name"]))

func is_sandbox() -> bool:
	return mode == "sandbox"

func reset_run(start_gold: int) -> void:
	gold = Defs.SANDBOX_GOLD if is_sandbox() else int(round(start_gold * float(difficulty()["gold"])))
	lives = int(difficulty()["lives"])
	lives_start = lives
	gold_earned = 0
	gold_changed.emit(gold)
	lives_changed.emit(lives)

func spend(amount: int) -> bool:
	if amount > gold:
		return false
	if is_sandbox():
		return true  # unlimited gold
	gold -= amount
	gold_changed.emit(gold)
	return true

func earn(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_earned += amount
	gold_changed.emit(gold)

## Gold returned to the player (selling) — not counted as earned income.
func refund(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func lose_lives(amount: int) -> void:
	if is_sandbox():
		return
	lives = maxi(0, lives - amount)
	lives_changed.emit(lives)

# ---------------------------------------------------------------- progress

## Best stars on a map across all difficulties.
func best_level_stars(level_id: String) -> int:
	var best := 0
	for d in Defs.DIFFICULTY_ORDER:
		best = maxi(best, best_stars(level_id, d))
	return best

## Sum of each map's best stars (unlocks abilities). Max 3 per map.
func total_stars() -> int:
	var total := 0
	for lvl in Campaign.LEVELS:
		total += best_level_stars(lvl["id"])
	return total

## The first map is always open; each later map opens once the previous one is won.
func is_unlocked(index: int) -> bool:
	return index <= 0 or best_level_stars(Campaign.level(index - 1)["id"]) > 0

func last_level() -> String:
	return String(_progress.get_value("meta", "last_level", Campaign.level(0)["id"]))

func set_last_level(level_id: String) -> void:
	if not persist:
		return
	_progress.set_value("meta", "last_level", level_id)
	_progress.save(SAVE_PATH)

## Endless: best wave reached on a map (any difficulty is stored separately).
func best_endless(level_id: String, diff_id: String) -> int:
	return int(_progress.get_value("endless_" + level_id, diff_id, 0))

## Returns true when this is a new record.
func record_endless(level_id: String, diff_id: String, wave: int) -> bool:
	if wave <= best_endless(level_id, diff_id):
		return false
	if persist:
		_progress.set_value("endless_" + level_id, diff_id, wave)
		_progress.save(SAVE_PATH)
	return true

## Challenge medals earned on a map (ids of challenges it was won with).
func medals(level_id: String) -> Array:
	return _progress.get_value("medals", level_id, [])

func record_medals(level_id: String, ids: Array) -> void:
	if not persist or ids.is_empty():
		return
	var have := medals(level_id).duplicate()
	for id in ids:
		if not have.has(id):
			have.append(id)
	_progress.set_value("medals", level_id, have)
	_progress.save(SAVE_PATH)

func best_stars(level_id: String, diff_id: String) -> int:
	return int(_progress.get_value(level_id, diff_id, 0))

func record_stars(level_id: String, diff_id: String, stars: int) -> void:
	if not persist:
		return  # bot runs never touch the player's progress
	if stars > best_stars(level_id, diff_id):
		_progress.set_value(level_id, diff_id, stars)
		_progress.save(SAVE_PATH)
