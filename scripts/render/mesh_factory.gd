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

static func terrain(map: LevelMap) -> ArrayMesh:
	var b := builder()
	var ext := map.half_extents()
	var t := LevelMap.TILE
	# Island body: dirt slab with a rocky underside.
	b.add(box(ext.x * 2.0 + 0.6, 1.6, ext.y * 2.0 + 0.6), xf(Vector3(0, -1.1, 0)), P.DIRT, 0.0, 0.06)
	b.add(box(ext.x * 2.0 - 1.0, 1.4, ext.y * 2.0 - 1.0), xf(Vector3(0, -2.4, 0)), P.DIRT_DARK, 0.5, 0.08)
	b.add(box(ext.x * 2.0 + 0.6, 0.3, ext.y * 2.0 + 0.6), xf(Vector3(0, -0.4, 0)), P.GRASS_DARK, 0.0, 0.0)
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var p := map.cell_to_world(c)
			var ch := map.char_at(c)
			var checker := (x + y) % 2 == 0
			match ch:
				"P", "S", "E":
					b.add(box(t, 0.3, t), xf(p + Vector3(0, -0.23, 0)), P.PATH, 0.0, 0.04)
				"W":
					b.add(box(t, 0.2, t), xf(p + Vector3(0, -0.42, 0)), P.WATER, 0.0, 0.03)
				"H":
					b.add(box(t - 0.08, 1.0, t - 0.08), xf(p + Vector3(0, 0.0, 0)), P.HIGH_TOP, 0.0, 0.05)
					b.add(box(t - 0.02, 0.6, t - 0.02), xf(p + Vector3(0, -0.4, 0)), P.DIRT, 0.0, 0.05)
				_:
					var col := P.GRASS_A if checker else P.GRASS_B
					b.add(box(t - 0.08, 0.4, t - 0.08), xf(p + Vector3(0, -0.2, 0)), col, 0.0, 0.04)
			if ch == "T":
				_add_trees(b, p, x * 31 + y * 17)
			elif ch == "R":
				_add_rock(b, p, x * 13 + y * 7)
	return b.commit()

