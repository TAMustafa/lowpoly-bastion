extends RefCounted
## Shared UI look: palette, panels, buttons (with click sound), labels and the global theme.
## Style: dark translucent "glass" panels with a hairline border, generous rounding and soft shadows;
## gold as the single accent; small uppercase section captions.

const PANEL := Color(0.055, 0.07, 0.1, 0.80)
const PANEL_SOLID := Color(0.06, 0.075, 0.105, 0.96)
const BORDER := Color(1, 1, 1, 0.08)
const BTN := Color(0.16, 0.2, 0.27, 0.92)
const ACCENT := Color(0.98, 0.76, 0.2)
const ACCENT_DARK := Color(0.12, 0.08, 0.02)
const GOOD := Color(0.42, 0.85, 0.5)
const BAD := Color(1.0, 0.5, 0.45)
const DANGER := Color(0.62, 0.2, 0.18)
const MUTED := Color(0.62, 0.67, 0.75)
const TEXT := Color(0.95, 0.96, 0.98)
const RADIUS := 16
const PAD := 16

const DAMAGE_COLORS := {
	"physical": Color(0.72, 0.78, 0.86), "explosive": Color(1.0, 0.58, 0.25), "ice": Color(0.45, 0.85, 1.0),
	"magic": Color(0.72, 0.5, 1.0), "fire": Color(1.0, 0.38, 0.25), "": Color(0.98, 0.76, 0.2),
}

static var _bold: SystemFont

## Signature color of a damage type (support towers use the gold accent).
static func damage_color(damage_type: String) -> Color:
	return DAMAGE_COLORS.get(damage_type, ACCENT)

# ---------------------------------------------------------------- style boxes

static func sb(color: Color, radius: int = 12, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

## Glass panel: translucent, hairline border, soft drop shadow.
static func panel(solid: bool = false, pad: int = PAD) -> StyleBoxFlat:
	var s := sb(PANEL_SOLID if solid else PANEL, RADIUS, pad)
	s.border_color = BORDER
	s.set_border_width_all(1)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	return s

## Panel with a colored accent strip along the top edge (cards, inspector).
static func accent_panel(accent: Color, pad: int = PAD) -> StyleBoxFlat:
	var s := panel(true, pad)
	s.border_color = Color(accent, 0.9)
	s.border_width_top = 3
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	return s

## Rounded pill behind small stats/chips.
static func pill(color: Color = Color(1, 1, 1, 0.06)) -> StyleBoxFlat:
	var s := sb(color, 999, 6)
	s.content_margin_left = 10
	s.content_margin_right = 12
	return s

static func apply(c: Control, style: StyleBox) -> void:
	c.add_theme_stylebox_override("panel", style)

## Card face for big clickable tiles (build cards, map and difficulty cards). Border width
## defaults to 2 for a strong (opaque-ish) border, 1 for a hairline.
static func card_box(bg: Color, border: Color, width: int = -1) -> StyleBoxFlat:
	var s := sb(bg, 14, 0)
	s.border_color = border
	s.set_border_width_all(width if width >= 0 else (2 if border.a > 0.5 else 1))
	return s

## Layout-only control that never swallows clicks (lets them reach the button or 3D world).
static func passive(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## "★★☆" for 0–3 stars.
static func stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

# ---------------------------------------------------------------- controls

static func button(text: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Audio.play("click"))
	return b

## Gold call-to-action button.
static func primary(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", sb(Color(0.9, 0.62, 0.14), 12))
	b.add_theme_stylebox_override("hover", sb(Color(0.98, 0.72, 0.24), 12))
	b.add_theme_stylebox_override("pressed", sb(Color(0.76, 0.5, 0.1), 12))
	b.add_theme_stylebox_override("disabled", sb(Color(0.2, 0.22, 0.27, 0.9), 12))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ACCENT_DARK)
	b.add_theme_font_override("font", bold())
	return b

static func danger(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", sb(DANGER, 12))
	b.add_theme_stylebox_override("hover", sb(DANGER.lightened(0.15), 12))
	b.add_theme_stylebox_override("pressed", sb(DANGER.darkened(0.2), 12))
	return b

static func label(text: String, size: int, color: Color = TEXT, is_bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if is_bold:
		l.add_theme_font_override("font", bold())
	return l

## Small uppercase caption used as a section header.
static func caption(text: String) -> Label:
	var l := label(text.to_upper(), 13, MUTED, true)
	l.add_theme_constant_override("outline_size", 0)
	return l

static func progress_bar(fill: Color, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var bg := sb(Color(1, 1, 1, 0.08), 999, 0)
	var fg := sb(fill, 999, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar

static func bold() -> SystemFont:
	if _bold == null:
		_bold = SystemFont.new()
		_bold.font_names = PackedStringArray(["SF Pro Rounded", "SF Pro Display", "Helvetica Neue", "Arial"])
		_bold.font_weight = 750
	return _bold

# ---------------------------------------------------------------- theme

static func make_theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["SF Pro Rounded", "SF Pro Display", "Helvetica Neue", "Arial"])
	f.font_weight = 560
	t.default_font = f
	t.default_font_size = 19
	t.set_stylebox("panel", "PanelContainer", panel())
	var normal := sb(BTN, 12)
	normal.border_color = BORDER
	normal.set_border_width_all(1)
	var hover := sb(BTN.lightened(0.12), 12)
	hover.border_color = Color(ACCENT, 0.45)
	hover.set_border_width_all(1)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", sb(Color(0.88, 0.62, 0.15), 12))
	t.set_stylebox("hover_pressed", "Button", sb(Color(0.95, 0.7, 0.22), 12))
	t.set_stylebox("disabled", "Button", sb(Color(0.12, 0.14, 0.18, 0.8), 12))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", ACCENT_DARK)
	t.set_color("font_hover_pressed_color", "Button", ACCENT_DARK)
	t.set_color("font_disabled_color", "Button", Color(0.46, 0.49, 0.55))
	t.set_color("font_color", "Label", TEXT)
	var sep := StyleBoxLine.new()
	sep.color = Color(1, 1, 1, 0.08)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 10)
	var tip := sb(Color(0.04, 0.05, 0.08, 0.97), 10, 12)
	tip.border_color = BORDER
	tip.set_border_width_all(1)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_font_size("font_size", "TooltipLabel", 16)
	var track := sb(Color(1, 1, 1, 0.1), 999, 0)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", sb(ACCENT, 999, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(ACCENT.lightened(0.15), 999, 0))
	return t
