extends RefCounted
## Procedural flat-shaded low-poly meshes. Parts are merged into a single ArrayMesh with
## per-face vertex colors, so each model is one draw call. These are placeholders until
## Meshy models replace enemies/props; terrain and tiles stay procedural.

const P = preload("res://scripts/core/palette.gd")
const LevelMap = preload("res://scripts/map/level_map.gd")

static var _material: StandardMaterial3D
static var _cache := {}

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.9
		_material.metallic_specular = 0.2
	return _material

# ---------------------------------------------------------------- builder

class Builder extends RefCounted:
	var st := SurfaceTool.new()

	func _init(mat: Material) -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)

	## Adds a primitive mesh. `jitter` displaces vertices (deterministically) for an organic look;
	## `shade` adds slight per-face brightness variation.
	func add(mesh: Mesh, xform: Transform3D, color: Color, jitter: float = 0.0, shade: float = 0.05) -> void:
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in verts.size():
				idx.append(i)
		for t in range(0, idx.size() - 2, 3):
			var ia := idx[t]
			var ib := idx[t + 1]
			var ic := idx[t + 2]
			var a := xform * _jit(verts[ia], jitter)
			var b := xform * _jit(verts[ib], jitter)
			var c := xform * _jit(verts[ic], jitter)
			var n := (b - a).cross(c - a)
			if n.length_squared() < 1e-10:
				continue
			var ref := xform.basis * (norms[ia] + norms[ib] + norms[ic])
			if n.dot(ref) < 0.0:
				n = -n
			n = n.normalized()
			var col := color
			if shade > 0.0:
				var f := _hash((a + b + c) / 3.0) * 2.0 - 1.0
				col = color.lightened(f * shade) if f > 0.0 else color.darkened(-f * shade)
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(a)
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(b)
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(c)

	func commit() -> ArrayMesh:
		return st.commit()

	static func _hash(v: Vector3) -> float:
		var s := sin(v.x * 12.9898 + v.y * 78.233 + v.z * 37.719) * 43758.5453
		return s - floorf(s)

	static func _jit(v: Vector3, amt: float) -> Vector3:
		if amt <= 0.0:
			return v
		var hx := _hash(v * 1.31) - 0.5
		var hy := _hash(v * 2.17 + Vector3(5.1, 1.3, 7.7)) - 0.5
		var hz := _hash(v * 3.73 + Vector3(9.2, 4.4, 2.6)) - 0.5
		return v + Vector3(hx, hy, hz) * amt

## Drops cached meshes (call on shutdown so the engine exits cleanly).
static func clear_cache() -> void:
	_cache.clear()
	_material = null

static func builder() -> Builder:
	return Builder.new(material())

# ---------------------------------------------------------------- primitives

static func cyl(r_top: float, r_bot: float, h: float, seg: int = 6) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg
	m.rings = 0
	return m

static func box(sx: float, sy: float, sz: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(sx, sy, sz)
	return m

static func ball(r: float, seg: int = 6, rings: int = 4) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m

static func xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)

static func _cached(key: String, fn: Callable) -> ArrayMesh:
	if not _cache.has(key):
		_cache[key] = fn.call()
	return _cache[key]

# ---------------------------------------------------------------- terrain

static func terrain(map: LevelMap, biome: Dictionary) -> ArrayMesh:
	var b := builder()
	var ext := map.half_extents()
	var t := LevelMap.TILE
	# Island body: dirt slab with a rocky underside.
	b.add(box(ext.x * 2.0 + 0.6, 1.6, ext.y * 2.0 + 0.6), xf(Vector3(0, -1.1, 0)), biome["dirt"], 0.0, 0.06)
	b.add(box(ext.x * 2.0 - 1.0, 1.4, ext.y * 2.0 - 1.0), xf(Vector3(0, -2.4, 0)), biome["dirt_dark"], 0.5, 0.08)
	b.add(box(ext.x * 2.0 + 0.6, 0.3, ext.y * 2.0 + 0.6), xf(Vector3(0, -0.4, 0)), biome["grass_dark"], 0.0, 0.0)
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var p := map.cell_to_world(c)
			var ch := map.char_at(c)
			var rng := RandomNumberGenerator.new()
			rng.seed = x * 7919 + y * 104729 + 17
			match ch:
				"P", "S", "E":
					_road_tile(b, map, c, p, biome, rng)
				"W":
					b.add(box(t, 0.1, t), xf(p + Vector3(0, -0.27, 0)), biome["water"], 0.0, 0.02)
					if rng.randf() < 0.3:
						b.add(box(0.5, 0.02, 0.06), xf(p + Vector3(rng.randf_range(-0.5, 0.5), -0.21, rng.randf_range(-0.6, 0.6))), biome["water"].lightened(0.35), 0.0, 0.0)
				"H":
					# Raised plateau: bevelled top on a cliff with a darker rock band.
					var top: Color = biome["high"].lightened(rng.randf_range(-0.03, 0.05))
					b.add(box(t - 0.06, 0.18, t - 0.06), xf(p + Vector3(0, 0.41, 0)), top, 0.0, 0.03)
					b.add(box(t - 0.2, 0.06, t - 0.2), xf(p + Vector3(0, 0.52, 0)), top.lightened(0.06), 0.0, 0.02)
					b.add(box(t - 0.02, 0.5, t - 0.02), xf(p + Vector3(0, 0.07, 0)), biome["rock"], 0.0, 0.08)
					b.add(box(t, 0.12, t), xf(p + Vector3(0, -0.12, 0)), biome["rock_dark"], 0.0, 0.06)
					b.add(box(t - 0.02, 0.35, t - 0.02), xf(p + Vector3(0, -0.38, 0)), biome["dirt"], 0.0, 0.05)
					if rng.randf() < 0.35:
						_ground_detail(b, p + Vector3(0, 0.55, 0), biome, rng)
				_:
					# Bevelled ground tile with a little natural color variation (no checkerboard).
					var col: Color = biome["grass_a"].lerp(biome["grass_b"], rng.randf())
					col = col.lightened(rng.randf_range(-0.02, 0.04))
					b.add(box(t - 0.06, 0.32, t - 0.06), xf(p + Vector3(0, -0.24, 0)), col.darkened(0.12), 0.0, 0.03)
					b.add(box(t - 0.2, 0.1, t - 0.2), xf(p + Vector3(0, -0.04, 0)), col, 0.0, 0.03)
					if ch == "." and rng.randf() < 0.42:
						_ground_detail(b, p + Vector3(0, 0.01, 0), biome, rng)
			if ch == "T":
				_add_props(b, p, x * 31 + y * 17, biome)
			elif ch == "R":
				_add_rock(b, p, x * 13 + y * 7, biome)
	return b.commit()

