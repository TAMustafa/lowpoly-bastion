extends RefCounted
## Wave flow for one level: start/auto-start waves, break timer between waves, per-wave
## bookkeeping for clear bonuses, and the next-wave status shown in the HUD. Pure logic (unit-tested);
## the main scene turns its signals into enemies, sounds and gold.

const Defs = preload("res://scripts/data/defs.gd")
const WaveSpawner = preload("res://scripts/game/wave_spawner.gd")

signal wave_started(number: int)
signal wave_cleared(number: int)
signal spawn_requested(type_id: String, wave: int)

var waves: Array = []
var wave_index := 0       ## number of waves started so far
var spawning := false
var break_timer := -1.0   ## > 0 while counting down to an automatic next wave
## Endless mode: when set, called with a wave number (1-based) to generate waves on demand.
var generator := Callable()

var _spawner := WaveSpawner.new()
var _remaining := {}
var _totals := {}
var _preview_for := -1
var _preview := ""

func _init(level_waves: Array, wave_generator: Callable = Callable()) -> void:
	waves = level_waves.duplicate()
	generator = wave_generator
	_extend()

func is_endless() -> bool:
	return generator.is_valid()

## Number of waves (-1 in endless mode).
func total() -> int:
	return -1 if is_endless() else waves.size()

## Endless: keep at least the current and the next wave generated.
func _extend() -> void:
	if not is_endless():
		return
	while waves.size() < wave_index + 2:
		waves.append(generator.call(waves.size() + 1))

func can_call_next() -> bool:
	return not spawning and wave_index < waves.size()

func all_waves_spawned() -> bool:
	return not is_endless() and wave_index >= waves.size() and not spawning

## Starts the next wave now. Returns the seconds that were left on the break timer
## (the caller turns that into an early-call bonus); 0 when nothing was skipped.
func call_next() -> float:
	if not can_call_next():
		return 0.0
	var skipped := maxf(break_timer, 0.0)
	_begin_next()
	return skipped

func update(delta: float) -> void:
	if spawning:
		for type_id in _spawner.update(delta):
			spawn_requested.emit(type_id, wave_index)
		if _spawner.finished:
			spawning = false
			if wave_index < waves.size():
				break_timer = Defs.BREAK_TIME
	elif break_timer > 0.0:
		break_timer -= delta
		if break_timer <= 0.0:
			_begin_next()

## Extra units joined a wave mid-flight (e.g. a Splitter's offspring).
func add_units(wave: int, count: int) -> void:
	_remaining[wave] = int(_remaining.get(wave, 0)) + count
	_totals[wave] = int(_totals.get(wave, 0)) + count

## Call once per enemy of `wave` that died or leaked.
func unit_done(wave: int) -> void:
	_remaining[wave] = int(_remaining.get(wave, 1)) - 1
	if _remaining[wave] == 0:
		wave_cleared.emit(wave)

## {enemy_type: count} for the upcoming wave; empty after the last wave.
func next_summary() -> Dictionary:
	return {} if wave_index >= waves.size() else WaveSpawner.summary(waves[wave_index])

## Share of the latest wave's units already killed or leaked (0..1).
func progress() -> float:
	var t := int(_totals.get(wave_index, 0))
	return 0.0 if t == 0 else 1.0 - float(_remaining.get(wave_index, 0)) / float(t)

## True while the latest wave still has units spawning or alive.
func wave_active() -> bool:
	return wave_index > 0 and int(_remaining.get(wave_index, 0)) > 0

## "Next: 6 Grunt, 4 Runner" for the upcoming wave (cached per wave).
func preview_text() -> String:
	if wave_index >= waves.size():
		return ""
	if _preview_for != wave_index:
		_preview_for = wave_index
		var parts := []
		var summary := WaveSpawner.summary(waves[wave_index])
		for id in summary:
			parts.append("%d %s" % [summary[id], Defs.ENEMIES[id]["name"]])
		_preview = "Next: " + ", ".join(parts)
	return _preview

## Button label + enabled state for the next-wave control.
func status() -> Array:
	if wave_index == 0:
		return ["Start Wave 1  [Space]", true]
	if spawning:
		return ["Wave %d incoming…" % wave_index, false]
	if wave_index >= waves.size():
		return ["Final wave!", false]
	if break_timer <= 0.0:
		return ["Start Wave %d  [Space]" % (wave_index + 1), true]
	return ["Next wave in %ds  ·  +%dg early" % [maxi(ceili(break_timer), 0), Defs.early_call_bonus(break_timer)], true]

func _begin_next() -> void:
	break_timer = -1.0
	var groups: Array = waves[wave_index]
	wave_index += 1
	_remaining[wave_index] = WaveSpawner.total_count(groups)
	_totals[wave_index] = _remaining[wave_index]
	_spawner.start(groups)
	spawning = true
	_extend()
	wave_started.emit(wave_index)
