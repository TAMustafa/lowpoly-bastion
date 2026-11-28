extends RefCounted
## Turns a wave definition (list of groups) into a timed stream of spawn events. Pure logic, unit-tested.

var groups: Array = []
var group_idx := 0
var spawned_in_group := 0
var timer := 0.0
var finished := true

func start(wave_groups: Array) -> void:
	groups = wave_groups
	group_idx = 0
	spawned_in_group = 0
	finished = groups.is_empty()
	timer = 0.0 if finished else float(groups[0].get("delay", 0.0))

## Advances time; returns the enemy type ids to spawn this step (in order).
func update(delta: float) -> Array[String]:
	var out: Array[String] = []
	if finished:
		return out
	timer -= delta
	while not finished and timer <= 0.0:
		var g: Dictionary = groups[group_idx]
		out.append(String(g["type"]))
		spawned_in_group += 1
		if spawned_in_group >= int(g["count"]):
			group_idx += 1
			spawned_in_group = 0
			if group_idx >= groups.size():
				finished = true
			else:
				timer += float(g["interval"]) + float(groups[group_idx].get("delay", 0.0))
		else:
			timer += float(g["interval"])
	return out

static func total_count(wave_groups: Array) -> int:
	var n := 0
	for g in wave_groups:
		n += int(g["count"])
	return n

## {type_id: count} summary for the next-wave preview.
static func summary(wave_groups: Array) -> Dictionary:
	var s := {}
	for g in wave_groups:
		s[g["type"]] = int(s.get(g["type"], 0)) + int(g["count"])
	return s
