extends CanvasLayer
## All 2D UI, built in code: top bar, build bar, next-wave panel, tower card, toasts, overlays.
## Talks to the main scene only through signals and the public set_*/show_* methods.

const Defs = preload("res://scripts/data/defs.gd")
const UiStyle = preload("res://scripts/ui/ui_style.gd")
const TowerCard = preload("res://scripts/ui/tower_card.gd")
const Portraits = preload("res://scripts/ui/portraits.gd")
const Notifier = preload("res://scripts/ui/notifier.gd")
const EnemyInspector = preload("res://scripts/ui/enemy_inspector.gd")
const Campaign = preload("res://scripts/data/campaign.gd")

signal build_selected(type_id: String)
signal next_wave_pressed
signal speed_pressed(mult: float)
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal difficulty_chosen(id: String)
signal help_pressed
signal give_up_pressed
signal level_chosen(index: int)
signal next_level_pressed
signal ability_pressed(id: String)

var _root: Control
var _hud: Control
var _lbl_lives: Label
var _lbl_gold: Label
var _lbl_wave: Label
var _tower_buttons := {}
var _speed_buttons := {}
var _next_btn: Button
var _next_caption: Label
var _chips: HBoxContainer
var _wave_bar: ProgressBar
var _break_bar: ProgressBar
## The floating tower card (connect to its signals for upgrade/sell/targeting).
var card: TowerCard
var portraits: Portraits
var notifier: Notifier
var inspector: EnemyInspector
var _gold_shown := 0.0
var _gold_target := 0
var _danger: ColorRect
var _danger_on := false
var _help: Control
var _end_chart: VBoxContainer
var _end_star_labels: Array[Label] = []
var _menu: Control
var _menu_best := {}
var _menu_levels: Array = []
var _page_campaign: VBoxContainer
var _page_difficulty: VBoxContainer
var _level_buttons: Array[Button] = []
var _diff_title: Label
var _diff_sub: Label
var _campaign_stars: Label
var _ability_info: Label
var _end_next: Button
var _boss_panel: PanelContainer
var _ability_buttons := {}
var _ability_bars := {}
var _ability_key := ""
var _next_state := ["", false, {}]
var _boss_name: Label
var _boss_bar: ProgressBar
var _pause: Control
var _end: Control
var _end_title: Label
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
	_danger = _build_danger()
	_hud = _layer()
	portraits = Portraits.new()
	add_child(portraits)
	portraits.rendered.connect(_apply_portraits)
	_build_frame()
	card = TowerCard.new()
	_hud.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notifier = Notifier.new()
	_hud.add_child(notifier)
	notifier.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inspector = EnemyInspector.new()
	_hud.add_child(inspector)
	_menu = _build_menu()
	_pause = _build_pause()
	_end = _build_end()
	_help = _build_help()
	card.show_info({})

# ---------------------------------------------------------------- public API

## levels: one dict per map (index, id, name, biome, waves, boss, unlocked, best, per_difficulty).
func show_menu(levels: Array) -> void:
	_menu_levels = levels
	var total := 0
	for i in levels.size():
		var info: Dictionary = levels[i]
		total += int(info["best"])
		var b := _level_buttons[i]
		b.disabled = not info["unlocked"]
		if info["unlocked"]:
			var stars := _stars_text(int(info["best"])) if int(info["best"]) > 0 else "not cleared"
			b.text = "%s\n%s   ·   %d waves%s" % [info["name"], stars, info["waves"], "   ·   BOSS" if info["boss"] != "" else ""]
		else:
			b.text = "%s\nLocked: win the previous map" % info["name"]
	_campaign_stars.text = "★ %d / %d" % [total, levels.size() * 3]
	var parts := []
	for id in Defs.ABILITY_ORDER:
		var a: Dictionary = Defs.ABILITIES[id]
		var need := int(a["unlock_stars"])
		parts.append("%s %s" % [a["name"], "✓" if total >= need else "(%d★)" % need])
	_ability_info.text = "Abilities:  " + "   ·   ".join(parts)
	_show_page(true)
	_sync_sliders()
	_menu.visible = true
	_pause.visible = false
	_end.visible = false
	_help.visible = false
	_hud.visible = false
	set_danger(false)
	notifier.clear()

func show_game() -> void:
	notifier.clear()
	inspector.visible = false
	_menu.visible = false
	_pause.visible = false
	_end.visible = false
	_hud.visible = true

