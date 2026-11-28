extends RefCounted
## Pure damage math (unit-tested).
## Armor fully reduces physical damage, half-reduces explosive damage. Magic ignores armor.

const MAX_REDUCTION := 0.9

static func compute(base: float, damage_type: String, armor: float, magic_resist: float = 0.0) -> float:
	match damage_type:
		"physical":
			return base * (1.0 - clampf(armor, 0.0, MAX_REDUCTION))
		"explosive":
			return base * (1.0 - clampf(armor * 0.5, 0.0, MAX_REDUCTION))
		"magic":
			return base * (1.0 - clampf(magic_resist, 0.0, MAX_REDUCTION))
		_:
			return base

## Splash damage falls off linearly to 50% at the edge of the radius.
static func splash_falloff(distance: float, radius: float) -> float:
	if radius <= 0.0 or distance > radius:
		return 0.0
	return lerpf(1.0, 0.5, distance / radius)