## A road tile: sunken packed earth, a few flat cobbles, and a raised curb on every side that
## borders open ground (so the road reads clearly from any camera angle).
static func _road_tile(b: Builder, map: LevelMap, c: Vector2i, p: Vector3, biome: Dictionary, rng: RandomNumberGenerator) -> void:
	var t := LevelMap.TILE
	var road: Color = biome["path"]
	b.add(box(t, 0.3, t), xf(p + Vector3(0, -0.27, 0)), road.darkened(0.05), 0.0, 0.03)
	for i in rng.randi_range(3, 5):
		var off := Vector3(rng.randf_range(-0.65, 0.65), -0.11, rng.randf_range(-0.65, 0.65))
		var w := rng.randf_range(0.28, 0.46)
		b.add(box(w, 0.05, w * rng.randf_range(0.7, 1.0)), xf(p + off, Vector3(0, rng.randf() * PI, 0)),
			road.lightened(rng.randf_range(0.04, 0.12)), 0.0, 0.04)
	for d in LevelMap.DIRS:
		var n: Vector2i = c + d
		if map.is_path(n) or not map.in_bounds(n) or map.char_at(n) == "W":
			continue
		var along := Vector3(absf(float(d.y)), 0, absf(float(d.x)))
		var size := along * (t - 0.04) + Vector3(absf(float(d.x)), 0, absf(float(d.y))) * 0.16 + Vector3(0, 0.14, 0)
		b.add(box(size.x, size.y, size.z), xf(p + Vector3(d.x, 0, d.y) * (t * 0.5 - 0.08) + Vector3(0, -0.08, 0)),
			biome["dirt"].lightened(0.08), 0.0, 0.05)

## Small, low decorations scattered on open tiles: grass tufts and flowers, pebbles and dry
## shrubs, snow lumps and ice shards. Kept tiny so towers sit on top of them cleanly.
static func _ground_detail(b: Builder, p: Vector3, biome: Dictionary, rng: RandomNumberGenerator) -> void:
	var leaves: Array = biome["leaf"]
	for i in rng.randi_range(1, 3):
		var q := p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
		match biome["prop"]:
			"cactus":
				if rng.randf() < 0.6:
					b.add(ball(rng.randf_range(0.07, 0.13), 5, 3), xf(q + Vector3(0, 0.03, 0), Vector3(0, rng.randf() * PI, 0), Vector3(1, 0.6, 1)),
						biome["rock"].lightened(0.1), 0.03, 0.06)
				else:
					for k in 3:
						b.add(cyl(0.0, 0.03, 0.22, 3), xf(q + Vector3(0, 0.1, 0), Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))),
							Color(0.7, 0.6, 0.35), 0.0, 0.05)
			"pine":
				if rng.randf() < 0.55:
					b.add(ball(rng.randf_range(0.12, 0.2), 5, 3), xf(q, Vector3.ZERO, Vector3(1.3, 0.45, 1.0)), Color(0.98, 0.99, 1.0), 0.04, 0.03)
				else:
					b.add(cyl(0.0, 0.06, rng.randf_range(0.2, 0.34), 4), xf(q + Vector3(0, 0.1, 0), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))),
						Color(0.7, 0.88, 0.98), 0.0, 0.04)
			_:
				var leaf: Color = leaves[rng.randi_range(0, leaves.size() - 1)]
				for k in 3:
					b.add(cyl(0.0, 0.035, rng.randf_range(0.16, 0.26), 3), xf(q + Vector3(0, 0.08, 0), Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))),
						leaf.lightened(0.15), 0.0, 0.05)
				if rng.randf() < 0.35:
					var petal: Color = [Color(1.0, 0.95, 0.5), Color(1.0, 0.6, 0.7), Color(0.95, 0.95, 1.0)][rng.randi_range(0, 2)]
					b.add(ball(0.06, 5, 3), xf(q + Vector3(0.12, 0.17, 0.05)), petal, 0.0, 0.0)

