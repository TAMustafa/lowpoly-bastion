extends CanvasLayer
## All 2D UI, built in code: top bar, build bar, next-wave panel, tower card, toasts, overlays.
## Talks to the main scene only through signals and the public set_*/show_* methods.

const Defs = preload("res://scripts/data/defs.gd")
const UiStyle = preload("res://scripts/ui/ui_style.gd")
const TowerCard = preload("res://scripts/ui/tower_card.gd")

signal build_selected(type_id: String)
signal next_wave_pressed
signal speed_pressed(mult: float)
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal difficulty_chosen(id: String)


var _root: Control
var _hud: Control
var _lbl_lives: Label
var _lbl_gold: Label
var _lbl_wave: Label
var _tower_buttons := {}
var _speed_buttons := {}
var _next_btn: Button
var _next_preview: Label
## The floating tower card (connect to its signals for upgrade/sell/targeting).
var card: TowerCard
var _toast: Label
var _toast_tween: Tween
var _menu: Control
var _menu_best := {}
var _pause: Control
var _end: Control
var _end_title: Label
var _end_stars: Label
var _end_stats: Label
var _sliders := {"music": [], "sfx": []}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_root = Control.new()
	_root.theme = UiStyle.make_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud = _layer()
	_build_top_left()
	_build_top_right()
	_build_build_bar()
	_build_next_wave()
	card = TowerCard.new()
	_hud.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_toast()
	_menu = _build_menu()
	_pause = _build_pause()
	_end = _build_end()
	card.show_info({})

# ---------------------------------------------------------------- public API

func show_menu(best: Dictionary) -> void:
	for id in _menu_best:
		var s := int(best.get(id, 0))
		_menu_best[id].text = _stars_text(s) if s > 0 else "not cleared"
	_sync_sliders()
	_menu.visible = true
	_pause.visible = false
	_end.visible = false
	_hud.visible = false

func show_game() -> void:
	_menu.visible = false
	_pause.visible = false
	_end.visible = false
	_hud.visible = true

func show_pause(on: bool) -> void:
	_sync_sliders()
	_pause.visible = on

func show_end(won: bool, stars: int, stats_text: String) -> void:
	_end_title.text = "Victory!" if won else "Defeat"
	_end_title.add_theme_color_override("font_color", UiStyle.ACCENT if won else Color(1, 0.45, 0.4))
	_end_stars.text = _stars_text(stars)
	_end_stars.visible = won
	_end_stats.text = stats_text
	_end.visible = true

func _sync_sliders() -> void:
	for kind in _sliders:
		for sl in _sliders[kind]:
			sl.set_value_no_signal(Audio.volumes[kind])

func set_lives(v: int) -> void:
	_lbl_lives.text = str(v)

func set_gold(v: int) -> void:
	_lbl_gold.text = str(v)
	for id in _tower_buttons:
		_tower_buttons[id].disabled = Defs.build_cost(id) > v

func set_wave(current: int, total: int) -> void:
	_lbl_wave.text = "Wave %d / %d" % [current, total]

func set_build_mode(type_id: String) -> void:
	for id in _tower_buttons:
		_tower_buttons[id].set_pressed_no_signal(id == type_id)

func set_speed(mult: float) -> void:
	for m in _speed_buttons:
		_speed_buttons[m].set_pressed_no_signal(is_equal_approx(m, mult))

func set_next_wave(text: String, enabled: bool, preview: String) -> void:
	_next_btn.text = text
	_next_btn.disabled = not enabled
	_next_preview.text = preview
	_next_preview.visible = preview != ""

func toast(text: String, color: Color = Color.WHITE) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)

func flash_lives() -> void:
	var tw := create_tween()
	_lbl_lives.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
	tw.tween_interval(0.35)
	tw.tween_callback(func(): _lbl_lives.remove_theme_color_override("font_color"))

# ---------------------------------------------------------------- layout

func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func _place(c: Control, preset: Control.LayoutPreset, parent: Control = null) -> void:
	(parent if parent else _hud).add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 18)

func _build_top_left() -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	p.add_child(h)
	_lbl_lives = _stat(h, Color(0.94, 0.33, 0.31), "Lives")
	_lbl_gold = _stat(h, UiStyle.ACCENT, "Gold")
	_lbl_wave = Label.new()
	_lbl_wave.add_theme_font_size_override("font_size", 24)
	h.add_child(_lbl_wave)
	_place(p, Control.PRESET_TOP_LEFT)

