extends Control
## Floating panel tied to the selected tower: level pips, the stats that matter for this tower with
## next-tier gains, upgrade (hover previews the new range) or a choice of two specializations at
## tier III, targeting mode (for towers that aim), and sell. A connector line points at the tower.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

signal upgrade_pressed
signal sell_pressed
signal target_set(mode: String)
signal upgrade_hover(on: bool)
signal spec_chosen(spec_id: String)
signal spec_hover(spec_id: String)   ## "" when the pointer leaves

## Stat rows: key, label, value format, suffix. Shown only when the tower has the stat.
const ROWS := [
	["damage", "Damage", "%.0f", ""],
	["rate", "Fire rate", "%.1f", " /s"],
	["range", "Range", "%.1f", ""],
	["splash", "Splash", "%.1f", ""],
	["slow", "Slow", "%.0f", "%"],
	["burn", "Burn", "%.0f", " /s"],
	["chains", "Targets", "%.0f", ""],
	["income", "Gold / wave", "%.0f", ""],
	["buff", "Ally damage", "+%.0f", "%"],
]
const PERCENT_KEYS := ["slow", "buff"]
const MODES := [["first", "First"], ["last", "Last"], ["strong", "Strong"], ["weak", "Weak"], ["close", "Close"]]

var _card: PanelContainer
var _card_id := 0
var _title: Label
var _sub: Label
var _pips: Array[Panel] = []
var _rows := {}
var _btn_upgrade: Button
var _spec_box: VBoxContainer
var _spec_btns: Array[Button] = []
var _target_cap: Label
var _target_row: HBoxContainer
var _target_btns := {}
var _dealt: Label
var _btn_sell: Button
var _connector: Connector

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

## info keys: id, name, level, max_level, cur, next, range_cur, range_next, dealt, upgrade_cost, specs,
## gold, sell_value, target, targeting, damage_type, hits_air, high. Empty dict hides the card.
func show_info(info: Dictionary) -> void:
	if info.is_empty():
		_card.visible = false
		_connector.visible = false
		_card_id = 0
		return
	var level := int(info["level"])
	_title.text = String(info["name"])
	var bits := ["Tier %s" % ["I", "II", "III", "IV"][level]]
	if String(info["damage_type"]) != "":
		bits.append("%s damage" % String(info["damage_type"]).capitalize())
	if info["hits_air"]:
		bits.append("hits air")
	if info["high"]:
		bits.append("high ground +15% range")
	_sub.text = "  ·  ".join(bits)
	for i in _pips.size():
		_pips[i].add_theme_stylebox_override("panel", _pip_style(i <= level))
	_fill_rows(info["cur"], info["next"], float(info["range_cur"]), float(info["range_next"]))
	_fill_upgrade(info)
	_target_cap.visible = info["targeting"]
	_target_row.visible = info["targeting"]
	for mode in _target_btns:
		_target_btns[mode].set_pressed_no_signal(mode == info["target"])
	_dealt.text = "Damage dealt  %d" % int(info["dealt"])
	_btn_sell.text = "Sell +%dg  [X]" % info["sell_value"]
	var first_show: bool = int(info["id"]) != _card_id
	_card_id = int(info["id"])
	_card.visible = true
	_connector.visible = true
	_card.reset_size()
	if first_show:
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.15)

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

# ---------------------------------------------------------------- filling

func _fill_rows(cur: Dictionary, nxt: Dictionary, range_cur: float, range_next: float) -> void:
	for row in ROWS:
		var key: String = row[0]
		var labels: Array = _rows[key]
		var value := range_cur if key == "range" else float(cur.get(key, 0.0))
		var show := value > 0.0
		for l in labels:
			l.visible = show
		if not show:
			continue
		var next_value := range_next if key == "range" else float(nxt.get(key, value))
		var scale := 100.0 if key in PERCENT_KEYS else 1.0
		labels[1].text = (row[2] % (value * scale)) + row[3]
		var gain := (next_value - value) * scale
		labels[2].text = ("+" + row[2].trim_prefix("+")) % gain if not nxt.is_empty() and gain > 0.0001 else ""

func _fill_upgrade(info: Dictionary) -> void:
	var specs: Array = info["specs"]
	var gold := int(info["gold"])
	_spec_box.visible = not specs.is_empty()
	_btn_upgrade.visible = specs.is_empty()
	if not specs.is_empty():
		for i in _spec_btns.size():
			var b := _spec_btns[i]
			b.visible = i < specs.size()
			if i >= specs.size():
				continue
			var s: Dictionary = specs[i]
			var cost := int(s["cost"])
			b.set_meta("spec_id", s["id"])
			b.text = "%s  ·  %dg\n%s" % [s["name"], cost, s["desc"]]
			b.disabled = gold < cost
			b.tooltip_text = "" if gold >= cost else "Need %d more gold" % (cost - gold)
		return
	var cost := int(info["upgrade_cost"])
	if cost < 0:
		_btn_upgrade.text = "Fully upgraded"
		_btn_upgrade.disabled = true
	elif gold < cost:
		_btn_upgrade.text = "Upgrade %dg  ·  need %d more" % [cost, cost - gold]
		_btn_upgrade.disabled = true
	else:
		_btn_upgrade.text = "Upgrade to Tier %s  ·  %dg   [U]" % [["I", "II", "III"][mini(int(info["level"]) + 1, 2)], cost]
		_btn_upgrade.disabled = false