static func _add_props(b: Builder, p: Vector3, seed_val: int, biome: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var leaves: Array = biome["leaf"]
	for i in rng.randi_range(1, 2):
		var base := p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var s := rng.randf_range(0.8, 1.25)
		var leaf: Color = leaves[rng.randi_range(0, leaves.size() - 1)]
		match biome["prop"]:
			"cactus":
				b.add(cyl(0.2 * s, 0.24 * s, 1.5 * s, 7), xf(base + Vector3(0, 0.75 * s, 0)), leaf, 0.03)
				b.add(ball(0.2 * s, 7, 3), xf(base + Vector3(0, 1.5 * s, 0)), leaf.lightened(0.08))
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				b.add(cyl(0.12 * s, 0.12 * s, 0.4 * s, 6), xf(base + Vector3(side * 0.28 * s, 0.75 * s, 0), Vector3(0, 0, PI * 0.5)), leaf)
				b.add(cyl(0.12 * s, 0.12 * s, 0.55 * s, 6), xf(base + Vector3(side * 0.42 * s, 1.0 * s, 0)), leaf)
				b.add(ball(0.12 * s, 6, 3), xf(base + Vector3(side * 0.42 * s, 1.28 * s, 0)), Color(0.95, 0.5, 0.6))
			"pine":
				b.add(cyl(0.1 * s, 0.15 * s, 0.5 * s), xf(base + Vector3(0, 0.25 * s, 0)), biome["trunk"])
				for k in 3:
					var r := (0.75 - 0.18 * k) * s
					var y := (0.75 + 0.5 * k) * s
					b.add(cyl(0.0, r, 0.8 * s, 7), xf(base + Vector3(0, y, 0), Vector3(0, rng.randf() * PI, 0)), leaf, 0.05)
					b.add(cyl(0.0, r * 0.55, 0.35 * s, 7), xf(base + Vector3(0, y + 0.25 * s, 0)), Color(0.95, 0.97, 1.0), 0.02)
			_:
				b.add(cyl(0.12 * s, 0.18 * s, 0.7 * s), xf(base + Vector3(0, 0.35 * s, 0)), biome["trunk"])
				b.add(cyl(0.0, 0.75 * s, 1.0 * s, 7), xf(base + Vector3(0, 1.1 * s, 0), Vector3(0, rng.randf() * PI, 0)), leaf, 0.08)
				b.add(cyl(0.0, 0.58 * s, 0.85 * s, 7), xf(base + Vector3(0, 1.6 * s, 0), Vector3(0, rng.randf() * PI, 0)), leaf.lightened(0.08), 0.06)
				b.add(cyl(0.0, 0.38 * s, 0.6 * s, 6), xf(base + Vector3(0, 2.05 * s, 0)), leaf.lightened(0.15), 0.04)

static func _add_rock(b: Builder, p: Vector3, seed_val: int, biome: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	b.add(ball(0.6, 6, 3), xf(p + Vector3(0, 0.25, 0), Vector3(0, rng.randf() * TAU, 0), Vector3(1.2, 0.8, 1.0)), biome["rock"], 0.25, 0.08)
	b.add(ball(0.35, 5, 3), xf(p + Vector3(0.55, 0.12, 0.3), Vector3(0, rng.randf() * TAU, 0)), biome["rock_dark"], 0.15, 0.08)

static func ocean(color: Color) -> ArrayMesh:
	var b := builder()
	b.add(box(400, 0.2, 400), xf(Vector3(0, -2.2, 0)), color, 0.0, 0.0)
	return b.commit()

static func spawn_gate() -> ArrayMesh:
	return _cached("gate", func():
		var b := builder()
		b.add(box(0.5, 2.2, 0.5), xf(Vector3(0, 1.1, -0.85)), P.STONE_DARK, 0.04)
		b.add(box(0.5, 2.2, 0.5), xf(Vector3(0, 1.1, 0.85)), P.STONE_DARK, 0.04)
		b.add(box(0.7, 0.45, 2.4), xf(Vector3(0, 2.35, 0)), P.STONE, 0.04)
		b.add(box(0.1, 1.9, 1.2), xf(Vector3(-0.2, 0.95, 0)), Color(0.25, 0.1, 0.35), 0.0, 0.0)
		b.add(cyl(0.0, 0.25, 0.4, 4), xf(Vector3(0, 2.8, 0)), P.CRYSTAL)
		return b.commit())

static func castle() -> ArrayMesh:
	return _cached("castle", func():
		var b := builder()
		b.add(box(1.8, 1.2, 1.8), xf(Vector3(0.2, 0.6, 0)), P.STONE, 0.0, 0.05)
		for corner in [Vector3(-0.7, 0, -0.9), Vector3(-0.7, 0, 0.9), Vector3(1.1, 0, -0.9), Vector3(1.1, 0, 0.9)]:
			b.add(cyl(0.38, 0.42, 1.9), xf(corner + Vector3(0, 0.95, 0)), P.STONE_DARK)
			b.add(cyl(0.0, 0.5, 0.8), xf(corner + Vector3(0, 2.3, 0)), P.ROOF)
		b.add(cyl(0.45, 0.5, 2.4), xf(Vector3(0.2, 1.2, 0)), P.STONE)
		b.add(cyl(0.0, 0.62, 1.0), xf(Vector3(0.2, 2.9, 0)), P.ROOF)
		b.add(box(0.05, 0.8, 0.05), xf(Vector3(0.2, 3.7, 0)), P.WOOD_DARK)
		b.add(box(0.04, 0.3, 0.5), xf(Vector3(0.2, 3.95, 0.26)), P.GOLD, 0.0, 0.0)
		b.add(box(0.1, 0.9, 0.7), xf(Vector3(-0.75, 0.45, 0)), P.WOOD_DARK, 0.0, 0.0)
		return b.commit())

# ---------------------------------------------------------------- towers
# Every tower is a static base plus a head that rotates toward targets.
# level: 0..2 = tiers I–III, 3 = specialization `spec`.

const SPEC_COLORS := {
	"gatling": Color(0.95, 0.55, 0.15), "sniper": Color(0.3, 0.75, 0.35),
	"mortar": Color(0.55, 0.4, 0.3), "cluster": Color(0.95, 0.3, 0.25),
	"glacier": Color(0.85, 0.97, 1.0), "shatter": Color(0.7, 0.45, 1.0),
	"chain": Color(0.45, 0.75, 1.0), "disintegrate": Color(1.0, 0.35, 0.8),
	"inferno": Color(1.0, 0.85, 0.3), "napalm": Color(1.0, 0.45, 0.1),
	"treasury": Color(1.0, 0.82, 0.2), "banner": Color(0.9, 0.2, 0.2),
}

static func tower_head_y(type_id: String, level: int) -> float:
	match type_id:
		"cannon":
			return 0.4 + 0.7 + 0.25 * mini(level, 2) + 0.15
		"frost":
			return 1.9 + 0.3 * mini(level, 2)
		"arcane":
			return 2.3 + 0.35 * mini(level, 2)
		"flame":
			return 0.95 + 0.15 * mini(level, 2)
		"mine":
			return 0.9
		_:
			return 0.35 + 1.2 + 0.35 * mini(level, 2) + 0.18

static func tower_base(type_id: String, level: int, spec: String = "") -> ArrayMesh:
	return _cached("tb_%s_%d_%s" % [type_id, level, spec], func():
		var b := builder()
		var t := mini(level, 2)
		var accent: Color = SPEC_COLORS.get(spec, P.GOLD)
		match type_id:
			"cannon":
				var h := 0.7 + 0.25 * t
				b.add(cyl(1.0, 1.1, 0.4, 6), xf(Vector3(0, 0.2, 0)), P.STONE_DARK)
				b.add(cyl(0.78, 0.88, h, 6), xf(Vector3(0, 0.4 + h * 0.5, 0)), P.STONE)
				for i in 6:
					var a := TAU * i / 6.0
					b.add(box(0.3, 0.3, 0.3), xf(Vector3(cos(a) * 0.78, 0.4 + h + 0.12, sin(a) * 0.78), Vector3(0, -a, 0)), P.STONE_DARK)
				if t >= 1:
					b.add(cyl(0.9, 0.9, 0.12, 6), xf(Vector3(0, 0.4 + h * 0.4, 0)), P.IRON if t == 1 else P.GOLD)
				if level == 3:
					b.add(cyl(0.95, 0.95, 0.14, 6), xf(Vector3(0, 0.4 + h * 0.75, 0)), accent)
			"frost":
				var h := 1.5 + 0.3 * t
				b.add(cyl(0.85, 0.95, 0.35, 6), xf(Vector3(0, 0.175, 0)), P.STONE_DARK)
				b.add(cyl(0.3, 0.45, h, 6), xf(Vector3(0, 0.35 + h * 0.5, 0)), P.STONE)
				var shards := 3 + t
				for i in shards:
					var a := TAU * i / shards
					var sh := 0.8 + 0.25 * t
					b.add(cyl(0.0, 0.2, sh, 4), xf(Vector3(cos(a) * 0.55, 0.35 + sh * 0.45, sin(a) * 0.55), Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)), P.CRYSTAL.lightened(0.25), 0.03)
				if level == 3:
					for i in 4:
						var a := TAU * i / 4.0 + 0.4
						b.add(cyl(0.0, 0.16, 0.9, 4), xf(Vector3(cos(a) * 0.75, 0.6, sin(a) * 0.75), Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)), accent, 0.04)
			"arcane":
				var h := 1.8 + 0.35 * t
				b.add(cyl(0.85, 0.95, 0.35, 4), xf(Vector3(0, 0.175, 0), Vector3(0, PI * 0.25, 0)), P.STONE_DARK)
				b.add(cyl(0.28, 0.5, h, 4), xf(Vector3(0, 0.35 + h * 0.5, 0), Vector3(0, PI * 0.25, 0)), Color(0.3, 0.28, 0.38))
				for i in 4:
					var a := TAU * i / 4.0
					b.add(box(0.08, 0.3, 0.08), xf(Vector3(cos(a) * 0.42, 0.7 + 0.3 * t, sin(a) * 0.42)), Color(0.7, 0.45, 1.0), 0.0, 0.0)
				if t >= 2:
					b.add(cyl(0.55, 0.55, 0.1, 4), xf(Vector3(0, 0.35 + h * 0.6, 0), Vector3(0, PI * 0.25, 0)), P.GOLD)
				if level == 3:
					b.add(cyl(0.62, 0.62, 0.14, 8), xf(Vector3(0, 0.35 + h * 0.85, 0)), accent)
			"flame":
				b.add(cyl(0.9, 1.0, 0.4, 6), xf(Vector3(0, 0.2, 0)), P.STONE_DARK)
				b.add(cyl(0.55, 0.7, 0.4 + 0.15 * t, 6), xf(Vector3(0, 0.6 + 0.075 * t, 0)), P.STONE)
				b.add(cyl(0.8, 0.5, 0.35, 8), xf(Vector3(0, 0.95 + 0.15 * t - 0.1, 0)), P.IRON)
				if t >= 1:
					b.add(cyl(0.82, 0.82, 0.08, 8), xf(Vector3(0, 1.05 + 0.15 * t - 0.1, 0)), P.GOLD if t == 2 else P.IRON.lightened(0.2))
				if level == 3 and spec == "napalm":
					for sx in [-0.45, 0.45]:
						b.add(cyl(0.18, 0.18, 0.7, 8), xf(Vector3(sx, 0.75, -0.55)), accent)
				elif level == 3:
					b.add(cyl(0.86, 0.86, 0.1, 8), xf(Vector3(0, 0.55, 0)), accent)
			"mine":
				b.add(box(1.7, 0.25, 1.7), xf(Vector3(0, 0.12, 0)), P.DIRT)
				b.add(box(1.2, 0.8 + 0.15 * t, 1.0), xf(Vector3(-0.15, 0.62 + 0.07 * t, -0.15)), P.WOOD)
				b.add(box(1.4, 0.12, 1.25), xf(Vector3(-0.15, 1.08 + 0.15 * t, -0.15), Vector3(0, 0, 0.25)), P.WOOD_DARK)
				b.add(box(0.45, 0.55, 0.06), xf(Vector3(-0.15, 0.5, 0.36)), P.BLACK)
				for i in 2 + t * 2:
					b.add(ball(0.13, 5, 3), xf(Vector3(0.45 + 0.12 * (i % 3), 0.3 + 0.1 * int(i / 3), 0.45 - 0.1 * (i % 2))), P.GOLD, 0.03)
				if level == 3 and spec == "banner":
					b.add(cyl(0.05, 0.05, 2.6, 6), xf(Vector3(0.6, 1.45, -0.6)), P.WOOD_DARK)
					b.add(box(0.05, 0.6, 0.85), xf(Vector3(0.6, 2.4, -0.17)), accent)
				elif level == 3:
					b.add(ball(0.5, 8, 4), xf(Vector3(0.45, 0.4, 0.45), Vector3.ZERO, Vector3(1, 0.6, 1)), accent, 0.04)
			_:
				var h := 1.2 + 0.35 * t
				b.add(cyl(0.85, 0.95, 0.35, 6), xf(Vector3(0, 0.175, 0)), P.STONE_DARK)
				b.add(cyl(0.48, 0.62, h, 6), xf(Vector3(0, 0.35 + h * 0.5, 0)), P.WOOD)
				for i in 3:
					var a := TAU * i / 3.0 + 0.5
					b.add(box(0.12, h, 0.12), xf(Vector3(cos(a) * 0.55, 0.35 + h * 0.5, sin(a) * 0.55), Vector3(0, 0, 0.08)), P.WOOD_DARK)
				b.add(cyl(0.74, 0.6, 0.18, 6), xf(Vector3(0, 0.35 + h + 0.09, 0)), P.WOOD_DARK)
				if t >= 1:
					b.add(cyl(0.66, 0.66, 0.14, 6), xf(Vector3(0, 0.35 + h * 0.45, 0)), P.STONE)
				if t >= 2:
					for i in 6:
						var a := TAU * i / 6.0
						b.add(box(0.18, 0.28, 0.18), xf(Vector3(cos(a) * 0.68, 0.35 + h + 0.3, sin(a) * 0.68)), accent if level == 3 else P.GOLD)
		return b.commit())

