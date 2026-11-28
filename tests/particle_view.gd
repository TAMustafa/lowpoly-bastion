extends SceneTree
## Visual particle check (windowed): a red marker at the impact point, an explosion burst on it,
## screenshot after a few frames. godot --path . -s res://tests/particle_view.gd -- --out=<png> --frame=<n>

const Effects = preload("res://scripts/game/effects.gd")

var _frames := 0
var _out := "user://particle_view.png"
var _shot_frame := 8
var _target := Vector3(3.0, 0.0, -2.0)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--frame="):
			_shot_frame = int(arg.trim_prefix("--frame="))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		var world := Node3D.new()
		root.add_child(world)
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.look_at_from_position(_target + Vector3(0, 9, 7), _target)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-1.0, 0.4, 0)
		world.add_child(sun)
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(30, 30)
		ground.mesh = pm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.5, 0.75, 0.3)
		ground.material_override = gm
		world.add_child(ground)
		var marker := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.1
		cyl.bottom_radius = 0.1
		cyl.height = 3.0
		marker.mesh = cyl
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(1, 0, 0)
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		marker.material_override = mm
		world.add_child(marker)
		marker.global_position = _target + Vector3(0, 1.5, 0)
		Effects.explosion(world, _target, 2.0)
	if _frames == _shot_frame:
		root.get_texture().get_image().save_png(_out)
		print("saved ", _out)
		quit()
	return false
