extends RefCounted
## Timed status effects on one enemy: slow, freeze, burn (damage over time), brittle (extra damage taken).
## Pure logic (unit-tested). Stronger effects replace weaker ones; durations take the longer value.

var slow := 0.0
var slow_t := 0.0
var freeze_t := 0.0
var burn_dps := 0.0
var burn_t := 0.0
var brittle := 0.0
var brittle_t := 0.0

func apply_slow(fraction: float, duration: float) -> void:
	slow = maxf(slow if slow_t > 0.0 else 0.0, clampf(fraction, 0.0, 0.9))
	slow_t = maxf(slow_t, duration)

func apply_freeze(duration: float) -> void:
	freeze_t = maxf(freeze_t, duration)

func apply_burn(dps: float, duration: float) -> void:
	burn_dps = maxf(burn_dps if burn_t > 0.0 else 0.0, dps)
	burn_t = maxf(burn_t, duration)

func apply_brittle(amount: float, duration: float) -> void:
	brittle = maxf(brittle if brittle_t > 0.0 else 0.0, amount)
	brittle_t = maxf(brittle_t, duration)

## Movement multiplier: 0 while frozen.
func speed_factor() -> float:
	if freeze_t > 0.0:
		return 0.0
	return 1.0 - slow if slow_t > 0.0 else 1.0

func damage_taken_multiplier() -> float:
	return 1.0 + brittle if brittle_t > 0.0 else 1.0

## Advances timers; returns burn damage dealt during this step.
func tick(delta: float) -> float:
	var burn := 0.0
	if burn_t > 0.0:
		burn = burn_dps * minf(delta, burn_t)
		burn_t -= delta
	slow_t = maxf(slow_t - delta, 0.0)
	freeze_t = maxf(freeze_t - delta, 0.0)
	brittle_t = maxf(brittle_t - delta, 0.0)
	return burn

## Dominant visual state for tinting: frozen > burning > brittle > slowed > "".
func visual() -> String:
	if freeze_t > 0.0:
		return "frozen"
	if burn_t > 0.0:
		return "burning"
	if brittle_t > 0.0:
		return "brittle"
	if slow_t > 0.0:
		return "slowed"
	return ""
