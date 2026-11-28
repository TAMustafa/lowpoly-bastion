extends Node
## Global run state (gold, lives, difficulty) and persistent progress.

const Defs = preload("res://scripts/data/defs.gd")
const SAVE_PATH := "user://progress.cfg"

signal gold_changed(value: int)
signal lives_changed(value: int)

var difficulty_id := "normal"
var gold := 0
var lives := 0
var lives_start := 0
var gold_earned := 0
var _progress := ConfigFile.new()

func _ready() -> void:
	_progress.load(SAVE_PATH)

func difficulty() -> Dictionary:
	return Defs.DIFFICULTIES[difficulty_id]

func reset_run(start_gold: int) -> void:
	gold = int(round(start_gold * float(difficulty()["gold"])))
	lives = int(difficulty()["lives"])
	lives_start = lives
	gold_earned = 0
	gold_changed.emit(gold)
	lives_changed.emit(lives)

func spend(amount: int) -> bool:
	if amount > gold:
		return false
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
	lives = maxi(0, lives - amount)
	lives_changed.emit(lives)

# ---------------------------------------------------------------- progress

func best_stars(level_id: String, diff_id: String) -> int:
	return int(_progress.get_value(level_id, diff_id, 0))

func record_stars(level_id: String, diff_id: String, stars: int) -> void:
	if Debug.autoplay:
		return  # bot runs never touch the player's progress
	if stars > best_stars(level_id, diff_id):
		_progress.set_value(level_id, diff_id, stars)
		_progress.save(SAVE_PATH)
