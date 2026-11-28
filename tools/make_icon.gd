extends SceneTree
## Renders the app icon (res://icon.png, 1024×1024): the castle and a Bolt Tower on a grass tile,
## over a rounded sky-blue tile in the macOS icon grid (824 px body, transparent margin).
## Needs a GPU, so run with a window: godot --path . -s res://tools/make_icon.gd

const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Palette = preload("res://scripts/core/palette.gd")

const SIZE := 1024
const BODY := 824
const RADIUS := 185.0
const OUT := "res://icon.png"

func _init() -> void:
	_render.call_deferred()

func _render() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(BODY, BODY)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 0.95)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-30), 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	vp.add_child(sun)
	# Diorama: a raised grass tile, a strip of road, the castle and a Bolt Tower.
	var b := MeshFactory.builder()
	var grass: Color = Palette.GRASS_A
	b.add(MeshFactory.box(4.4, 0.5, 4.4), MeshFactory.xf(Vector3(0, -0.25, 0)), grass, 0.0, 0.03)
	b.add(MeshFactory.box(4.4, 0.9, 4.4), MeshFactory.xf(Vector3(0, -0.95, 0)), Palette.DIRT, 0.0, 0.05)
	b.add(MeshFactory.box(1.4, 0.06, 4.4), MeshFactory.xf(Vector3(0.6, 0.0, 0)), Palette.PATH, 0.0, 0.04)
	_add(vp, b.commit(), Vector3.ZERO)
	_add(vp, MeshFactory.castle(), Vector3(0.7, 0.0, -0.9), -0.4)
	var tower := Node3D.new()
	tower.position = Vector3(-1.15, 0.0, 1.05)
	tower.scale = Vector3.ONE * 0.85
	vp.add_child(tower)
	_add(tower, MeshFactory.tower_base("bolt", 2), Vector3.ZERO)
	_add(tower, MeshFactory.tower_head("bolt", 2), Vector3(0, MeshFactory.tower_head_y("bolt", 2), 0), 0.9)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(8.6, 7.6, 11.0), Vector3(0.0, 0.7, 0.0))
	for i in 4:
		await RenderingServer.frame_post_draw
	var scene := vp.get_texture().get_image()
	scene.convert(Image.FORMAT_RGBA8)

	# Background tile: vertical sky gradient inside a rounded square, then the render on top.
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var top := Color(0.42, 0.72, 0.98)
	var bottom := Color(0.13, 0.36, 0.7)
	var off := (SIZE - BODY) / 2
	for y in BODY:
		var row := top.lerp(bottom, float(y) / BODY)
		for x in BODY:
			var a := _corner_alpha(x, y)
			if a <= 0.0:
				continue
			var px := scene.get_pixel(x, y)
			var c := row.lerp(Color(px.r, px.g, px.b), px.a)
			img.set_pixel(off + x, off + y, Color(c, a))
	img.save_png(ProjectSettings.globalize_path(OUT))
	print("ICON saved ", ProjectSettings.globalize_path(OUT))
	quit()

func _add(parent: Node, mesh: Mesh, pos: Vector3, rot_y: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)

## Anti-aliased rounded-square mask (1 inside, 0 outside).
func _corner_alpha(x: int, y: int) -> float:
	var cx := clampf(x + 0.5, RADIUS, BODY - RADIUS)
	var cy := clampf(y + 0.5, RADIUS, BODY - RADIUS)
	var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
	return clampf(RADIUS - d + 0.5, 0.0, 1.0)
