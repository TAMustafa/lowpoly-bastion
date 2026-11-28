extends RefCounted
## Pure damage math (unit-tested).
##   physical  — fully reduced by armor; nothing while a ghost is phased
##   explosive — half-reduced by armor; nothing while phased
##   fire      — half-reduced by armor
##   magic     — reduced by magic resist only
##   ice       — ignores armor and magic resist

const MAX_REDUCTION := 0.9

static func compute(base: float, damage_type: String, armor: float, magic_resist: float = 0.0, phased: bool = false) -> float:
	match damage_type:
		"physical":
			return 0.0 if phased else base * (1.0 - clampf(armor, 0.0, MAX_REDUCTION))
		"explosive":
			return 0.0 if phased else base * (1.0 - clampf(armor * 0.5, 0.0, MAX_REDUCTION))
		"fire":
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

## True if `point` lies inside a cone of `angle_deg` (full width) from `origin` facing `facing` (XZ plane).
static func in_cone(origin: Vector3, facing: Vector3, point: Vector3, radius: float, angle_deg: float) -> bool:
	var d := Vector2(point.x - origin.x, point.z - origin.z)
	if d.length() > radius:
		return false
	if d.length() < 0.5:
		return true
	var f := Vector2(facing.x, facing.z)
	if f.length_squared() < 0.0001:
		return false
	return absf(rad_to_deg(f.angle_to(d))) <= angle_deg * 0.5