static func tower_head(type_id: String, level: int, spec: String = "") -> ArrayMesh:
	return _cached("th_%s_%d_%s" % [type_id, level, spec], func():
		var b := builder()
		var t := mini(level, 2)
		var accent: Color = SPEC_COLORS.get(spec, P.GOLD)
		match type_id:
			"cannon":
				var s := 1.0 + 0.12 * t
				b.add(box(0.75 * s, 0.35, 0.7 * s), xf(Vector3(0, 0.15, -0.1)), P.WOOD_DARK)
				if spec == "mortar":
					b.add(cyl(0.4, 0.34, 0.9, 8), xf(Vector3(0, 0.6, 0.15), Vector3(0.45, 0, 0)), P.IRON)
					b.add(cyl(0.42, 0.42, 0.12, 8), xf(Vector3(0, 0.98, 0.33), Vector3(0.45, 0, 0)), accent)
				elif spec == "cluster":
					for sx in [-0.2, 0.2]:
						b.add(cyl(0.16, 0.2, 1.1, 8), xf(Vector3(sx, 0.5, 0.3), Vector3(PI * 0.5 - 0.25, 0, 0)), P.IRON)
						b.add(cyl(0.2, 0.2, 0.1, 8), xf(Vector3(sx, 0.62, 0.84), Vector3(PI * 0.5 - 0.25, 0, 0)), accent)
				else:
					b.add(cyl(0.2 * s, 0.27 * s, 1.15 * s, 8), xf(Vector3(0, 0.5, 0.3), Vector3(PI * 0.5 - 0.25, 0, 0)), P.IRON)
					b.add(cyl(0.27 * s, 0.27 * s, 0.12, 8), xf(Vector3(0, 0.62, 0.82 * s), Vector3(PI * 0.5 - 0.25, 0, 0)), P.GOLD if t >= 2 else P.IRON.darkened(0.2))
			"frost":
				var c := 0.32 + 0.06 * t
				var col := accent if level == 3 else P.CRYSTAL.lightened(0.35)
				b.add(cyl(0.0, c, c * 1.6, 4), xf(Vector3(0, 0.35 + c * 0.8, 0)), col, 0.02)
				b.add(cyl(c, 0.0, c * 1.2, 4), xf(Vector3(0, 0.35 - c * 0.6 + 0.0, 0)), col.darkened(0.1), 0.02)
			"arcane":
				var c := 0.3 + 0.05 * t
				var col := accent if level == 3 else Color(0.72, 0.45, 1.0)
				b.add(cyl(0.0, c, c * 1.3, 4), xf(Vector3(0, 0.45 + c * 0.65, 0)), col, 0.0, 0.06)
				b.add(cyl(c, 0.0, c * 1.3, 4), xf(Vector3(0, 0.45 - c * 0.65, 0)), col.darkened(0.15), 0.0, 0.06)
				if spec == "chain":
					for k in 2:
						b.add(cyl(c * 1.5, c * 1.5, 0.06, 10), xf(Vector3(0, 0.3 + 0.3 * k, 0)), Color(0.8, 0.5, 0.25))
				elif spec == "disintegrate":
					b.add(ball(0.22, 8, 4), xf(Vector3(0, 0.45, 0.4), Vector3.ZERO, Vector3(1, 1, 0.4)), Color(1, 0.75, 0.95))
			"flame":
				var col := accent if level == 3 else Color(1.0, 0.55, 0.15)
				b.add(cyl(0.0, 0.45, 0.8, 5), xf(Vector3(0, 0.35, -0.05)), col, 0.08)
				b.add(cyl(0.0, 0.3, 0.6, 5), xf(Vector3(0.12, 0.35, 0.05)), Color(1.0, 0.85, 0.3), 0.06)
				var nl := 0.9 if spec == "inferno" else 0.55
				b.add(cyl(0.1, 0.16, nl, 6), xf(Vector3(0, 0.45, 0.4 + nl * 0.3), Vector3(PI * 0.5, 0, 0)), P.IRON)
			"mine":
				b.add(ball(0.12, 5, 3), xf(Vector3(0.5, 0.0, 0.5)), P.GOLD)
			_:
				var s := 1.0 + 0.1 * t
				if spec == "gatling":
					for k in 3:
						var a := TAU * k / 3.0
						b.add(cyl(0.05, 0.05, 0.9, 6), xf(Vector3(cos(a) * 0.1, 0.25 + sin(a) * 0.1, 0.35), Vector3(PI * 0.5, 0, 0)), P.IRON)
					b.add(cyl(0.18, 0.18, 0.3, 8), xf(Vector3(0, 0.25, 0.0), Vector3(PI * 0.5, 0, 0)), accent)
				elif spec == "sniper":
					b.add(box(0.14, 0.14, 1.7), xf(Vector3(0, 0.25, 0.4)), P.WOOD_DARK)
					b.add(box(0.9, 0.06, 0.08), xf(Vector3(0, 0.25, 0.9)), accent)
					b.add(cyl(0.06, 0.06, 0.4, 6), xf(Vector3(0, 0.38, 0.2), Vector3(PI * 0.5, 0, 0)), P.BLACK)
				else:
					b.add(box(0.18, 0.18, 0.95 * s), xf(Vector3(0, 0.2, 0.05)), P.WOOD_DARK)
					b.add(box(1.15 * s, 0.08, 0.1), xf(Vector3(0, 0.22, 0.38)), P.IRON if t < 2 else P.GOLD)
					b.add(box(0.06, 0.06, 0.75 * s), xf(Vector3(0, 0.32, 0.25)), P.WHITE)
				if t >= 1:
					b.add(cyl(0.0, 0.14, 0.3, 4), xf(Vector3(0, 0.55, -0.3)), P.CRYSTAL)
		return b.commit())