func show_pause(on: bool) -> void:
	_sync_sliders()
	_pause.visible = on
	if not on:
		_help.visible = false

func show_help(on: bool) -> void:
	_help.visible = on

## chart: Array of {type, name, damage} (top towers), shown as bars with portraits.
func show_end(won: bool, stars: int, stats_text: String, chart: Array, has_next: bool = false) -> void:
	_end_next.visible = won and has_next
	_end_title.text = "Victory!" if won else "Defeat"
	_end_title.add_theme_color_override("font_color", UiStyle.ACCENT if won else Color(1, 0.45, 0.4))
	_end_stats.text = stats_text
	for c in _end_chart.get_children():
		c.queue_free()
	var top := 1.0
	for row in chart:
		top = maxf(top, float(row["damage"]))
	for row in chart:
		_end_chart.add_child(_chart_row(row, top))
	set_danger(false)
	inspector.visible = false
	_end.visible = true
	# Stars pop in one by one.
	for i in _end_star_labels.size():
		var l := _end_star_labels[i]
		var earned := won and i < stars
		l.text = "★" if earned else "☆"
		l.add_theme_color_override("font_color", UiStyle.ACCENT if earned else Color(0.35, 0.38, 0.45))
		l.visible = won
		l.scale = Vector2.ZERO
		l.pivot_offset = Vector2(28, 34)
		var tw := l.create_tween()
		tw.tween_interval(0.35 + 0.3 * i)
		tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if earned:
			tw.parallel().tween_callback(func(): Audio.play("coin", 1.0 + 0.15 * i))

func _chart_row(row: Dictionary, top: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = portraits.tower(row["type"])
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var name_l := _title(h, row["name"], 17)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_l.custom_minimum_size = Vector2(170, 0)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(240, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = top
	bar.value = 0.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.16, 0.2)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = UiStyle.ACCENT
	fg.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	h.add_child(bar)
	bar.create_tween().tween_property(bar, "value", float(row["damage"]), 0.9).set_delay(0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var num := _title(h, "%d" % int(row["damage"]), 17, UiStyle.MUTED)
	num.custom_minimum_size = Vector2(70, 0)
	return h

func _sync_sliders() -> void:
	for kind in _sliders:
		for sl in _sliders[kind]:
			sl.set_value_no_signal(Audio.volumes[kind])

func set_lives(v: int) -> void:
	_lbl_lives.text = str(v)

## Pulsing red edge glow while lives are low.
func set_danger(on: bool) -> void:
	_danger_on = on
	if not on:
		_danger.modulate.a = 0.0

func set_gold(v: int) -> void:
	if v > _gold_target and _hud.visible:
		_lbl_gold.add_theme_color_override("font_color", Color(1, 1, 0.8))
		var tw := create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func(): _lbl_gold.add_theme_color_override("font_color", UiStyle.ACCENT.lightened(0.25)))
	else:
		_gold_shown = v
	_gold_target = v
	for id in _tower_buttons:
		_tower_buttons[id].disabled = Defs.build_cost(id) > v

func set_wave(current: int, total: int) -> void:
	_lbl_wave.text = "Wave %d / %d" % [current, total]

## Fraction of the current wave already dealt with (hidden between waves).
func set_wave_progress(fraction: float, active: bool) -> void:
	_wave_bar.visible = active
	_wave_bar.value = fraction

func banner(title: String, subtitle: String = "", color: Color = UiStyle.ACCENT) -> void:
	notifier.banner(title, subtitle, color)

func toast_enemy(type_id: String, text: String, color: Color) -> void:
	notifier.toast(text, color, portraits.enemy(type_id))

func _process(delta: float) -> void:
	if absf(_gold_shown - _gold_target) > 0.5:
		_gold_shown = lerpf(_gold_shown, _gold_target, minf(1.0, 12.0 * delta / maxf(Engine.time_scale, 0.01)))
		_lbl_gold.text = str(roundi(_gold_shown))
	elif _lbl_gold.text != str(_gold_target):
		_gold_shown = _gold_target
		_lbl_gold.text = str(_gold_target)
	if _danger_on:
		_danger.modulate.a = 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.005)

func set_build_mode(type_id: String) -> void:
	for id in _tower_buttons:
		_tower_buttons[id].set_pressed_no_signal(id == type_id)

