extends Node3D
## Orbit / pan / zoom camera. Mouse: right-drag orbit, middle-drag pan, wheel zoom.
## Trackpad: pinch zoom, two-finger scroll zoom. Keys: WASD/arrows pan, Q/E rotate.

var cam := Camera3D.new()
var focus := Vector3.ZERO
var yaw := deg_to_rad(-12.0)
var pitch := deg_to_rad(-55.0)
var distance := 40.0
var target_distance := 40.0
var bounds := Vector2(20, 14)
var min_distance := 12.0
var max_distance := 62.0
var pan_speed := 22.0
var shake := 0.0
## Slow automatic orbit (behind the main menu).
var auto_orbit := false

const HOME_YAW := -12.0
const HOME_PITCH := -55.0
const HOME_DISTANCE := 40.0
var _glide_goal: Variant = null

var _rotating := false
var _panning := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam.fov = 40.0
	cam.far = 500.0
	add_child(cam)
	cam.make_current()
	distance = home_distance()
	target_distance = distance
	_apply(Vector3.ZERO)

## Smoothly recenters on the default view.
func reset_view() -> void:
	_glide_goal = Vector3.ZERO
	yaw = deg_to_rad(HOME_YAW)
	pitch = deg_to_rad(HOME_PITCH)
	target_distance = home_distance()

## Default zoom, pulled back on windows narrower than 16:9 so the whole island stays in view.
func home_distance() -> float:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	return clampf(HOME_DISTANCE * maxf(1.0, (16.0 / 9.0) / aspect), min_distance, max_distance)

## Smoothly moves the focus to a world point (cancelled by manual panning).
func glide_to(point: Vector3) -> void:
	_glide_goal = Vector3(point.x, 0, point.z)

func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))

func _zoom(factor: float) -> void:
	target_distance = clampf(target_distance * factor, min_distance, max_distance)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_zoom(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_zoom(1.1)
			MOUSE_BUTTON_RIGHT:
				_rotating = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _rotating:
			yaw -= mm.relative.x * 0.006
			pitch = clampf(pitch - mm.relative.y * 0.004, deg_to_rad(-82.0), deg_to_rad(-28.0))
		elif _panning:
			_glide_goal = null
			var k := distance * 0.0016
			focus -= right() * mm.relative.x * k
			focus += forward() * mm.relative.y * k
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / (event as InputEventMagnifyGesture).factor)
	elif event is InputEventPanGesture:
		_zoom(1.0 + (event as InputEventPanGesture).delta.y * 0.04)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move += forward()
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move -= forward()
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move += right()
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move -= right()
	if Input.is_key_pressed(KEY_Q):
		yaw += 1.8 * real
	if Input.is_key_pressed(KEY_E):
		yaw -= 1.8 * real
	if move != Vector3.ZERO:
		_glide_goal = null
		focus += move.normalized() * pan_speed * real * (distance / 40.0)
	if _glide_goal != null:
		focus = focus.lerp(_glide_goal, minf(1.0, 6.0 * real))
		if focus.distance_to(_glide_goal) < 0.05:
			_glide_goal = null
	if auto_orbit:
		yaw += 0.06 * real
	focus.x = clampf(focus.x, -bounds.x, bounds.x)
	focus.z = clampf(focus.z, -bounds.y, bounds.y)
	distance = lerpf(distance, target_distance, minf(1.0, 10.0 * real))
	shake = maxf(0.0, shake - real * 1.8)
	var offset := Vector3.ZERO
	if shake > 0.0:
		offset = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.6
	_apply(offset)

func _apply(offset: Vector3) -> void:
	position = focus
	rotation = Vector3(pitch, yaw, 0)
	cam.position = Vector3(0, 0, distance) + offset

## Ray from the mouse to the horizontal plane at height y.
func mouse_to_ground(mouse: Vector2, y: float = 0.0) -> Variant:
	var origin := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	return Plane(Vector3.UP, y).intersects_ray(origin, dir)