# ---------------------------------------------------------------- enemies
# Modeled facing +Z with the origin at the feet.

static func enemy(type_id: String) -> ArrayMesh:
	return _cached("en_" + type_id, func():
		var b := builder()
		var col := P.enemy_color(type_id)
		match type_id:
			"runner":
				b.add(ball(0.3, 6, 4), xf(Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(0.85, 1.0, 1.25)), col, 0.03)
				b.add(cyl(0.0, 0.2, 0.5, 5), xf(Vector3(0, 0.75, 0.38), Vector3(PI * 0.5, 0, 0)), col.lightened(0.15))
				b.add(cyl(0.0, 0.08, 0.35, 4), xf(Vector3(0.12, 1.0, 0.0), Vector3(-0.5, 0, 0.3)), col.darkened(0.3))
				b.add(cyl(0.0, 0.08, 0.35, 4), xf(Vector3(-0.12, 1.0, 0.0), Vector3(-0.5, 0, -0.3)), col.darkened(0.3))
				_eyes(b, 0.8, 0.5, 0.1, 0.07)
				_feet(b, col, 0.14, 0.1, 0.35)
			"brute":
				b.add(ball(0.6, 6, 4), xf(Vector3(0, 0.85, 0), Vector3.ZERO, Vector3(1.2, 1.0, 1.0)), col, 0.05)
				b.add(box(1.1, 0.25, 0.9), xf(Vector3(0, 1.3, -0.05)), P.STONE_DARK)
				b.add(box(0.4, 0.3, 0.5), xf(Vector3(0.72, 1.15, 0)), P.STONE_DARK)
				b.add(box(0.4, 0.3, 0.5), xf(Vector3(-0.72, 1.15, 0)), P.STONE_DARK)
				b.add(ball(0.28, 6, 3), xf(Vector3(0, 1.25, 0.5)), col.lightened(0.1))
				b.add(cyl(0.0, 0.06, 0.25, 4), xf(Vector3(0.14, 1.15, 0.72), Vector3(-1.2, 0, 0)), P.WHITE)
				b.add(cyl(0.0, 0.06, 0.25, 4), xf(Vector3(-0.14, 1.15, 0.72), Vector3(-1.2, 0, 0)), P.WHITE)
				b.add(box(0.08, 0.06, 0.04), xf(Vector3(0.1, 1.32, 0.76)), P.GOLD, 0.0, 0.0)
				b.add(box(0.08, 0.06, 0.04), xf(Vector3(-0.1, 1.32, 0.76)), P.GOLD, 0.0, 0.0)
				_feet(b, col, 0.3, 0.3, 0.4)
			"swarm":
				b.add(ball(0.45, 6, 3), xf(Vector3(0, 0.4, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.3)), col, 0.03)
				b.add(ball(0.22, 5, 3), xf(Vector3(0, 0.45, 0.55)), col.darkened(0.2))
				for k in 3:
					for sx in [-1.0, 1.0]:
						b.add(box(0.5, 0.06, 0.06), xf(Vector3(sx * 0.4, 0.2, -0.25 + 0.25 * k), Vector3(0, 0, sx * 0.5)), P.BLACK)
				_eyes(b, 0.52, 0.72, 0.1, 0.08)
			"shield":
				b.add(ball(0.42, 6, 4), xf(Vector3(0, 0.75, 0)), col, 0.03)
				b.add(ball(0.3, 6, 3), xf(Vector3(0, 1.3, 0.05)), P.STONE)
				b.add(cyl(0.0, 0.32, 0.35, 6), xf(Vector3(0, 1.6, 0.05)), P.STONE_DARK)
				b.add(box(0.95, 1.1, 0.12), xf(Vector3(0, 0.8, 0.5)), Color(0.4, 0.65, 1.0), 0.0, 0.04)
				b.add(box(0.2, 0.7, 0.14), xf(Vector3(0, 0.8, 0.52)), P.GOLD, 0.0, 0.0)
				_feet(b, col, 0.2, 0.2, 0.3)
			"healer":
				b.add(cyl(0.18, 0.5, 1.2, 6), xf(Vector3(0, 0.6, 0)), col, 0.02)
				b.add(ball(0.26, 6, 3), xf(Vector3(0, 1.35, 0)), Color(0.95, 0.85, 0.7))
				b.add(cyl(0.0, 0.3, 0.4, 6), xf(Vector3(0, 1.62, 0)), col.darkened(0.15))
				b.add(box(0.32, 0.1, 0.1), xf(Vector3(0, 2.1, 0)), P.WHITE, 0.0, 0.0)
				b.add(box(0.1, 0.32, 0.1), xf(Vector3(0, 2.1, 0)), P.WHITE, 0.0, 0.0)
				b.add(cyl(0.03, 0.03, 1.8, 5), xf(Vector3(0.45, 0.9, 0.1)), P.WOOD_DARK)
				_eyes(b, 1.4, 0.24, 0.08, 0.06)
			"splitter":
				b.add(ball(0.4, 6, 4), xf(Vector3(0, 0.6, 0)), col, 0.06)
				b.add(ball(0.3, 6, 3), xf(Vector3(0.35, 0.85, -0.1)), col.lightened(0.1), 0.05)
				b.add(ball(0.28, 6, 3), xf(Vector3(-0.32, 0.9, 0.05)), col.darkened(0.1), 0.05)
				b.add(ball(0.22, 5, 3), xf(Vector3(0.05, 1.15, 0.1)), col.lightened(0.2), 0.04)
				_eyes(b, 0.75, 0.38, 0.12, 0.08)
				_feet(b, col, 0.2, 0.15, 0.25)
			"flyer":
				b.add(ball(0.32, 6, 4), xf(Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.3)), col, 0.03)
				for sx in [-1.0, 1.0]:
					b.add(box(0.9, 0.06, 0.55), xf(Vector3(sx * 0.6, 0.6, -0.05), Vector3(0, 0, sx * 0.35)), col.darkened(0.25))
					b.add(cyl(0.0, 0.07, 0.25, 4), xf(Vector3(sx * 0.15, 0.85, 0.1), Vector3(0, 0, -sx * 0.3)), col.darkened(0.3))
				_eyes(b, 0.58, 0.4, 0.1, 0.07)
			"burrower":
				b.add(ball(0.42, 6, 4), xf(Vector3(0, 0.45, -0.05), Vector3.ZERO, Vector3(1.0, 0.85, 1.35)), col, 0.04)
				b.add(cyl(0.0, 0.14, 0.3, 5), xf(Vector3(0, 0.45, 0.6), Vector3(PI * 0.5, 0, 0)), Color(0.95, 0.6, 0.65))
				for sx in [-1.0, 1.0]:
					for k in 3:
						b.add(cyl(0.0, 0.04, 0.22, 3), xf(Vector3(sx * 0.32 + sx * 0.04 * k, 0.18, 0.4), Vector3(PI * 0.5, 0, 0)), P.WHITE)
				_eyes(b, 0.62, 0.48, 0.12, 0.05)
			"warlord":
				b.add(ball(0.5, 7, 4), xf(Vector3(0, 0.7, 0), Vector3.ZERO, Vector3(1.1, 1.1, 1.0)), col, 0.04)
				b.add(box(1.0, 0.5, 0.8), xf(Vector3(0, 0.95, 0)), P.STONE_DARK)
				b.add(ball(0.3, 7, 3), xf(Vector3(0, 1.35, 0.08)), col.lightened(0.1))
				for k in 5:
					var a := TAU * k / 5.0
					b.add(cyl(0.0, 0.07, 0.25, 4), xf(Vector3(cos(a) * 0.22, 1.68, 0.08 + sin(a) * 0.22)), P.GOLD, 0.0, 0.0)
				b.add(cyl(0.24, 0.24, 0.08, 10), xf(Vector3(0, 1.58, 0.08)), P.GOLD)
				b.add(box(0.1, 1.3, 0.05), xf(Vector3(0.65, 0.9, 0.25), Vector3(0.3, 0, 0)), P.WHITE)
				b.add(box(0.35, 0.08, 0.1), xf(Vector3(0.65, 0.35, 0.1)), P.GOLD)
				_eyes(b, 1.4, 0.36, 0.11, 0.09)
				_feet(b, col, 0.25, 0.25, 0.35)
			"colossus":
				b.add(box(1.1, 0.9, 0.8), xf(Vector3(0, 1.05, 0)), col, 0.06)
				b.add(box(0.8, 0.5, 0.6), xf(Vector3(0, 0.45, 0)), col.darkened(0.15), 0.05)
				b.add(box(0.55, 0.5, 0.5), xf(Vector3(0, 1.75, 0.05)), col.lightened(0.08), 0.04)
				for sx in [-1.0, 1.0]:
					b.add(box(0.35, 0.9, 0.35), xf(Vector3(sx * 0.78, 0.95, 0.05), Vector3(0, 0, sx * 0.15)), col.darkened(0.1), 0.05)
					b.add(box(0.3, 0.45, 0.35), xf(Vector3(sx * 0.3, 0.15, 0)), col.darkened(0.25))
				b.add(box(0.1, 0.08, 0.05), xf(Vector3(0.12, 1.8, 0.31)), Color(0.4, 0.95, 1.0), 0.0, 0.0)
				b.add(box(0.1, 0.08, 0.05), xf(Vector3(-0.12, 1.8, 0.31)), Color(0.4, 0.95, 1.0), 0.0, 0.0)
				b.add(cyl(0.0, 0.2, 0.3, 4), xf(Vector3(0, 1.1, 0.42), Vector3(PI * 0.5, 0, 0)), Color(0.4, 0.95, 1.0))
			"wyrm":
				for k in 5:
					var r := 0.38 - 0.06 * k
					b.add(ball(r, 7, 4), xf(Vector3(0, 0.55 + 0.05 * k, 0.3 - 0.42 * k)), col.darkened(0.04 * k), 0.03)
				b.add(cyl(0.0, 0.12, 0.5, 5), xf(Vector3(0, 0.75, -1.9), Vector3(-PI * 0.5, 0, 0)), col.darkened(0.2))
				b.add(ball(0.3, 7, 4), xf(Vector3(0, 0.75, 0.75), Vector3.ZERO, Vector3(0.9, 0.8, 1.3)), col.lightened(0.1))
				for sx in [-1.0, 1.0]:
					b.add(cyl(0.0, 0.07, 0.4, 4), xf(Vector3(sx * 0.15, 1.05, 0.6), Vector3(-0.8, 0, sx * 0.3)), P.WHITE)
					# Swept triangular wing: a flattened 3-sided cone pointing outward.
					b.add(cyl(0.0, 0.55, 1.3, 3), xf(Vector3(sx * 0.85, 0.9, 0.05), Vector3(0, 0, -sx * PI * 0.5), Vector3(1.0, 1.0, 0.12)), Color(0.32, 0.52, 0.8), 0.0, 0.06)
				_eyes(b, 0.85, 1.05, 0.12, 0.07)
			"sapper":
				b.add(ball(0.4, 6, 4), xf(Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.9)), col, 0.04)
				b.add(ball(0.27, 6, 3), xf(Vector3(0, 1.1, 0.06)), col.lightened(0.15), 0.02)
				b.add(cyl(0.3, 0.3, 0.1, 8), xf(Vector3(0, 1.3, 0.04)), P.IRON)
				b.add(cyl(0.12, 0.2, 0.22, 6), xf(Vector3(0, 1.42, 0.04)), P.IRON.lightened(0.15))
				b.add(box(0.42, 0.1, 0.06), xf(Vector3(0, 1.13, 0.3)), P.BLACK, 0.0, 0.0)
				b.add(box(0.12, 0.08, 0.04), xf(Vector3(0.1, 1.13, 0.33)), Color(1.0, 0.75, 0.2), 0.0, 0.0)
				b.add(box(0.12, 0.08, 0.04), xf(Vector3(-0.1, 1.13, 0.33)), Color(1.0, 0.75, 0.2), 0.0, 0.0)
				# Backpack of bombs with a lit fuse.
				b.add(box(0.55, 0.5, 0.3), xf(Vector3(0, 0.75, -0.42)), P.WOOD_DARK)
				for sx in [-1.0, 1.0]:
					b.add(ball(0.17, 6, 4), xf(Vector3(sx * 0.16, 1.08, -0.45)), P.BLACK, 0.0, 0.03)
				b.add(cyl(0.02, 0.02, 0.2, 4), xf(Vector3(0.16, 1.3, -0.45)), P.WOOD)
				b.add(ball(0.06, 5, 3), xf(Vector3(0.16, 1.42, -0.45)), Color(1.0, 0.6, 0.15), 0.0, 0.0)
				_feet(b, col, 0.18, 0.14, 0.26)
			"ghost":
				b.add(cyl(0.12, 0.5, 1.1, 7), xf(Vector3(0, 0.75, 0)), col, 0.08)
				b.add(ball(0.38, 7, 4), xf(Vector3(0, 1.35, 0)), col.lightened(0.1), 0.03)
				for k in 4:
					var a := TAU * k / 4.0
					b.add(cyl(0.12, 0.0, 0.35, 4), xf(Vector3(cos(a) * 0.35, 0.12, sin(a) * 0.35)), col.darkened(0.1))
				_eyes(b, 1.38, 0.35, 0.13, 0.1)
			_:
				b.add(ball(0.42, 6, 4), xf(Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1.0, 1.05, 0.95)), col, 0.04)
				b.add(ball(0.28, 6, 3), xf(Vector3(0, 1.08, 0.08)), col.lightened(0.12), 0.02)
				b.add(cyl(0.0, 0.08, 0.3, 4), xf(Vector3(0.2, 1.33, 0.02), Vector3(0, 0, -0.5)), P.WHITE)
				b.add(cyl(0.0, 0.08, 0.3, 4), xf(Vector3(-0.2, 1.33, 0.02), Vector3(0, 0, 0.5)), P.WHITE)
				_eyes(b, 1.12, 0.33, 0.1, 0.09)
				_feet(b, col, 0.18, 0.12, 0.25)
		return b.commit())