func set_speed(mult: float) -> void:
	for m in _speed_buttons:
		_speed_buttons[m].set_pressed_no_signal(is_equal_approx(m, mult))

## summary: {enemy_type: count} for the upcoming wave (empty after the last wave).
func set_next_wave(text: String, enabled: bool, summary: Dictionary) -> void:
	_next_state = [text, enabled, summary]
	_next_btn.text = text
	_next_btn.disabled = not enabled
	for c in _chips.get_children():
		c.queue_free()
	for id in summary:
		_chips.add_child(_chip(id, int(summary[id])))
	_next_caption.visible = not summary.is_empty()
	_chips.visible = not summary.is_empty()

func _chip(id: String, count: int) -> Control:
	var d: Dictionary = Defs.ENEMIES[id]
	var pill := PanelContainer.new()
	UiStyle.apply(pill, UiStyle.pill())
	pill.tooltip_text = "%s\n%s" % [d["name"], d["desc"]]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	pill.add_child(h)
	var tex := portraits.enemy(id)
	if tex:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(icon)
	var l := UiStyle.label("×%d" % count if tex else "%d %s" % [count, d["name"]], 17, UiStyle.TEXT, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return pill

## Remaining break time before the next wave auto-starts (0..1); hidden while a wave is spawning.
func set_break_progress(fraction: float, active: bool) -> void:
	_break_bar.visible = active
	_break_bar.value = fraction

func toast(text: String, color: Color = Color.WHITE) -> void:
	notifier.toast(text, color)

func flash_lives() -> void:
	_danger.modulate.a = 1.0
	if not _danger_on:
		create_tween().tween_property(_danger, "modulate:a", 0.0, 0.6)
	var tw := create_tween()
	_lbl_lives.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
	tw.tween_interval(0.35)
	tw.tween_callback(func(): _lbl_lives.remove_theme_color_override("font_color"))

# ---------------------------------------------------------------- layout
# Everything in-game sits inside one padded frame: a top bar and a bottom bar built from
# containers, so panels keep their margins whatever their content or the window size.

const EDGE := 20

func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Layout-only container that never swallows clicks meant for the 3D world.
func _passive(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _build_frame() -> void:
	var frame: MarginContainer = _passive(MarginContainer.new())
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, EDGE)
	_hud.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col: VBoxContainer = _passive(VBoxContainer.new())
	frame.add_child(col)
	# Top bar: stats left, controls right.
	var top: HBoxContainer = _passive(HBoxContainer.new())
	col.add_child(top)
	top.add_child(_build_stats())
	var top_gap: Control = _passive(Control.new())
	top_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_gap)
	var controls := _build_controls()
	controls.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(controls)
	# Boss health bar, centered under the top bar (hidden unless a boss is alive).
	var boss_row: HBoxContainer = _passive(HBoxContainer.new())
	boss_row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(boss_row)
	boss_row.add_child(_build_boss_bar())
	# Spacer pushes the bottom bar down.
	var mid: Control = _passive(Control.new())
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)
	# Bottom bar: build cards centered, next-wave panel on the right. Equal side columns keep
	# the build bar centered on screen.
	var bottom: HBoxContainer = _passive(HBoxContainer.new())
	bottom.add_theme_constant_override("separation", 16)
	col.add_child(bottom)
	var left: HBoxContainer = _passive(HBoxContainer.new())
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(left)
	var powers := _build_abilities()
	powers.size_flags_vertical = Control.SIZE_SHRINK_END
	left.add_child(powers)
	var build := _build_build_bar()
	build.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(build)
	var right: HBoxContainer = _passive(HBoxContainer.new())
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(right)
	var next := _build_next_wave()
	next.size_flags_vertical = Control.SIZE_SHRINK_END
	right.add_child(next)

const ABILITY_COLORS := {"meteor": Color(0.85, 0.38, 0.15), "freeze": Color(0.3, 0.62, 0.85), "barricade": Color(0.55, 0.4, 0.25)}

