extends Button
## A tower card in the build bar: hotkey badge, portrait, name, coin cost and a strip in the
## tower's damage-type color. Dims (with a red cost) when unaffordable, glows gold when picked,
## lifts slightly on hover. Toggle button: `pressed` / `set_pressed_no_signal` as usual.

const UiStyle = preload("res://scripts/ui/ui_style.gd")
const Defs = preload("res://scripts/data/defs.gd")

const SIZE := Vector2(118, 132)

var type_id := ""
var _icon: TextureRect
var _cost: Label
var _coin: Panel
var _name: Label
var _badge: PanelContainer
var _strip: Panel
var _affordable := true
var _locked := false

func setup(id: String, hotkey: int) -> void:
	type_id = id
	var d: Dictionary = Defs.TOWERS[id]
	var accent := UiStyle.damage_color(String(d["damage_type"]))
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	pivot_offset = SIZE * 0.5
	add_theme_stylebox_override("normal", _box(Color(0.13, 0.16, 0.22, 0.95), Color(1, 1, 1, 0.07), 1))
	add_theme_stylebox_override("hover", _box(Color(0.17, 0.21, 0.29, 0.98), Color(accent, 0.7), 1))
	add_theme_stylebox_override("pressed", _box(Color(0.2, 0.18, 0.1, 0.98), UiStyle.ACCENT, 2))
	add_theme_stylebox_override("hover_pressed", _box(Color(0.24, 0.21, 0.12, 0.98), UiStyle.ACCENT, 2))
	add_theme_stylebox_override("disabled", _box(Color(0.1, 0.12, 0.16, 0.9), Color(1, 1, 1, 0.04), 1))
	pressed.connect(func(): Audio.play("click"))
	mouse_entered.connect(func(): _lift(true))
	mouse_exited.connect(func(): _lift(false))

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_top = 8
	v.offset_bottom = -12
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_icon)
	_name = UiStyle.label(String(d["name"]), 14, UiStyle.TEXT, true)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_name)
	var cost_row := HBoxContainer.new()
	cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cost_row.add_theme_constant_override("separation", 5)
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost_row)
	_coin = Panel.new()
	_coin.custom_minimum_size = Vector2(11, 11)
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply(_coin, UiStyle.sb(UiStyle.ACCENT, 6, 0))
	cost_row.add_child(_coin)
	_cost = UiStyle.label(str(Defs.build_cost(id)), 15, UiStyle.ACCENT.lightened(0.2), true)
	_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_row.add_child(_cost)

	# Hotkey badge, top-left corner.
	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := UiStyle.sb(Color(0, 0, 0, 0.45), 6, 0)
	bs.content_margin_left = 6
	bs.content_margin_right = 6
	bs.content_margin_top = 1
	bs.content_margin_bottom = 1
	UiStyle.apply(_badge, bs)
	_badge.position = Vector2(6, 6)
	add_child(_badge)
	var key := UiStyle.label(str(hotkey), 12, UiStyle.MUTED, true)
	_badge.add_child(key)

	# Damage-type strip along the bottom edge.
	_strip = Panel.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ss := UiStyle.sb(accent, 2, 0)
	UiStyle.apply(_strip, ss)
	add_child(_strip)
	_strip.anchor_left = 0.0
	_strip.anchor_right = 1.0
	_strip.anchor_top = 1.0
	_strip.anchor_bottom = 1.0
	_strip.offset_left = 18
	_strip.offset_right = -18
	_strip.offset_top = -6
	_strip.offset_bottom = -3

func set_portrait(tex: Texture2D) -> void:
	_icon.texture = tex

## Gold on hand: dims the card and turns the cost red when it can't be bought.
func set_affordable(ok: bool) -> void:
	_affordable = ok
	_refresh()

## Locked by a challenge modifier (Limited Arsenal): hidden cost, greyed out.
func set_locked(on: bool) -> void:
	_locked = on
	_refresh()

func _refresh() -> void:
	disabled = _locked or not _affordable
	_cost.text = "Locked" if _locked else str(Defs.build_cost(type_id))
	_cost.add_theme_color_override("font_color", UiStyle.MUTED if _locked else (UiStyle.ACCENT.lightened(0.2) if _affordable else UiStyle.BAD))
	_coin.visible = not _locked
	_icon.modulate = Color(1, 1, 1, 1.0 if not disabled else 0.38)
	_name.modulate = Color(1, 1, 1, 1.0 if not disabled else 0.55)
	_strip.modulate.a = 1.0 if not disabled else 0.3

func _lift(on: bool) -> void:
	if disabled:
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * (1.05 if on else 1.0), 0.1).set_trans(Tween.TRANS_QUAD)

func _box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := UiStyle.sb(bg, 14, 0)
	s.border_color = border
	s.set_border_width_all(width)
	return s