## Gold crown floating over Elite enemies.
static func elite_crown() -> ArrayMesh:
	return _cached("elite_crown", func():
		var b := builder()
		b.add(cyl(0.26, 0.26, 0.12, 8), xf(Vector3(0, 0, 0)), P.GOLD, 0.0, 0.0)
		for k in 5:
			var a := TAU * k / 5.0
			b.add(cyl(0.0, 0.07, 0.22, 4), xf(Vector3(cos(a) * 0.22, 0.15, sin(a) * 0.22)), P.GOLD, 0.0, 0.0)
		b.add(ball(0.06, 5, 3), xf(Vector3(0, 0.08, 0.27)), Color(0.95, 0.2, 0.25), 0.0, 0.0)
		var out := b.commit()
		var m := material().duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.15)
		m.emission_energy_multiplier = 0.6
		out.surface_set_material(0, m)
		return out)

## Glowing red ring under Elite enemies.
static func elite_ring() -> ArrayMesh:
	return _cached("elite_ring", func():
		var t := TorusMesh.new()
		t.inner_radius = 0.55
		t.outer_radius = 0.68
		t.rings = 12
		t.ring_segments = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.3, 0.2, 0.7)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t.surface_get_arrays(0))
		out.surface_set_material(0, m)
		return out)

static func _eyes(b: Builder, y: float, z: float, spread: float, size: float) -> void:
	for sx in [-1.0, 1.0]:
		b.add(box(size, size, 0.05), xf(Vector3(sx * spread, y, z)), P.BLACK, 0.0, 0.0)

