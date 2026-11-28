extends RefCounted
## Target selection for towers. Works with any object exposing
## global_position, progress, hp, dead, flying, untargetable.

const MODES := ["first", "last", "strong", "weak", "close"]

static func next_mode(mode: String) -> String:
	var i := MODES.find(mode)
	return MODES[(i + 1) % MODES.size()]

## Whether a tower that can (or can't) hit air may target this enemy at all.
static func can_target(e: Variant, hits_air: bool) -> bool:
	return is_instance_valid(e) and not e.dead and not e.untargetable and (hits_air or not e.flying)

static func in_range(e: Variant, origin: Vector3, radius: float) -> bool:
	var p: Vector3 = e.global_position
	return Vector2(p.x - origin.x, p.z - origin.z).length_squared() <= radius * radius

static func pick(candidates: Array, origin: Vector3, radius: float, mode: String, hits_air: bool = true) -> Variant:
	var best: Variant = null
	var best_score := -INF
	for e in candidates:
		if not can_target(e, hits_air) or not in_range(e, origin, radius):
			continue
		var p: Vector3 = e.global_position
		var score: float
		match mode:
			"last":
				score = -e.progress
			"strong":
				score = e.hp
			"weak":
				score = -e.hp
			"close":
				score = -Vector2(p.x - origin.x, p.z - origin.z).length_squared()
			_:
				score = e.progress
		if score > best_score:
			best_score = score
			best = e
	return best

## All valid targets within radius (for pulses / cones / splash).
static func all_in_range(candidates: Array, origin: Vector3, radius: float, hits_air: bool) -> Array:
	var out := []
	for e in candidates:
		if can_target(e, hits_air) and in_range(e, origin, radius):
			out.append(e)
	return out
