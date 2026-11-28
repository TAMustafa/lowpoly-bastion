extends Node
## Renders small portraits of every tower and enemy once at startup (off-screen SubViewport),
## for the build bar, wave preview, inspector, alerts and end screen. Emits `rendered` when done.
## In headless runs nothing is rendered and lookups return null (UI falls back to text only).

const Defs = preload("res://scripts/data/defs.gd")
const MeshFactory = preload("res://scripts/render/mesh_factory.gd")

signal rendered

const SIZE := 128

var towers := {}    ## type_id -> Texture2D
var enemies := {}   ## type_id -> Texture2D
var done := false

func tower(id: String) -> Texture2D:
	return towers.get(id)

func enemy(id: String) -> Texture2D:
	return enemies.get(id)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		done = true
		return
	_render_all.call_deferred()

func _render_all() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-35), 0)
	sun.light_energy = 1.7
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var holder := Node3D.new()
	vp.add_child(holder)
	for id in Defs.TOWER_ORDER:
		var head := MeshInstance3D.new()
		head.mesh = MeshFactory.tower_head(id, 1)
		head.position.y = MeshFactory.tower_head_y(id, 1)
		head.rotation.y = 0.6
		towers[id] = await _shoot(vp, cam, holder, [_mi(MeshFactory.tower_base(id, 1)), head])
	for id in Defs.ENEMIES:
		var body := _mi(MeshFactory.enemy(id))
		body.rotation.y = 0.5
		enemies[id] = await _shoot(vp, cam, holder, [body])
	vp.queue_free()
	done = true
	rendered.emit()

func _mi(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

## Frames the given parts, waits for a rendered frame and copies it into a texture.
func _shoot(vp: SubViewport, cam: Camera3D, holder: Node3D, parts: Array) -> Texture2D:
	for c in holder.get_children():
		c.free()
	var box := AABB()
	var first := true
	for p in parts:
		holder.add_child(p)
		var b: AABB = p.transform * p.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * 1.02
	cam.look_at_from_position(center + Vector3(0.55, 0.45, 1.0).normalized() * dist, center)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return ImageTexture.create_from_image(vp.get_texture().get_image())