static func _feet(b: Builder, col: Color, spread: float, w: float, h: float) -> void:
	for sx in [-1.0, 1.0]:
		b.add(box(w, h, w * 1.2), xf(Vector3(sx * spread, h * 0.5, 0)), col.darkened(0.35))

static func dirt_mound() -> ArrayMesh:
	return _cached("mound", func():
		var b := builder()
		b.add(ball(0.55, 6, 3), xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.2, 0.45, 1.4)), P.DIRT, 0.12, 0.08)
		b.add(ball(0.2, 5, 3), xf(Vector3(0.4, 0.05, -0.4)), P.DIRT_DARK, 0.06)
		return b.commit())

# ---------------------------------------------------------------- misc

static func projectile(kind: String) -> ArrayMesh:
	return _cached("pr_" + kind, func():
		if kind == "orb":
			var m := ball(0.22, 8, 4)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.8, 0.55, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.7, 0.35, 1.0)
			mat.emission_energy_multiplier = 2.5
			var out := ArrayMesh.new()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
			out.surface_set_material(0, mat)
			return out
		var b := builder()
		if kind == "bolt":
			b.add(box(0.07, 0.07, 0.6), xf(Vector3.ZERO), P.WOOD_DARK, 0.0, 0.0)
			b.add(cyl(0.0, 0.07, 0.18, 4), xf(Vector3(0, 0, 0.36), Vector3(PI * 0.5, 0, 0)), P.WHITE, 0.0, 0.0)
		else:
			b.add(ball(0.22, 6, 4), xf(Vector3.ZERO), P.BLACK.lightened(0.15), 0.0, 0.05)
		return b.commit())