func _stat(parent: Control, color: Color, tip: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.tooltip_text = tip
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(18, 18)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(9)
	dot.add_theme_stylebox_override("panel", sb)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := Label.new()
	cap.text = tip
	cap.add_theme_font_size_override("font_size", 16)
	cap.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", color.lightened(0.25))
	h.add_child(dot)
	h.add_child(cap)
	h.add_child(l)
	parent.add_child(h)
	return l

func _build_top_right() -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	for m in [1.0, 2.0, 3.0]:
		var b := UiStyle.button("%dx" % int(m), Vector2(58, 44))
		b.toggle_mode = true
		b.tooltip_text = "Game speed (F cycles)"
		b.pressed.connect(func(): speed_pressed.emit(m))
		_speed_buttons[m] = b
		h.add_child(b)
	var pause := UiStyle.button("Pause", Vector2(90, 44))
	pause.tooltip_text = "Pause (Esc / P)"
	pause.pressed.connect(func(): pause_pressed.emit())
	h.add_child(pause)
	_place(p, Control.PRESET_TOP_RIGHT)

func _build_build_bar() -> void:
	var p := PanelContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var i := 1
	for id in Defs.TOWER_ORDER:
		var d: Dictionary = Defs.TOWERS[id]
		var b := UiStyle.button("%s\n%dg   [%d]" % [d["name"], Defs.build_cost(id), i], Vector2(158, 72))
		b.add_theme_font_size_override("font_size", 17)
		b.toggle_mode = true
		b.tooltip_text = _tower_tooltip(id)
		b.pressed.connect(func(): build_selected.emit(id))
		_tower_buttons[id] = b
		h.add_child(b)
		i += 1
	_place(p, Control.PRESET_CENTER_BOTTOM)

func _tower_tooltip(id: String) -> String:
	var d: Dictionary = Defs.TOWERS[id]
	var t0: Dictionary = d["tiers"][0]
	var parts := []
	if t0.has("damage"):
		parts.append("Damage %.0f" % t0["damage"])
	if float(t0["rate"]) > 0.0:
		parts.append("%.1f /s" % t0["rate"])
	if float(t0["range"]) > 0.0:
		parts.append("Range %.1f" % t0["range"])
	if t0.has("income"):
		parts.append("+%d gold per wave" % t0["income"])
	var specs := []
	for sid in d.get("specs", {}):
		specs.append(d["specs"][sid]["name"])
	return "%s\n%s\n%s\nTier IV: %s" % [d["name"], d["desc"], "  ·  ".join(parts), " or ".join(specs)]

func _build_next_wave() -> void:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	_next_preview = Label.new()
	_next_preview.add_theme_font_size_override("font_size", 17)
	_next_preview.add_theme_color_override("font_color", Color(0.78, 0.83, 0.9))
	v.add_child(_next_preview)
	_next_btn = UiStyle.button("Start Wave 1  [Space]", Vector2(300, 64))
	var sb := UiStyle.sb(Color(0.85, 0.55, 0.12), 12)
	_next_btn.add_theme_stylebox_override("normal", sb)
	_next_btn.add_theme_stylebox_override("hover", UiStyle.sb(Color(0.95, 0.65, 0.2), 12))
	_next_btn.add_theme_stylebox_override("pressed", UiStyle.sb(Color(0.7, 0.45, 0.1), 12))
	_next_btn.add_theme_font_size_override("font_size", 22)
	_next_btn.pressed.connect(func(): next_wave_pressed.emit())
	v.add_child(_next_btn)
	_place(p, Control.PRESET_BOTTOM_RIGHT)

func _volume_rows(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	parent.add_child(grid)
	for pair in [["Music", "music"], ["Sound effects", "sfx"]]:
		var l := Label.new()
		l.text = pair[0]
		l.add_theme_font_size_override("font_size", 17)
		grid.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.custom_minimum_size = Vector2(260, 28)
		sl.focus_mode = Control.FOCUS_NONE
		var kind: String = pair[1]
		sl.value = Audio.volumes[kind]
		sl.value_changed.connect(func(val): Audio.set_volume(kind, val))
		grid.add_child(sl)
		_sliders[kind].append(sl)

func _build_toast() -> void:
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	_hud.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 100
	_toast.offset_left = -400
	_toast.offset_right = 400

# ---------------------------------------------------------------- overlays

func _overlay() -> Array:
	var o := ColorRect.new()
	o.color = Color(0.02, 0.04, 0.08, 0.55)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	var sb := UiStyle.sb(Color(0.07, 0.09, 0.13, 0.94), 20)
	sb.set_content_margin_all(36)
	p.add_theme_stylebox_override("panel", sb)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	o.visible = false
	return [o, v]

func _title(parent: Control, text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _build_menu() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_title(v, "LOWPOLY BASTION", 64, UiStyle.ACCENT)
	_title(v, "Meadow Crossing  ·  10 waves  ·  choose a difficulty", 20, Color(0.75, 0.8, 0.88))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	for id in Defs.DIFFICULTY_ORDER:
		var d: Dictionary = Defs.DIFFICULTIES[id]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		var b := UiStyle.button("%s\n%s" % [d["name"], d["desc"]], Vector2(230, 130))
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(func(): difficulty_chosen.emit(id))
		col.add_child(b)
		var best := _title(col, "", 18, UiStyle.ACCENT)
		_menu_best[id] = best
		h.add_child(col)
	var vol_box := CenterContainer.new()
	v.add_child(vol_box)
	_volume_rows(vol_box)
	var help := _title(v, "Build: 1-6 or click a card, then click a tile  ·  Right-click / Esc cancels\n" +
		"Camera: WASD / arrows pan · Q/E or right-drag rotate · wheel / pinch zoom · middle-drag pan\n" +
		"Space: start / call next wave early for bonus gold  ·  U upgrade · X sell · T targeting · F speed · P pause", 16, Color(0.65, 0.7, 0.78))
	help.autowrap_mode = TextServer.AUTOWRAP_OFF
	return r[0]

func _build_pause() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_title(v, "Paused", 48)
	_volume_rows(v)
	for pair in [["Resume", resume_pressed], ["Restart", restart_pressed], ["Main Menu", menu_pressed]]:
		var b := UiStyle.button(pair[0], Vector2(280, 56))
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		v.add_child(b)
	return r[0]

func _build_end() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_end_title = _title(v, "", 60)
	_end_stars = _title(v, "", 56, UiStyle.ACCENT)
	_end_stats = _title(v, "", 20, Color(0.8, 0.85, 0.9))
	for pair in [["Play Again", restart_pressed], ["Main Menu", menu_pressed]]:
		var b := UiStyle.button(pair[0], Vector2(280, 56))
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		v.add_child(b)
	return r[0]

func _stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

# ---------------------------------------------------------------- theme
