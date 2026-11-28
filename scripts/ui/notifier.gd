extends Control
## On-screen messages: a big animated banner (wave start / cleared / victory) and a stack of
## small toasts (alerts, bonuses, errors) that queue instead of overwriting each other.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

const MAX_TOASTS := 4
const TOAST_TIME := 2.6

var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_tween: Tween
var _stack: VBoxContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 150
	_banner.offset_left = -600
	_banner.offset_right = 600
	_banner_title = _outlined(64, 14)
	_banner_title.add_theme_font_override("font", UiStyle.bold())
	_banner_sub = _outlined(26, 8)
	_banner.add_child(_banner_title)
	_banner.add_child(_banner_sub)
	_banner.modulate.a = 0.0
	_stack = VBoxContainer.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", 6)
	add_child(_stack)
	_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_stack.offset_top = 104
	_stack.offset_left = -520
	_stack.offset_right = 520

## Big centered message that scales in, holds, then fades.
func banner(title: String, subtitle: String = "", color: Color = UiStyle.ACCENT) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_sub.text = subtitle
	_banner_sub.visible = subtitle != ""
	_banner.pivot_offset = Vector2(_banner.size.x * 0.5, 40)
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.6, 0.6)
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(1.4)
	_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.5)

## Small message; optional portrait icon on the left. Oldest messages drop off past MAX_TOASTS.
func toast(text: String, color: Color = Color.WHITE, icon: Texture2D = null) -> void:
	while _stack.get_child_count() >= MAX_TOASTS:
		var old := _stack.get_child(0)
		_stack.remove_child(old)
		old.queue_free()
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.panel(false, 8)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.shadow_size = 8
	row.add_theme_stylebox_override("panel", sb)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	_stack.add_child(row)
	row.modulate.a = 0.0
	var tw := row.create_tween()
	tw.tween_property(row, "modulate:a", 1.0, 0.15)
	tw.tween_interval(TOAST_TIME)
	tw.tween_property(row, "modulate:a", 0.0, 0.4)
	tw.tween_callback(row.queue_free)

func clear() -> void:
	for c in _stack.get_children():
		c.queue_free()
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0

func _outlined(size: int, outline: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
	return l
