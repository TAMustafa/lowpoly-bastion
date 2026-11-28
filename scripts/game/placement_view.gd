extends Node3D
## World-space cursor visuals: build ghost, range ring, hovered-tile highlight,
## selection ring and the gold next-tier range preview. Purely visual; main decides what to show.

const MeshFactory = preload("res://scripts/render/mesh_factory.gd")

var _ghost := Node3D.new()
var _ghost_base := MeshInstance3D.new()
var _ghost_head := MeshInstance3D.new()
var _range := MeshInstance3D.new()
var _tile := MeshInstance3D.new()
var _sel_ring := MeshInstance3D.new()
var _preview := MeshInstance3D.new()
var _aim := MeshInstance3D.new()
var _aim_bad := MeshInstance3D.new()
var _grid := MultiMeshInstance3D.new()
var _route := MultiMeshInstance3D.new()
var _route_t := 0.0

func _ready() -> void:
	_ghost.add_child(_ghost_base)
	_ghost.add_child(_ghost_head)
	add_child(_ghost)
	_range.mesh = MeshFactory.range_disc()
	_tile.mesh = MeshFactory.tile_highlight()
	_sel_ring.mesh = MeshFactory.selection_ring()
	_preview.mesh = MeshFactory.range_disc(Color(1.0, 0.8, 0.25))
	_aim.mesh = MeshFactory.range_disc(Color(1.0, 0.45, 0.2))
	_aim_bad.mesh = MeshFactory.range_disc(Color(1.0, 0.2, 0.2))
	for mi in [_ghost_base, _ghost_head, _range, _tile, _sel_ring, _preview, _aim, _aim_bad]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n in [_range, _tile, _sel_ring, _preview, _aim, _aim_bad]:
		add_child(n)
	for mm in [_grid, _route]:
		mm.multimesh = MultiMesh.new()
		mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm)
	_grid.multimesh.use_colors = true
	_grid.multimesh.mesh = MeshFactory.tile_frame()
	_route.multimesh.mesh = MeshFactory.route_chevron()
	hide_all()

func hide_all() -> void:
	for n in [_ghost, _range, _tile, _sel_ring, _preview, _aim, _aim_bad, _grid]:
		n.visible = false

## Outlines every free build tile while placing a tower. tiles: Array of [world_pos, is_high].
func show_build_grid(tiles: Array) -> void:
	var mm := _grid.multimesh
	mm.instance_count = tiles.size()
	for i in tiles.size():
		mm.set_instance_transform(i, Transform3D(Basis(), tiles[i][0] + Vector3(0, 0.05, 0)))
		mm.set_instance_color(i, Color(1.0, 0.7, 0.1, 0.95) if tiles[i][1] else Color(0.15, 0.8, 0.35, 0.85))
	_grid.visible = true

func hide_build_grid() -> void:
	_grid.visible = false

## Draws the current enemy route (Labyrinth mode) as chevrons along the given world points.
func show_route(points: Array) -> void:
	var xforms := []
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var seg := b - a
		var n := maxi(1, int(seg.length() / 1.0))
		var basis := Basis(Vector3.UP, atan2(seg.x, seg.z))
		for k in n:
			xforms.append(Transform3D(basis, a.lerp(b, (k + 0.5) / n) + Vector3(0, 0.07, 0)))
	_route.multimesh.instance_count = xforms.size()
	for i in xforms.size():
		_route.multimesh.set_instance_transform(i, xforms[i])
	_route.visible = not xforms.is_empty()

func hide_route() -> void:
	_route.visible = false

func set_ghost_type(type_id: String) -> void:
	_ghost_base.mesh = MeshFactory.tower_base(type_id, 0)
	_ghost_head.mesh = MeshFactory.tower_head(type_id, 0)
	_ghost_head.position.y = MeshFactory.tower_head_y(type_id, 0)

func show_ghost(pos: Vector3, valid: bool, range_radius: float) -> void:
	_ghost.visible = true
	_ghost.position = pos
	var mat := MeshFactory.ghost_material(valid)
	_ghost_base.material_override = mat
	_ghost_head.material_override = mat
	show_range(pos, range_radius)

func hide_ghost() -> void:
	_ghost.visible = false

func show_range(pos: Vector3, r: float) -> void:
	_place_disc(_range, pos + Vector3(0, 0.06, 0), r)

func hide_range() -> void:
	_range.visible = false

func show_tile(pos: Vector3) -> void:
	_tile.visible = true
	_tile.position = pos + Vector3(0, 0.03, 0)

func hide_tile() -> void:
	_tile.visible = false

func show_selection(pos: Vector3) -> void:
	_sel_ring.visible = true
	_sel_ring.position = pos + Vector3(0, 0.08, 0)

func hide_selection() -> void:
	_sel_ring.visible = false

## Ability targeting ring (orange when the spot is valid, red otherwise).
func show_aim(pos: Vector3, r: float, valid: bool) -> void:
	_place_disc(_aim if valid else _aim_bad, pos + Vector3(0, 0.1, 0), r)
	(_aim_bad if valid else _aim).visible = false

func hide_aim() -> void:
	_aim.visible = false
	_aim_bad.visible = false

func show_upgrade_preview(pos: Vector3, r: float) -> void:
	_place_disc(_preview, pos + Vector3(0, 0.09, 0), r)

func hide_upgrade_preview() -> void:
	_preview.visible = false

func _place_disc(mi: MeshInstance3D, pos: Vector3, r: float) -> void:
	mi.visible = true
	mi.position = pos
	mi.scale = Vector3(r, 1.0, r)

func _process(delta: float) -> void:
	if _route.visible:
		_route_t += delta
		var m := _route.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		m.albedo_color.a = 0.5 + 0.25 * sin(_route_t * 3.0)
	if _sel_ring.visible:
		_sel_ring.rotation.y += delta * 0.8
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.04
		_sel_ring.scale = Vector3(pulse, 1.0, pulse)
