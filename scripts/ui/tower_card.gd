extends Control
## Floating panel tied to the selected tower: tier pips, stats with next-tier gains, upgrade
## (hover previews the new range), targeting mode, sell. A connector line points at the tower.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

signal upgrade_pressed
signal sell_pressed
signal target_set(mode: String)
signal upgrade_hover(on: bool)

var _card: PanelContainer
var _card_id := 0
var _card_title: Label
var _card_sub: Label
var _pips: Array[Panel] = []
var _stat_rows := {}
var _btn_upgrade: Button
var _btn_sell: Button
var _target_btns := {}
var _card_dealt: Label
var _connector: Connector

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

## info keys: id, name, tier, max_tier, cur, next, range_cur, range_next, dealt, upgrade_cost, gold,
## sell_value, target, damage_type, high. Empty dict hides the card.
func show_info(info: Dictionary) -> void:
	if info.is_empty():
		_card.visible = false
		_connector.visible = false
		_card_id = 0
		return
	var tier := int(info["tier"])
	_card_title.text = String(info["name"])
	_card_sub.text = "Tier %s  ·  %s damage%s" % ["I".repeat(tier + 1), String(info["damage_type"]).capitalize(),
		"  ·  High ground +15% range" if info["high"] else ""]
	for i in _pips.size():
		_pips[i].visible = i <= int(info["max_tier"])
		_pips[i].add_theme_stylebox_override("panel", _pip_style(i <= tier))
	var cur: Dictionary = info["cur"]
	var nxt: Dictionary = info["next"]
	_set_row("Damage", "%.0f" % cur["damage"], _delta(cur, nxt, "damage", "%.0f"))
	_set_row("Fire rate", "%.1f /s" % cur["rate"], _delta(cur, nxt, "rate", "%.1f"))
	var rd := ""
	if not nxt.is_empty() and float(info["range_next"]) > float(info["range_cur"]):
		rd = "+%.1f" % (float(info["range_next"]) - float(info["range_cur"]))
	_set_row("Range", "%.1f" % info["range_cur"], rd)
	var has_splash := float(cur["splash"]) > 0.0
	for l in _stat_rows["Splash"]:
		l.visible = has_splash
	if has_splash:
		_set_row("Splash", "%.1f" % cur["splash"], _delta(cur, nxt, "splash", "%.1f"))
	var cost := int(info["upgrade_cost"])
	var gold := int(info["gold"])
	if cost < 0:
		_btn_upgrade.text = "Fully upgraded"
		_btn_upgrade.disabled = true
	elif gold < cost:
		_btn_upgrade.text = "Upgrade %dg  ·  need %d more" % [cost, cost - gold]
		_btn_upgrade.disabled = true
	else:
		_btn_upgrade.text = "Upgrade to Tier %s  ·  %dg   [U]" % ["I".repeat(tier + 2), cost]
		_btn_upgrade.disabled = false
	_btn_sell.text = "Sell +%dg  [X]" % info["sell_value"]
	for mode in _target_btns:
		_target_btns[mode].set_pressed_no_signal(mode == info["target"])
	_card_dealt.text = "Damage dealt  %d" % int(info["dealt"])
	var first_show: bool = int(info["id"]) != _card_id
	_card_id = int(info["id"])
	_card.visible = true
	_connector.visible = true
	_card.reset_size()
	if first_show:
		_card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_card, "modulate:a", 1.0, 0.15)

## Keeps the card beside the selected tower. screen_pt is in viewport pixels (Camera3D.unproject_position).
func follow(screen_pt: Vector2, on_screen: bool) -> void:
	if not _card.visible:
		return
	_connector.visible = on_screen
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pt
	var vs := size
	var cs := _card.size
	var pos := local + Vector2(80, -cs.y * 0.5)
	if pos.x + cs.x > vs.x - 16:
		pos.x = local.x - 80 - cs.x
	pos.x = clampf(pos.x, 16, vs.x - cs.x - 16)
	pos.y = clampf(pos.y, 96, maxf(96, vs.y - cs.y - 120))
	_card.position = pos
	var edge_x := pos.x if local.x < pos.x else pos.x + cs.x
	_connector.from = Vector2(edge_x, clampf(local.y, pos.y + 24, pos.y + cs.y - 24))
	_connector.to = local
	_connector.queue_redraw()

func _delta(cur: Dictionary, nxt: Dictionary, key: String, fmt: String) -> String:
	if nxt.is_empty():
		return ""
	var d := float(nxt[key]) - float(cur[key])
	return ("+" + fmt) % d if d > 0.0001 else ""

func _set_row(key: String, value: String, delta: String) -> void:
	var row: Array = _stat_rows[key]
	row[1].text = value
	row[2].text = delta

func _pip_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.ACCENT if filled else Color(0.25, 0.28, 0.34)
	sb.set_corner_radius_all(4)
	return sb

