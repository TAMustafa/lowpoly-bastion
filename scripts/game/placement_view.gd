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
	hide_all()

func hide_all() -> void:
	for n in [_ghost, _range, _tile, _sel_ring, _preview, _aim, _aim_bad]:
		n.visible = false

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
	if _sel_ring.visible:
		_sel_ring.rotation.y += delta * 0.8
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.04
		_sel_ring.scale = Vector3(pulse, 1.0, pulse)
