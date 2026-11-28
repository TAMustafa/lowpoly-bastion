extends Node3D
## Barricade ability: a wooden blockade on the road. Ground enemies that reach it stop and
## batter it; it breaks when its HP runs out or its time is up.

const MeshFactory = preload("res://scripts/render/mesh_factory.gd")
const Effects = preload("res://scripts/game/effects.gd")

signal finished(barricade: Node3D)

const BLOCK_RADIUS := 1.0

var hp := 900.0
var max_hp := 900.0
var life := 10.0

var _bar := MeshInstance3D.new()
var _done := false

func setup(p_hp: float, p_life: float) -> void:
	hp = p_hp
	max_hp = p_hp
	life = p_life

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshFactory.barricade()
	add_child(mi)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 0.16)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/health_bar.gdshader")
	quad.material = mat
	_bar.mesh = quad
	_bar.position = Vector3(0, 1.8, 0)
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	Effects.pop_in(self)

func blocks(pos: Vector3) -> bool:
	return not _done and Vector2(pos.x - global_position.x, pos.z - global_position.z).length() <= BLOCK_RADIUS

func batter(amount: float) -> void:
	if _done:
		return
	hp -= amount
	_bar.set_instance_shader_parameter("fill", clampf(hp / max_hp, 0.0, 1.0))
	if hp <= 0.0:
		_break()

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_break()

func _break() -> void:
	if _done:
		return
	_done = true
	Effects.burst(get_parent(), global_position + Vector3(0, 0.6, 0), Color(0.55, 0.4, 0.28), 16, 4.0, 0.2, 0.6)
	finished.emit(self)
	queue_free()