func _pip_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.ACCENT if filled else Color(0.25, 0.28, 0.34)
	sb.set_corner_radius_all(4)
	return sb

# ---------------------------------------------------------------- layout

class Connector extends Control:
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	func _draw() -> void:
		var c := Color(1.0, 0.78, 0.25, 0.9)
		draw_line(from, to, c, 3.0, true)
		draw_circle(to, 7.0, c)
		draw_circle(to, 3.5, Color(0.07, 0.09, 0.13))

func _label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if color != Color.WHITE:
		l.add_theme_color_override("font_color", color)
	return l

func _gold_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", UiStyle.sb(Color(0.85, 0.58, 0.12), 12))
	b.add_theme_stylebox_override("hover", UiStyle.sb(Color(0.96, 0.7, 0.2), 12))
	b.add_theme_stylebox_override("pressed", UiStyle.sb(Color(0.72, 0.47, 0.08), 12))
	b.add_theme_stylebox_override("disabled", UiStyle.sb(Color(0.2, 0.22, 0.27), 12))
	b.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
	b.add_theme_color_override("font_hover_color", Color(0.12, 0.08, 0.02))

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
	_card.custom_minimum_size = Vector2(400, 0)
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)
	# Header: name + level pips
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = _label("", 26, UiStyle.ACCENT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 5)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pips)
	for i in 4:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(22, 10)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pip)
		_pips.append(pip)
	_sub = _label("", 15, UiStyle.MUTED)
	v.add_child(_sub)
	v.add_child(HSeparator.new())
	# Stats grid: name | value | gain at next tier
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	for row in ROWS:
		var n := _label(row[1], 17, Color(0.7, 0.75, 0.82))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := _label("", 19)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var d := _label("", 17, UiStyle.GOOD)
		d.custom_minimum_size = Vector2(56, 0)
		for l in [n, val, d]:
			grid.add_child(l)
		_rows[row[0]] = [n, val, d]
	# Upgrade button (hover previews the next tier's range in the world)
	_btn_upgrade = UiStyle.button("Upgrade", Vector2(0, 58))
	_btn_upgrade.add_theme_font_size_override("font_size", 20)
	_gold_button(_btn_upgrade)
	_btn_upgrade.pressed.connect(func(): upgrade_pressed.emit())
	_btn_upgrade.mouse_entered.connect(func(): upgrade_hover.emit(true))
	_btn_upgrade.mouse_exited.connect(func(): upgrade_hover.emit(false))
	v.add_child(_btn_upgrade)
	# Specialization choice (tier III → IV)
	_spec_box = VBoxContainer.new()
	_spec_box.add_theme_constant_override("separation", 6)
	v.add_child(_spec_box)
	_spec_box.add_child(_label("Choose a specialization", 15, UiStyle.MUTED))
	for i in 2:
		var b := UiStyle.button("", Vector2(0, 64))
		b.add_theme_font_size_override("font_size", 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_gold_button(b)
		b.pressed.connect(func(): spec_chosen.emit(String(b.get_meta("spec_id", ""))))
		b.mouse_entered.connect(func(): spec_hover.emit(String(b.get_meta("spec_id", ""))))
		b.mouse_exited.connect(func(): spec_hover.emit(""))
		_spec_box.add_child(b)
		_spec_btns.append(b)
	# Targeting: segmented control
	_target_cap = _label("Targeting  [T]", 14, UiStyle.MUTED)
	v.add_child(_target_cap)
	_target_row = HBoxContainer.new()
	_target_row.add_theme_constant_override("separation", 4)
	v.add_child(_target_row)
	for pair in MODES:
		var b := UiStyle.button(pair[1], Vector2(70, 36))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 15)
		var mode: String = pair[0]
		b.pressed.connect(func(): target_set.emit(mode))
		_target_row.add_child(b)
		_target_btns[mode] = b
	v.add_child(HSeparator.new())
	# Footer: damage dealt + sell
	var foot := HBoxContainer.new()
	v.add_child(foot)
	_dealt = _label("", 15, UiStyle.MUTED)
	_dealt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dealt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_dealt)
	_btn_sell = UiStyle.button("Sell", Vector2(150, 40))
	_btn_sell.add_theme_font_size_override("font_size", 16)
	_btn_sell.add_theme_stylebox_override("normal", UiStyle.sb(Color(0.5, 0.17, 0.15), 10))
	_btn_sell.add_theme_stylebox_override("hover", UiStyle.sb(Color(0.65, 0.22, 0.19), 10))
	_btn_sell.add_theme_stylebox_override("pressed", UiStyle.sb(Color(0.4, 0.13, 0.12), 10))
	_btn_sell.pressed.connect(func(): sell_pressed.emit())
	foot.add_child(_btn_sell)
	_card.visible = false
	_connector.visible = false