func _build_abilities() -> Control:
	var p := PanelContainer.new()
	UiStyle.apply(p, UiStyle.panel(false, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(UiStyle.caption("Abilities"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for id in Defs.ABILITY_ORDER:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		h.add_child(col)
		var b := UiStyle.button("", Vector2(96, 70))
		b.add_theme_font_size_override("font_size", 14)
		var c: Color = ABILITY_COLORS[id]
		b.add_theme_stylebox_override("normal", UiStyle.sb(c.darkened(0.25), 12))
		b.add_theme_stylebox_override("hover", UiStyle.sb(c, 12))
		b.add_theme_stylebox_override("pressed", UiStyle.sb(c.lightened(0.2), 12))
		b.pressed.connect(func(): ability_pressed.emit(id))
		col.add_child(b)
		var bar := UiStyle.progress_bar(c.lightened(0.3), 4)
		bar.max_value = 1.0
		col.add_child(bar)
		_ability_buttons[id] = b
		_ability_bars[id] = bar
	return p

## states: from Abilities.states(). Only redraws when something visible changed.
func set_abilities(states: Array) -> void:
	var key := ""
	for st in states:
		key += "%s%s%d" % [st["id"], st["state"], ceili(st["remaining"])]
	if key == _ability_key:
		return
	_ability_key = key
	for st in states:
		var b: Button = _ability_buttons[st["id"]]
		var bar: ProgressBar = _ability_bars[st["id"]]
		var short: String = st["short"]
		match st["state"]:
			"ready":
				b.text = "%s\n[%s]" % [short, st["key"]]
				b.disabled = false
				bar.value = 1.0
			"cooldown":
				b.text = "%s\n%ds" % [short, ceili(st["remaining"])]
				b.disabled = true
				bar.value = st["fraction"]
			_:
				b.text = "%s\n%d★" % [short, st["unlock"]]
				b.disabled = true
				bar.value = 0.0
		b.tooltip_text = "%s  [%s]\n%s%s" % [st["name"], st["key"], st["desc"],
			"\nUnlocks at %d campaign stars." % st["unlock"] if st["state"] == "locked" else ""]

func _build_boss_bar() -> Control:
	_boss_panel = PanelContainer.new()
	UiStyle.apply(_boss_panel, UiStyle.accent_panel(Color(1.0, 0.4, 0.35), 12))
	_boss_panel.custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_boss_panel.add_child(v)
	_boss_name = UiStyle.label("", 20, Color(1.0, 0.6, 0.55), true)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_boss_name)
	_boss_bar = UiStyle.progress_bar(Color(0.95, 0.3, 0.28), 12)
	v.add_child(_boss_bar)
	_boss_panel.visible = false
	return _boss_panel

## Shows the boss health bar while a boss is alive (empty name hides it).
func set_boss(boss_name: String, hp: float, max_hp: float) -> void:
	_boss_panel.visible = boss_name != ""
	if boss_name == "":
		return
	_boss_name.text = "%s   ·   %d / %d" % [boss_name, ceili(hp), ceili(max_hp)]
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp

func _build_stats() -> Control:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiStyle.apply(p, UiStyle.panel(false, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_lbl_lives = _stat(h, Color(0.96, 0.36, 0.34), "Lives")
	_lbl_gold = _stat(h, UiStyle.ACCENT, "Gold")
	var wave := PanelContainer.new()
	UiStyle.apply(wave, UiStyle.pill())
	wave.tooltip_text = "Current wave and its progress"
	h.add_child(wave)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 3)
	wave.add_child(wv)
	_lbl_wave = UiStyle.label("", 20, UiStyle.TEXT, true)
	wv.add_child(_lbl_wave)
	_wave_bar = UiStyle.progress_bar(Color(0.56, 0.79, 0.98), 4)
	_wave_bar.max_value = 1.0
	_wave_bar.custom_minimum_size = Vector2(130, 4)
	_wave_bar.visible = false
	wv.add_child(_wave_bar)
	return p

## Colored-dot pill: "● 20  Lives".
func _stat(parent: Control, color: Color, caption: String) -> Label:
	var pill := PanelContainer.new()
	UiStyle.apply(pill, UiStyle.pill())
	pill.tooltip_text = caption
	parent.add_child(pill)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	pill.add_child(h)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply(dot, UiStyle.sb(color, 7, 0))
	h.add_child(dot)
	var value := UiStyle.label("", 22, color.lightened(0.3), true)
	h.add_child(value)
	var cap := UiStyle.label(caption, 14, UiStyle.MUTED)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cap)
	return value

func _build_controls() -> Control:
	var p := PanelContainer.new()
	UiStyle.apply(p, UiStyle.panel(false, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	for m in [1.0, 2.0, 3.0]:
		var b := UiStyle.button("%dx" % int(m), Vector2(54, 42))
		b.toggle_mode = true
		b.tooltip_text = "Game speed (F cycles)"
		b.pressed.connect(func(): speed_pressed.emit(m))
		_speed_buttons[m] = b
		h.add_child(b)
	var sep := VSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	h.add_child(sep)
	var help := UiStyle.button("?", Vector2(42, 42))
	help.tooltip_text = "Controls (H)"
	help.pressed.connect(func(): help_pressed.emit())
	h.add_child(help)
	var pause := UiStyle.button("Pause", Vector2(84, 42))
	pause.tooltip_text = "Pause (Esc / P)"
	pause.pressed.connect(func(): pause_pressed.emit())
	h.add_child(pause)
	return p

## Compact portrait tiles: icon on top, name and cost below.
func _build_build_bar() -> Control:
	var p := PanelContainer.new()
	UiStyle.apply(p, UiStyle.panel(false, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var i := 1
	for id in Defs.TOWER_ORDER:
		var d: Dictionary = Defs.TOWERS[id]
		var b := UiStyle.button("%s\n%dg  ·  %d" % [d["name"], Defs.build_cost(id), i], Vector2(124, 112))
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 56)
		b.tooltip_text = _tower_tooltip(id)
		b.pressed.connect(func(): build_selected.emit(id))
		_tower_buttons[id] = b
		h.add_child(b)
		i += 1
	return p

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

func _build_next_wave() -> Control:
	var p := PanelContainer.new()
	UiStyle.apply(p, UiStyle.panel())
	p.custom_minimum_size = Vector2(320, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_next_caption = UiStyle.caption("Next wave")
	v.add_child(_next_caption)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 6)
	v.add_child(_chips)
	_next_btn = UiStyle.primary(UiStyle.button("Start Wave 1  [Space]", Vector2(0, 54)))
	_next_btn.add_theme_font_size_override("font_size", 18)
	_next_btn.pressed.connect(func(): next_wave_pressed.emit())
	v.add_child(_next_btn)
	_break_bar = UiStyle.progress_bar(UiStyle.ACCENT, 4)
	_break_bar.max_value = 1.0
	_break_bar.tooltip_text = "Time until the next wave starts on its own"
	_break_bar.visible = false
	v.add_child(_break_bar)
	return p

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

# ---------------------------------------------------------------- overlays

func _overlay() -> Array:
	var o := ColorRect.new()
	o.color = Color(0.02, 0.04, 0.08, 0.45)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	var sb := UiStyle.panel(true, 36)
	sb.set_corner_radius_all(24)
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
	if size >= 40:
		l.add_theme_font_override("font", UiStyle.bold())
	parent.add_child(l)
	return l

func _build_menu() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_title(v, "LOWPOLY BASTION", 64, UiStyle.ACCENT)
	# Page 1: campaign map select (three biome columns).
	_page_campaign = VBoxContainer.new()
	_page_campaign.add_theme_constant_override("separation", 14)
	v.add_child(_page_campaign)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 16)
	_page_campaign.add_child(head)
	head.add_child(UiStyle.label("Campaign", 22, UiStyle.MUTED, true))
	_campaign_stars = UiStyle.label("", 22, UiStyle.ACCENT, true)
	head.add_child(_campaign_stars)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_page_campaign.add_child(cols)
	var index := 0
	for biome in Campaign.BIOME_ORDER:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		cols.add_child(col)
		col.add_child(UiStyle.caption(Campaign.BIOME_NAMES[biome]))
		for lvl in Campaign.LEVELS:
			if lvl["biome"] != biome:
				continue
			var b := UiStyle.button(lvl["name"], Vector2(290, 74))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 17)
			var i := index
			b.pressed.connect(func(): _choose_level(i))
			col.add_child(b)
			_level_buttons.append(b)
			index += 1
	_ability_info = UiStyle.label("", 15, UiStyle.MUTED)
	_ability_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_campaign.add_child(_ability_info)
	var vol_box := CenterContainer.new()
	_page_campaign.add_child(vol_box)
	_volume_rows(vol_box)
	_title(_page_campaign, "Press H in game for controls", 15, Color(0.65, 0.7, 0.78))
	# Page 2: difficulty for the chosen map.
	_page_difficulty = VBoxContainer.new()
	_page_difficulty.add_theme_constant_override("separation", 14)
	v.add_child(_page_difficulty)
	_diff_title = _title(_page_difficulty, "", 30, UiStyle.TEXT)
	_diff_title.add_theme_font_override("font", UiStyle.bold())
	_diff_sub = _title(_page_difficulty, "", 17, UiStyle.MUTED)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_page_difficulty.add_child(h)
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
	var back := UiStyle.button("←  Back to maps", Vector2(240, 48))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): _show_page(true))
	_page_difficulty.add_child(back)
	_page_difficulty.visible = false
	return r[0]

func _choose_level(index: int) -> void:
	var info: Dictionary = _menu_levels[index]
	_diff_title.text = info["name"]
	var boss := ""
	if info["boss"] != "":
		boss = "   ·   Boss: %s" % Defs.ENEMIES[info["boss"]]["name"]
	_diff_sub.text = "%s   ·   %d waves%s" % [Campaign.BIOME_NAMES[info["biome"]], info["waves"], boss]
	for id in _menu_best:
		var st := int(info["per_difficulty"].get(id, 0))
		_menu_best[id].text = _stars_text(st) if st > 0 else "not cleared"
	_show_page(false)
	level_chosen.emit(index)

func _show_page(campaign: bool) -> void:
	_page_campaign.visible = campaign
	_page_difficulty.visible = not campaign

func _build_pause() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_title(v, "Paused", 48)
	_volume_rows(v)
	for pair in [["Resume", resume_pressed], ["Restart", restart_pressed], ["Give up", give_up_pressed], ["Main Menu", menu_pressed]]:
		var b := UiStyle.button(pair[0], Vector2(280, 56))
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		v.add_child(b)
	return r[0]

func _build_end() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_end_title = _title(v, "", 60)
	var stars := HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", 8)
	v.add_child(stars)
	for i in 3:
		var star := _title(stars, "★", 60, UiStyle.ACCENT)
		star.custom_minimum_size = Vector2(56, 68)
		_end_star_labels.append(star)
	_end_stats = _title(v, "", 20, Color(0.8, 0.85, 0.9))
	_end_chart = VBoxContainer.new()
	_end_chart.add_theme_constant_override("separation", 6)
	v.add_child(_end_chart)
	_end_next = UiStyle.primary(UiStyle.button("Next map  →", Vector2(280, 56)))
	_end_next.pressed.connect(func(): next_level_pressed.emit())
	v.add_child(_end_next)
	for pair in [["Play Again", restart_pressed], ["Main Menu", menu_pressed]]:
		var b := UiStyle.button(pair[0], Vector2(280, 56))
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		v.add_child(b)
	return r[0]

const CONTROLS := [
	["Build", "1–6 or click a card, then click a tile  ·  Shift-click keeps building"],
	["Cancel", "Right-click or Esc"],
	["Tower", "Click to select  ·  U upgrade  ·  X sell  ·  T targeting"],
	["Waves", "Space starts the next wave (early = bonus gold)"],
	["Abilities", "7 Meteor Strike  ·  8 Time Freeze  ·  9 Barricade (unlocked with campaign stars)"],
	["Speed", "F cycles 1× / 2× / 3×  ·  P or Esc pauses"],
	["Camera", "WASD / arrows pan  ·  Q/E or right-drag rotate  ·  wheel / pinch zoom"],
	["", "Middle-drag pan  ·  C centers on the selected tower  ·  Home resets the view"],
	["Inspect", "Hover an enemy to see its health, traits and status"],
]

func _build_help() -> Control:
	var r := _overlay()
	var v: VBoxContainer = r[1]
	_title(v, "Controls", 44, UiStyle.ACCENT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for row in CONTROLS:
		var k := _title(grid, row[0], 18, UiStyle.ACCENT)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var d := _title(grid, row[1], 18)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var close := UiStyle.button("Back to game", Vector2(280, 56))
	close.pressed.connect(func(): resume_pressed.emit())
	v.add_child(close)
	return r[0]

func _build_danger() -> ColorRect:
	var c := ColorRect.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.0, max(d.x, d.y));
	COLOR = vec4(0.9, 0.1, 0.08, edge * 0.55);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	c.material = mat
	c.modulate.a = 0.0
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func _apply_portraits() -> void:
	for id in _tower_buttons:
		_tower_buttons[id].icon = portraits.tower(id)
	# Chips built before the portraits existed fell back to text; rebuild them.
	set_next_wave(_next_state[0], _next_state[1], _next_state[2])

func _stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

# ---------------------------------------------------------------- theme