static func meteor() -> ArrayMesh:
	return _cached("meteor", func():
		var m := ball(0.7, 7, 4)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.25, 0.15)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.45, 0.1)
		mat.emission_energy_multiplier = 2.0
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
		out.surface_set_material(0, mat)
		return out)

static func barricade() -> ArrayMesh:
	return _cached("barricade", func():
		var b := builder()
		for sx in [-0.6, 0.6]:
			b.add(cyl(0.1, 0.12, 1.2, 6), xf(Vector3(sx, 0.45, 0), Vector3(0, 0, sx * 0.6)), P.WOOD_DARK)
		for k in 3:
			b.add(cyl(0.09, 0.09, 1.9, 6), xf(Vector3(0, 0.3 + 0.32 * k, 0), Vector3(0, 0, PI * 0.5)), P.WOOD.darkened(0.05 * k))
		for k in 4:
			b.add(cyl(0.0, 0.07, 0.5, 4), xf(Vector3(-0.6 + 0.4 * k, 0.75, 0.2), Vector3(-0.9, 0, 0)), P.IRON)
		return b.commit())

## Unit-length glowing beam along +Y (scaled/oriented by the tower each frame).
static func beam_mesh(damage_type: String) -> ArrayMesh:
	return _cached("beam_" + damage_type, func():
		var m := cyl(0.07, 0.07, 1.0, 6)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var c := Color(1.0, 0.55, 0.15) if damage_type == "fire" else Color(1.0, 0.45, 0.95)
		mat.albedo_color = Color(c, 0.85)
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 3.0
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
		out.surface_set_material(0, mat)
		return out)

static func range_disc(tint: Color = Color.WHITE) -> ArrayMesh:
	return _cached("disc_" + tint.to_html(), func():
		var m := cyl(1.0, 1.0, 0.03, 48)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(tint, 0.16)
		mat.no_depth_test = false
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
		out.surface_set_material(0, mat)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.96
		ring.outer_radius = 1.0
		ring.rings = 48
		ring.ring_segments = 4
		var rmat := mat.duplicate()
		rmat.albedo_color = Color(tint, 0.75)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ring.surface_get_arrays(0))
		out.surface_set_material(1, rmat)
		return out)

static func upgrade_marker() -> ArrayMesh:
	return _cached("upg_marker", func():
		var b := builder()
		b.add(cyl(0.0, 0.26, 0.32, 4), xf(Vector3(0, 0.16, 0)), P.GOLD, 0.0, 0.0)
		b.add(cyl(0.12, 0.12, 0.3, 4), xf(Vector3(0, -0.15, 0)), P.GOLD, 0.0, 0.0)
		var out := b.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.emission_enabled = true
		m.emission = Color(1.0, 0.75, 0.2)
		m.emission_energy_multiplier = 0.8
		out.surface_set_material(0, m)
		return out)

static func selection_ring() -> ArrayMesh:
	return _cached("sel_ring", func():
		var t := TorusMesh.new()
		t.inner_radius = 1.05
		t.outer_radius = 1.22
		t.rings = 6
		t.ring_segments = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.8, 0.25)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t.surface_get_arrays(0))
		out.surface_set_material(0, m)
		return out)

static func ghost_material(ok: bool) -> StandardMaterial3D:
	var key := "ghost_ok" if ok else "ghost_bad"
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.4, 1.0, 0.5, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.45)
		_cache[key] = m
	return _cache[key]

## Square outline marking a free build tile (instanced; per-instance color via MultiMesh).
static func tile_frame() -> ArrayMesh:
	return _cached("tile_frame", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var h := LevelMap.TILE * 0.5 - 0.16
		var w := 0.1
		for side in 4:
			var basis := Basis(Vector3.UP, side * PI * 0.5)
			var quad := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h - w, 0, -h + w), Vector3(-h + w, 0, -h + w)]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_color(Color.WHITE)
				st.add_vertex(basis * quad[idx])
		# Faint fill so the whole tile reads as available.
		var f := h - w
		for v in [Vector3(-f, 0, -f), Vector3(f, 0, -f), Vector3(f, 0, f), Vector3(-f, 0, -f), Vector3(f, 0, f), Vector3(-f, 0, f)]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1, 1, 1, 0.22))
			st.add_vertex(v)
		var mesh := st.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mesh.surface_set_material(0, mat)
		return mesh)

## Flat chevron used to draw the enemy route in Labyrinth mode (points along +Z).
static func route_chevron() -> ArrayMesh:
	return _cached("route_chevron", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := [Vector3(-0.35, 0, -0.15), Vector3(0, 0, 0.2), Vector3(0.35, 0, -0.15), Vector3(0.35, 0, 0.05), Vector3(0, 0, 0.4), Vector3(-0.35, 0, 0.05)]
		for idx in [0, 1, 5, 1, 4, 5, 1, 2, 4, 2, 3, 4]:
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[idx])
		var mesh := st.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.0, 0.92, 0.7, 0.75)
		mesh.surface_set_material(0, mat)
		return mesh)

static func tile_highlight() -> ArrayMesh:
	return _cached("tile_hl", func():
		var m := box(LevelMap.TILE - 0.1, 0.04, LevelMap.TILE - 0.1)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, 0.25)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
		out.surface_set_material(0, mat)
		return out)
