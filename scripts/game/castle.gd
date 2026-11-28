extends Node3D
## The castle at the end of the road: shows the player's lives as a health bar floating above it,
## and shakes / flashes red when an enemy gets through.

const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Effects = preload("res://scripts/game/effects.gd")

const BAR_HEIGHT := 5.0

static var _hit_overlay: StandardMaterial3D

var _body := MeshInstance3D.new()
var _bar := MeshInstance3D.new()
var _label := Label3D.new()
var _shake: Tween

func _ready() -> void:
	_body.mesh = MeshFactory.castle()
	add_child(_body)
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, 0.3)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/health_bar.gdshader")
	quad.material = mat
	_bar.mesh = quad
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position = Vector3(0, BAR_HEIGHT, 0)
	add_child(_bar)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 64
	_label.pixel_size = 0.0075
	_label.outline_size = 16
	_label.outline_modulate = Color(0.05, 0.05, 0.1, 0.9)
	_label.position = Vector3(0, BAR_HEIGHT + 0.55, 0)
	add_child(_label)
	set_health(1, 1)

func show_bar(on: bool) -> void:
	_bar.visible = on
	_label.visible = on

## Lives as the castle's health.
func set_health(current: int, maximum: int) -> void:
	var f := clampf(float(current) / float(maxi(maximum, 1)), 0.0, 1.0)
	_bar.set_instance_shader_parameter("fill", f)
	_label.text = "♥ %d / %d" % [current, maximum]
	_label.modulate = Color(1.0, 0.45, 0.4) if f <= 0.25 else Color(1, 1, 1)

## Shake + red flash + debris when an enemy breaks through.
func hit(parent: Node3D) -> void:
	if _hit_overlay == null:
		_hit_overlay = StandardMaterial3D.new()
		_hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hit_overlay.albedo_color = Color(1.0, 0.15, 0.1, 0.55)
	_body.material_overlay = _hit_overlay
	if _shake and _shake.is_valid():
		_shake.kill()
	_shake = create_tween()
	for i in 6:
		var off := Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)) * (1.0 - i / 6.0)
		_shake.tween_property(_body, "position", off, 0.04)
	_shake.tween_property(_body, "position", Vector3.ZERO, 0.05)
	_shake.tween_callback(func(): _body.material_overlay = null)
	Effects.burst(parent, global_position + Vector3(0, 1.6, 0), Color(0.75, 0.78, 0.82), 10, 4.0, 0.18, 0.6)

static func clear_cache() -> void:
	_hit_overlay = null