static func _add_trees(b: Builder, p: Vector3, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := rng.randi_range(1, 2)
	for i in n:
		var off := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var s := rng.randf_range(0.8, 1.25)
		var base := p + off
		b.add(cyl(0.12 * s, 0.18 * s, 0.7 * s), xf(base + Vector3(0, 0.35 * s, 0)), P.TRUNK)
		var leaf: Color = [P.LEAF_A, P.LEAF_B, P.LEAF_C][rng.randi_range(0, 2)]
		b.add(cyl(0.0, 0.75 * s, 1.0 * s, 7), xf(base + Vector3(0, 1.1 * s, 0), Vector3(0, rng.randf() * PI, 0)), leaf, 0.08)
		b.add(cyl(0.0, 0.58 * s, 0.85 * s, 7), xf(base + Vector3(0, 1.6 * s, 0), Vector3(0, rng.randf() * PI, 0)), leaf.lightened(0.08), 0.06)
		b.add(cyl(0.0, 0.38 * s, 0.6 * s, 6), xf(base + Vector3(0, 2.05 * s, 0)), leaf.lightened(0.15), 0.04)

static func _add_rock(b: Builder, p: Vector3, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	b.add(ball(0.6, 6, 3), xf(p + Vector3(0, 0.25, 0), Vector3(0, rng.randf() * TAU, 0), Vector3(1.2, 0.8, 1.0)), P.ROCK, 0.25, 0.08)
	b.add(ball(0.35, 5, 3), xf(p + Vector3(0.55, 0.12, 0.3), Vector3(0, rng.randf() * TAU, 0)), P.ROCK_DARK, 0.15, 0.08)

static func ocean() -> ArrayMesh:
	var b := builder()
	b.add(box(400, 0.2, 400), xf(Vector3(0, -2.2, 0)), P.OCEAN, 0.0, 0.0)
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

static func tower_head_y(type_id: String, tier: int) -> float:
	if type_id == "cannon":
		return 0.4 + 0.7 + 0.25 * tier + 0.15
	return 0.35 + 1.2 + 0.35 * tier + 0.18

static func tower_base(type_id: String, tier: int) -> ArrayMesh:
	return _cached("tb_%s_%d" % [type_id, tier], func():
		var b := builder()
		if type_id == "cannon":
			var h := 0.7 + 0.25 * tier
			b.add(cyl(1.0, 1.1, 0.4, 6), xf(Vector3(0, 0.2, 0)), P.STONE_DARK)
			b.add(cyl(0.78, 0.88, h, 6), xf(Vector3(0, 0.4 + h * 0.5, 0)), P.STONE)
			var top := 0.4 + h
			for i in 6:
				var a := TAU * i / 6.0
				b.add(box(0.3, 0.3, 0.3), xf(Vector3(cos(a) * 0.78, top + 0.12, sin(a) * 0.78), Vector3(0, -a, 0)), P.STONE_DARK)
			if tier >= 1:
				b.add(cyl(0.9, 0.9, 0.12, 6), xf(Vector3(0, 0.4 + h * 0.4, 0)), P.IRON if tier == 1 else P.GOLD)
		else:
			var h := 1.2 + 0.35 * tier
			b.add(cyl(0.85, 0.95, 0.35, 6), xf(Vector3(0, 0.175, 0)), P.STONE_DARK)
			b.add(cyl(0.48, 0.62, h, 6), xf(Vector3(0, 0.35 + h * 0.5, 0)), P.WOOD)
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				b.add(box(0.12, h, 0.12), xf(Vector3(cos(a) * 0.55, 0.35 + h * 0.5, sin(a) * 0.55), Vector3(0, 0, 0.08)), P.WOOD_DARK)
			b.add(cyl(0.74, 0.6, 0.18, 6), xf(Vector3(0, 0.35 + h + 0.09, 0)), P.WOOD_DARK)
			if tier >= 1:
				b.add(cyl(0.66, 0.66, 0.14, 6), xf(Vector3(0, 0.35 + h * 0.45, 0)), P.STONE)
			if tier >= 2:
				for i in 6:
					var a := TAU * i / 6.0
					b.add(box(0.18, 0.28, 0.18), xf(Vector3(cos(a) * 0.68, 0.35 + h + 0.3, sin(a) * 0.68)), P.GOLD)
		return b.commit())

static func tower_head(type_id: String, tier: int) -> ArrayMesh:
	return _cached("th_%s_%d" % [type_id, tier], func():
		var b := builder()
		if type_id == "cannon":
			var s := 1.0 + 0.12 * tier
			b.add(box(0.75 * s, 0.35, 0.7 * s), xf(Vector3(0, 0.15, -0.1)), P.WOOD_DARK)
			b.add(cyl(0.2 * s, 0.27 * s, 1.15 * s, 8), xf(Vector3(0, 0.5, 0.3), Vector3(PI * 0.5 - 0.25, 0, 0)), P.IRON)
			b.add(cyl(0.27 * s, 0.27 * s, 0.12, 8), xf(Vector3(0, 0.62, 0.82 * s), Vector3(PI * 0.5 - 0.25, 0, 0)), P.GOLD if tier >= 2 else P.IRON.darkened(0.2))
		else:
			var s := 1.0 + 0.1 * tier
			b.add(box(0.18, 0.18, 0.95 * s), xf(Vector3(0, 0.2, 0.05)), P.WOOD_DARK)
			b.add(box(1.15 * s, 0.08, 0.1), xf(Vector3(0, 0.22, 0.38), Vector3(0, 0, 0)), P.IRON if tier < 2 else P.GOLD)
			b.add(box(0.06, 0.06, 0.75 * s), xf(Vector3(0, 0.32, 0.25)), P.WHITE)
			if tier >= 1:
				b.add(cyl(0.0, 0.14, 0.3, 4), xf(Vector3(0, 0.55, -0.3)), P.CRYSTAL)
		return b.commit())

# ---------------------------------------------------------------- enemies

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
				b.add(box(0.07, 0.07, 0.05), xf(Vector3(0.1, 0.8, 0.5)), P.BLACK, 0.0, 0.0)
				b.add(box(0.07, 0.07, 0.05), xf(Vector3(-0.1, 0.8, 0.5)), P.BLACK, 0.0, 0.0)
				b.add(box(0.1, 0.35, 0.12), xf(Vector3(0.14, 0.18, 0)), col.darkened(0.35))
				b.add(box(0.1, 0.35, 0.12), xf(Vector3(-0.14, 0.18, 0)), col.darkened(0.35))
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
				b.add(box(0.3, 0.4, 0.35), xf(Vector3(0.3, 0.2, 0)), col.darkened(0.35))
				b.add(box(0.3, 0.4, 0.35), xf(Vector3(-0.3, 0.2, 0)), col.darkened(0.35))
			_:
				b.add(ball(0.42, 6, 4), xf(Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1.0, 1.05, 0.95)), col, 0.04)
				b.add(ball(0.28, 6, 3), xf(Vector3(0, 1.08, 0.08)), col.lightened(0.12), 0.02)
				b.add(cyl(0.0, 0.08, 0.3, 4), xf(Vector3(0.2, 1.33, 0.02), Vector3(0, 0, -0.5)), P.WHITE)
				b.add(cyl(0.0, 0.08, 0.3, 4), xf(Vector3(-0.2, 1.33, 0.02), Vector3(0, 0, 0.5)), P.WHITE)
				b.add(box(0.09, 0.09, 0.05), xf(Vector3(0.1, 1.12, 0.33)), P.BLACK, 0.0, 0.0)
				b.add(box(0.09, 0.09, 0.05), xf(Vector3(-0.1, 1.12, 0.33)), P.BLACK, 0.0, 0.0)
				b.add(box(0.18, 0.25, 0.22), xf(Vector3(0.18, 0.12, 0)), col.darkened(0.35))
				b.add(box(0.18, 0.25, 0.22), xf(Vector3(-0.18, 0.12, 0)), col.darkened(0.35))
		return b.commit())

# ---------------------------------------------------------------- misc

static func projectile(kind: String) -> ArrayMesh:
	return _cached("pr_" + kind, func():
		var b := builder()
		if kind == "bolt":
			b.add(box(0.07, 0.07, 0.6), xf(Vector3.ZERO), P.WOOD_DARK, 0.0, 0.0)
			b.add(cyl(0.0, 0.07, 0.18, 4), xf(Vector3(0, 0, 0.36), Vector3(PI * 0.5, 0, 0)), P.WHITE, 0.0, 0.0)
		else:
			b.add(ball(0.22, 6, 4), xf(Vector3.ZERO), P.BLACK.lightened(0.15), 0.0, 0.05)
		return b.commit())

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
