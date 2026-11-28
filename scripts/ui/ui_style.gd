extends RefCounted
## Shared UI look: colors, style boxes, buttons (with click sound) and the global theme.

const PANEL := Color(0.07, 0.09, 0.13, 0.84)
const BTN := Color(0.19, 0.26, 0.35, 0.96)
const ACCENT := Color(0.98, 0.76, 0.2)
const GOOD := Color(0.4, 0.82, 0.45)
const BAD := Color(1.0, 0.5, 0.45)
const MUTED := Color(0.65, 0.7, 0.78)

static func button(text: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Audio.play("click"))
	return b

static func sb(color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["SF Pro Rounded", "SF Pro Display", "Helvetica Neue", "Arial"])
	f.font_weight = 600
	t.default_font = f
	t.default_font_size = 20
	t.set_stylebox("panel", "PanelContainer", sb(PANEL, 14))
	t.set_stylebox("normal", "Button", sb(BTN, 10))
	t.set_stylebox("hover", "Button", sb(BTN.lightened(0.15), 10))
	t.set_stylebox("pressed", "Button", sb(Color(0.85, 0.62, 0.15), 10))
	t.set_stylebox("hover_pressed", "Button", sb(Color(0.92, 0.7, 0.22), 10))
	t.set_stylebox("disabled", "Button", sb(Color(0.16, 0.18, 0.22, 0.85), 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.95, 0.96, 0.98))
	t.set_color("font_pressed_color", "Button", Color(0.1, 0.08, 0.05))
	t.set_color("font_hover_pressed_color", "Button", Color(0.1, 0.08, 0.05))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.56))
	t.set_color("font_color", "Label", Color(0.95, 0.96, 0.98))
	var tip := sb(Color(0.05, 0.06, 0.09, 0.96), 8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_font_size("font_size", "TooltipLabel", 17)
	return t
