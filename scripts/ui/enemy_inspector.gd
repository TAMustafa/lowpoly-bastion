extends PanelContainer
## Small panel that follows the cursor while hovering an enemy: portrait, name, HP, traits, status.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

var _icon: TextureRect
var _name: Label
var _hp: Label
var _bar: ProgressBar
var _traits: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.sb(Color(0.06, 0.08, 0.11, 0.93), 12)
	sb.set_content_margin_all(12)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(260, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	add_child(h)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(64, 64)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	v.add_child(_name)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.15, 0.18)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.4, 0.85, 0.4)
	fg.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fg)
	v.add_child(_bar)
	_hp = Label.new()
	_hp.add_theme_font_size_override("font_size", 15)
	_hp.add_theme_color_override("font_color", UiStyle.MUTED)
	v.add_child(_hp)
	_traits = Label.new()
	_traits.add_theme_font_size_override("font_size", 15)
	_traits.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	_traits.autowrap_mode = TextServer.AUTOWRAP_WORD
	_traits.custom_minimum_size = Vector2(170, 0)
	v.add_child(_traits)
	visible = false

## info keys: name, color, hp, max_hp, traits (Array[String]), icon (Texture2D or null). Empty hides.
func show_enemy(info: Dictionary, at: Vector2) -> void:
	if info.is_empty():
		visible = false
		return
	_icon.texture = info.get("icon")
	_icon.visible = _icon.texture != null
	_name.text = info["name"]
	_name.add_theme_color_override("font_color", Color(info["color"]).lightened(0.35))
	_bar.max_value = float(info["max_hp"])
	_bar.value = float(info["hp"])
	_hp.text = "HP %d / %d   ·   %dg bounty" % [ceili(info["hp"]), ceili(info["max_hp"]), info["bounty"]]
	_traits.text = "  ·  ".join(info["traits"])
	_traits.visible = not info["traits"].is_empty()
	visible = true
	reset_size()
	var vp := get_parent_area_size()
	var pos := at + Vector2(24, 24)
	if pos.x + size.x > vp.x - 8:
		pos.x = at.x - 24 - size.x
	if pos.y + size.y > vp.y - 8:
		pos.y = at.y - 24 - size.y
	position = pos