class Connector extends Control:
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	func _draw() -> void:
		var c := Color(1.0, 0.78, 0.25, 0.9)
		draw_line(from, to, c, 3.0, true)
		draw_circle(to, 7.0, c)
		draw_circle(to, 3.5, Color(0.07, 0.09, 0.13))

func _build() -> void:
	_connector = Connector.new()
	_connector.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_connector)
	_connector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = PanelContainer.new()
	var sb := UiStyle.sb(Color(0.07, 0.09, 0.13, 0.95), 16)
	sb.border_color = Color(UiStyle.ACCENT, 0.8)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	sb.shadow_size = 12
	sb.shadow_color = Color(0, 0, 0, 0.35)
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size = Vector2(380, 0)
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)
	# Header: name + tier pips
	var head := HBoxContainer.new()
	v.add_child(head)
	_card_title = Label.new()
	_card_title.add_theme_font_size_override("font_size", 26)
	_card_title.add_theme_color_override("font_color", UiStyle.ACCENT)
	_card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_card_title)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 5)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pips)
	for i in 4:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(24, 10)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pip)
		_pips.append(pip)
	_card_sub = Label.new()
	_card_sub.add_theme_font_size_override("font_size", 15)
	_card_sub.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	v.add_child(_card_sub)
	v.add_child(HSeparator.new())
	# Stats: name | current | +gain at next tier
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	for key in ["Damage", "Fire rate", "Range", "Splash"]:
		var n := Label.new()
		n.text = key
		n.add_theme_font_size_override("font_size", 17)
		n.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := Label.new()
		val.add_theme_font_size_override("font_size", 19)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var d := Label.new()
		d.add_theme_font_size_override("font_size", 17)
		d.add_theme_color_override("font_color", UiStyle.GOOD)
		d.custom_minimum_size = Vector2(56, 0)
		grid.add_child(n)
		grid.add_child(val)
		grid.add_child(d)
		_stat_rows[key] = [n, val, d]
	# Upgrade button (hover previews the next tier's range in the world)
	_btn_upgrade = UiStyle.button("Upgrade", Vector2(0, 58))
	_btn_upgrade.add_theme_font_size_override("font_size", 20)
	_btn_upgrade.add_theme_stylebox_override("normal", UiStyle.sb(Color(0.85, 0.58, 0.12), 12))
	_btn_upgrade.add_theme_stylebox_override("hover", UiStyle.sb(Color(0.96, 0.7, 0.2), 12))
	_btn_upgrade.add_theme_stylebox_override("pressed", UiStyle.sb(Color(0.72, 0.47, 0.08), 12))
	_btn_upgrade.add_theme_stylebox_override("disabled", UiStyle.sb(Color(0.2, 0.22, 0.27), 12))
	_btn_upgrade.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
	_btn_upgrade.add_theme_color_override("font_hover_color", Color(0.12, 0.08, 0.02))
	_btn_upgrade.pressed.connect(func(): upgrade_pressed.emit())
	_btn_upgrade.mouse_entered.connect(func(): upgrade_hover.emit(true))
	_btn_upgrade.mouse_exited.connect(func(): upgrade_hover.emit(false))
	v.add_child(_btn_upgrade)
	# Targeting: segmented control
	var cap := Label.new()
	cap.text = "Targeting  [T]"
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	v.add_child(cap)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	v.add_child(seg)
	for pair in [["first", "First"], ["last", "Last"], ["strong", "Strong"], ["weak", "Weak"], ["close", "Close"]]:
		var b := UiStyle.button(pair[1], Vector2(66, 36))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 15)
		var mode: String = pair[0]
		b.pressed.connect(func(): target_set.emit(mode))
		seg.add_child(b)
		_target_btns[mode] = b
	v.add_child(HSeparator.new())
	# Footer: damage dealt + sell
	var foot := HBoxContainer.new()
	v.add_child(foot)
	_card_dealt = Label.new()
	_card_dealt.add_theme_font_size_override("font_size", 15)
	_card_dealt.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	_card_dealt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_dealt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_card_dealt)
	_btn_sell = UiStyle.button("Sell", Vector2(150, 40))
	_btn_sell.add_theme_font_size_override("font_size", 16)
	_btn_sell.add_theme_stylebox_override("normal", UiStyle.sb(Color(0.5, 0.17, 0.15), 10))
	_btn_sell.add_theme_stylebox_override("hover", UiStyle.sb(Color(0.65, 0.22, 0.19), 10))
	_btn_sell.add_theme_stylebox_override("pressed", UiStyle.sb(Color(0.4, 0.13, 0.12), 10))
	_btn_sell.pressed.connect(func(): sell_pressed.emit())
	foot.add_child(_btn_sell)
	_card.visible = false
	_connector.visible = false
