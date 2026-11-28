extends ColorRect
## Main menu: mode tabs (Campaign / Endless / Labyrinth / Sandbox), map cards with minimap
## thumbnails grouped by biome, then a setup page (difficulty cards, challenge modifiers, Start).
## Talks to the HUD only through signals; data comes in via show_menu().

const Defs = preload("res://scripts/data/defs.gd")
const Campaign = preload("res://scripts/data/campaign.gd")
const Palette = preload("res://scripts/core/palette.gd")
const UiStyle = preload("res://scripts/ui/ui_style.gd")

## A map was picked (main shows it behind the menu).
signal map_previewed(level_id: String)
signal start_requested(mode: String, level_id: String, difficulty_id: String, challenges: Array)

const BIOME_ACCENTS := {"meadow": Color(0.55, 0.85, 0.4), "desert": Color(0.98, 0.7, 0.38), "frozen": Color(0.6, 0.85, 1.0)}
const DIFF_COLORS := {"casual": Color(0.45, 0.85, 0.55), "normal": Color(0.45, 0.7, 1.0),
	"hard": Color(1.0, 0.62, 0.3), "nightmare": Color(1.0, 0.36, 0.36)}

var _info := {}
var _mode := "campaign"
var _level_id := ""
var _difficulty := "normal"
var _challenges: Array = []
var _thumbs := {}

var _stars_badge: Label
var _tabs := {}
var _mode_desc: Label
var _maps_page: Control
var _setup_page: Control
var _maps_box: VBoxContainer
var _setup_thumb: TextureRect
var _setup_name: Label
var _setup_meta: Label
var _setup_best: Label
var _diff_cards := {}
var _diff_best := {}
var _chal_btns := {}
var _chal_box: Control
var _start_btn: Button
var _footer_abilities: Label
var sliders_parent: Control   ## the HUD adds its volume sliders here

func _ready() -> void:
	color = Color(0.02, 0.035, 0.06, 0.55)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var sb := UiStyle.panel(true, 32)
	sb.set_corner_radius_all(26)
	sb.bg_color = Color(0.05, 0.065, 0.095, 0.94)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(1180, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	v.add_child(_build_header())
	v.add_child(_build_tabs())
	_maps_page = _build_maps_page()
	v.add_child(_maps_page)
	_setup_page = _build_setup_page()
	v.add_child(_setup_page)
	v.add_child(HSeparator.new())
	v.add_child(_build_footer())

# ---------------------------------------------------------------- public

## info: {campaign: [map dicts], mazes: [map dicts], stars: int, max_stars: int}
## Map dict: id, name, biome, layout, waves, boss, unlocked, best, per_difficulty, endless, medals.
func show_menu(info: Dictionary) -> void:
	_info = info
	_stars_badge.text = "★  %d / %d" % [info["stars"], info["max_stars"]]
	var parts := []
	for id in Defs.ABILITY_ORDER:
		var a: Dictionary = Defs.ABILITIES[id]
		var need := int(a["unlock_stars"])
		parts.append("%s  %s" % [a["name"], "✓" if int(info["stars"]) >= need else "%d★" % need])
	_footer_abilities.text = "   ·   ".join(parts)
	_select_mode(_mode)
	visible = true

# ---------------------------------------------------------------- header, tabs, footer

func _build_header() -> Control:
	var h := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(titles)
	var t := UiStyle.label("LOWPOLY BASTION", 50, UiStyle.ACCENT, true)
	titles.add_child(t)
	titles.add_child(UiStyle.label("Build. Upgrade. Hold the line.", 17, UiStyle.MUTED))
	var badge := PanelContainer.new()
	var bs := UiStyle.pill(Color(UiStyle.ACCENT, 0.14))
	bs.content_margin_left = 18
	bs.content_margin_right = 18
	bs.content_margin_top = 8
	bs.content_margin_bottom = 8
	UiStyle.apply(badge, bs)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.tooltip_text = "Campaign stars (best per map). Stars unlock abilities."
	h.add_child(badge)
	_stars_badge = UiStyle.label("", 22, UiStyle.ACCENT, true)
	badge.add_child(_stars_badge)
	return h

func _build_tabs() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var bar := PanelContainer.new()
	UiStyle.apply(bar, UiStyle.sb(Color(1, 1, 1, 0.05), 14, 5))
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	bar.add_child(h)
	for id in Defs.MODE_ORDER:
		var b := UiStyle.button(Defs.MODES[id]["name"], Vector2(150, 42))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("normal", UiStyle.sb(Color(0, 0, 0, 0), 10, 6))
		b.add_theme_stylebox_override("hover", UiStyle.sb(Color(1, 1, 1, 0.06), 10, 6))
		b.add_theme_stylebox_override("pressed", UiStyle.sb(UiStyle.ACCENT, 10, 6))
		b.add_theme_stylebox_override("hover_pressed", UiStyle.sb(UiStyle.ACCENT.lightened(0.1), 10, 6))
		b.add_theme_font_override("font", UiStyle.bold())
		b.pressed.connect(func(): _select_mode(id))
		h.add_child(b)
		_tabs[id] = b
	_mode_desc = UiStyle.label("", 16, UiStyle.MUTED)
	v.add_child(_mode_desc)
	return v

func _build_footer() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	h.add_child(left)
	left.add_child(UiStyle.caption("Abilities"))
	_footer_abilities = UiStyle.label("", 15, UiStyle.TEXT)
	left.add_child(_footer_abilities)
	left.add_child(UiStyle.label("Press H in game for controls", 14, UiStyle.MUTED))
	sliders_parent = VBoxContainer.new()
	h.add_child(sliders_parent)
	return h

func _select_mode(id: String) -> void:
	_mode = id
	for m in _tabs:
		_tabs[m].set_pressed_no_signal(m == id)
	_mode_desc.text = Defs.MODES[id]["desc"]
	_fill_maps()
	_show_setup(false)

# ---------------------------------------------------------------- map cards

func _build_maps_page() -> Control:
	_maps_box = VBoxContainer.new()
	_maps_box.add_theme_constant_override("separation", 10)
	return _maps_box

func _fill_maps() -> void:
	for c in _maps_box.get_children():
		c.queue_free()
	if _info.is_empty():
		return
	if _mode == "maze":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_maps_box.add_child(row)
		for m in _info["mazes"]:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 8)
			col.add_child(_biome_header(m["biome"], ""))
			col.add_child(_map_card(m))
			row.add_child(col)
		return
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_maps_box.add_child(cols)
	for biome in Campaign.BIOME_ORDER:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		cols.add_child(col)
		var got := 0
		var count := 0
		for m in _info["campaign"]:
			if m["biome"] == biome:
				got += int(m["best"])
				count += 1
		col.add_child(_biome_header(biome, "★ %d / %d" % [got, count * 3] if _mode == "campaign" else ""))
		for m in _info["campaign"]:
			if m["biome"] == biome:
				col.add_child(_map_card(m))

func _biome_header(biome: String, right: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.apply(dot, UiStyle.sb(BIOME_ACCENTS[biome], 5, 0))
	h.add_child(dot)
	var l := UiStyle.caption(Campaign.BIOME_NAMES[biome])
	l.add_theme_color_override("font_color", BIOME_ACCENTS[biome])
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if right != "":
		h.add_child(UiStyle.label(right, 14, UiStyle.ACCENT, true))
	return h

func _map_card(m: Dictionary) -> Control:
	var unlocked: bool = m["unlocked"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(370, 104)
	b.disabled = not unlocked
	var accent: Color = BIOME_ACCENTS[m["biome"]]
	var current: bool = m["id"] == _level_id
	b.add_theme_stylebox_override("normal", _card_box(Color(0.12, 0.15, 0.2, 0.95), Color(accent, 0.55) if current else Color(1, 1, 1, 0.07)))
	b.add_theme_stylebox_override("hover", _card_box(Color(0.16, 0.2, 0.27, 0.98), Color(accent, 0.85)))
	b.add_theme_stylebox_override("pressed", _card_box(Color(0.18, 0.22, 0.3, 0.98), accent))
	b.add_theme_stylebox_override("disabled", _card_box(Color(0.08, 0.1, 0.13, 0.85), Color(1, 1, 1, 0.04)))
	b.pressed.connect(func():
		Audio.play("click")
		_choose_map(m))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	b.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_top = 8
	h.offset_right = -10
	h.offset_bottom = -8
	var thumb := TextureRect.new()
	thumb.texture = thumbnail(m)
	thumb.custom_minimum_size = Vector2(126, 88)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.modulate = Color(1, 1, 1, 1.0 if unlocked else 0.3)
	h.add_child(thumb)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var name_l := UiStyle.label(m["name"], 18, UiStyle.TEXT if unlocked else UiStyle.MUTED, true)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)
	if not unlocked:
		v.add_child(_passive(UiStyle.label("Locked · win the previous map", 14, UiStyle.MUTED)))
		return b
	var result := ""
	var result_color := UiStyle.ACCENT
	match _mode:
		"endless":
			var best := 0
			for d in m["endless"]:
				best = maxi(best, int(m["endless"][d]))
			result = "Best: wave %d" % best if best > 0 else "No record yet"
			result_color = UiStyle.ACCENT if best > 0 else UiStyle.MUTED
		"sandbox":
			result = "Free play"
			result_color = UiStyle.GOOD
		_:
			var stars := int(m["best"])
			result = "★".repeat(stars) + "☆".repeat(3 - stars)
			result_color = UiStyle.ACCENT if stars > 0 else Color(0.4, 0.43, 0.5)
	var r := _passive(UiStyle.label(result, 17 if _mode in ["campaign", "maze"] else 15, result_color, true))
	v.add_child(r)
	var meta := []
	if _mode == "endless":
		meta.append("Endless waves")
	elif _mode != "sandbox":
		meta.append("%d waves" % m["waves"])
		if m["boss"] != "":
			meta.append("Boss")
	var medals: Array = m["medals"]
	if not medals.is_empty() and _mode in ["campaign", "maze"]:
		meta.append("◆ %d/%d challenges" % [medals.size(), Defs.CHALLENGE_ORDER.size()])
	v.add_child(_passive(UiStyle.label("  ·  ".join(meta), 14, UiStyle.MUTED)))
	return b

func _passive(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _card_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := UiStyle.sb(bg, 14, 0)
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0.5 else 1)
	return s

## Top-down minimap of a layout, drawn as little tiles in the biome's colors (cached).
func thumbnail(m: Dictionary) -> Texture2D:
	if _thumbs.has(m["id"]):
		return _thumbs[m["id"]]
	var rows: Array = m["layout"]
	var biome := Palette.biome(m["biome"])
	var cell := 7
	var w := String(rows[0]).length()
	var h := rows.size()
	var img := Image.create(w * cell + 2, h * cell + 2, false, Image.FORMAT_RGBA8)
	img.fill(biome["dirt_dark"])
	for y in h:
		for x in w:
			var ch := String(rows[y])[x]
			var col: Color = biome["grass_a"]
			match ch:
				"P": col = biome["path"]
				"S": col = Color(0.85, 0.3, 0.3)
				"E": col = UiStyle.ACCENT
				"W": col = biome["water"]
				"H": col = biome["high"].lightened(0.08)
				"T": col = (biome["leaf"][0] as Color)
				"R": col = biome["rock"]
			var road := ch in ["P", "S", "E"]
			var gap := 0 if road else 1
			img.fill_rect(Rect2i(1 + x * cell, 1 + y * cell, cell - gap, cell - gap), col)
			if ch == "T":
				img.fill_rect(Rect2i(1 + x * cell, 1 + y * cell, cell - 1, cell - 1), biome["grass_a"])
				img.fill_rect(Rect2i(1 + x * cell + 1, 1 + y * cell + 1, cell - 3, cell - 3), (biome["leaf"][1] as Color))
	var tex := ImageTexture.create_from_image(img)
	_thumbs[m["id"]] = tex
	return tex

# ---------------------------------------------------------------- setup page

func _build_setup_page() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	# Left: the chosen map.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size = Vector2(360, 0)
	h.add_child(left)
	_setup_thumb = TextureRect.new()
	_setup_thumb.custom_minimum_size = Vector2(360, 252)
	_setup_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_setup_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_setup_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left.add_child(_setup_thumb)
	_setup_name = UiStyle.label("", 30, UiStyle.TEXT, true)
	left.add_child(_setup_name)
	_setup_meta = UiStyle.label("", 16, UiStyle.MUTED)
	_setup_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_setup_meta.custom_minimum_size = Vector2(360, 0)
	left.add_child(_setup_meta)
	_setup_best = UiStyle.label("", 16, UiStyle.ACCENT, true)
	left.add_child(_setup_best)
	var back := UiStyle.button("←  All maps", Vector2(160, 44))
	back.pressed.connect(func(): _show_setup(false))
	left.add_child(back)
	# Right: difficulty, challenges, start.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(UiStyle.caption("Difficulty"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	right.add_child(grid)
	for i in Defs.DIFFICULTY_ORDER.size():
		var id: String = Defs.DIFFICULTY_ORDER[i]
		grid.add_child(_difficulty_card(id, i))
	_chal_box = VBoxContainer.new()
	_chal_box.add_theme_constant_override("separation", 8)
	right.add_child(_chal_box)
	_chal_box.add_child(UiStyle.caption("Challenges  ·  optional, earn a medal per map"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_chal_box.add_child(flow)
	for id in Defs.CHALLENGE_ORDER:
		var c: Dictionary = Defs.CHALLENGES[id]
		var b := UiStyle.button(c["name"], Vector2(0, 38))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = c["desc"]
		var n := UiStyle.sb(Color(1, 1, 1, 0.05), 999, 8)
		n.content_margin_left = 16
		n.content_margin_right = 16
		n.border_color = Color(1, 1, 1, 0.12)
		n.set_border_width_all(1)
		var on := UiStyle.sb(Color(1.0, 0.45, 0.35, 0.9), 999, 8)
		on.content_margin_left = 16
		on.content_margin_right = 16
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", n)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		b.toggled.connect(func(pressed_on: bool):
			if pressed_on and not _challenges.has(id):
				_challenges.append(id)
			elif not pressed_on:
				_challenges.erase(id)
			_refresh_start())
		flow.add_child(b)
		_chal_btns[id] = b
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	_start_btn = UiStyle.primary(UiStyle.button("Start", Vector2(0, 58)))
	_start_btn.add_theme_font_size_override("font_size", 21)
	_start_btn.pressed.connect(func(): start_requested.emit(_mode, _level_id, _difficulty, _challenges.duplicate()))
	right.add_child(_start_btn)
	return h

func _difficulty_card(id: String, rank: int) -> Control:
	var d: Dictionary = Defs.DIFFICULTIES[id]
	var col: Color = DIFF_COLORS[id]
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(355, 104)
	b.add_theme_stylebox_override("normal", _card_box(Color(0.12, 0.15, 0.2, 0.95), Color(1, 1, 1, 0.07)))
	b.add_theme_stylebox_override("hover", _card_box(Color(0.16, 0.2, 0.27, 0.98), Color(col, 0.7)))
	b.add_theme_stylebox_override("pressed", _card_box(Color(col.darkened(0.72), 0.98), col))
	b.add_theme_stylebox_override("hover_pressed", _card_box(Color(col.darkened(0.68), 0.98), col))
	b.pressed.connect(func():
		Audio.play("click")
		_difficulty = id
		_refresh_difficulty())
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_top = 10
	v.offset_right = -14
	v.offset_bottom = -10
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var name_l := _passive(UiStyle.label(d["name"], 20, col, true))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	# Danger pips: one filled pip per step up in difficulty.
	var pips := HBoxContainer.new()
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.add_theme_constant_override("separation", 4)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pips)
	for i in 4:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.custom_minimum_size = Vector2(16, 6)
		UiStyle.apply(p, UiStyle.sb(col if i <= rank else Color(1, 1, 1, 0.1), 3, 0))
		pips.add_child(p)
	v.add_child(_passive(UiStyle.label("Enemy HP ×%.2f  ·  Gold ×%.2f  ·  %d %s" % [d["hp"], d["gold"], d["lives"],
		"life" if int(d["lives"]) == 1 else "lives"], 14, UiStyle.TEXT)))
	var desc := _passive(UiStyle.label(String(d["desc"]).replace("\n", " "), 14, UiStyle.MUTED))
	v.add_child(desc)
	var best := _passive(UiStyle.label("", 14, UiStyle.ACCENT, true))
	v.add_child(best)
	_diff_cards[id] = b
	_diff_best[id] = best
	return b

func _choose_map(m: Dictionary) -> void:
	_level_id = m["id"]
	map_previewed.emit(_level_id)
	if _mode == "sandbox":
		start_requested.emit("sandbox", _level_id, "normal", [])
		return
	_setup_thumb.texture = thumbnail(m)
	_setup_name.text = m["name"]
	var meta := [Campaign.BIOME_NAMES[m["biome"]]]
	if _mode == "endless":
		meta.append("Endless waves, a boss every 10th")
	else:
		meta.append("%d waves" % m["waves"])
		if m["boss"] != "":
			meta.append("Boss: %s" % Defs.ENEMIES[m["boss"]]["name"])
	if _mode == "maze":
		meta.append("Towers are walls")
	_setup_meta.text = "  ·  ".join(meta)
	var medals: Array = m["medals"]
	var names := []
	for id in medals:
		names.append(Defs.CHALLENGES[id]["name"])
	_setup_best.text = "Medals: " + ", ".join(names) if not names.is_empty() and _mode != "endless" else ""
	for id in _diff_best:
		if _mode == "endless":
			var w := int(m["endless"].get(id, 0))
			_diff_best[id].text = "Best: wave %d" % w if w > 0 else ""
		else:
			var st := int(m["per_difficulty"].get(id, 0))
			_diff_best[id].text = "★".repeat(st) + "☆".repeat(3 - st) if st > 0 else "Not cleared"
	_refresh_difficulty()
	_show_setup(true)

func _refresh_difficulty() -> void:
	for id in _diff_cards:
		_diff_cards[id].set_pressed_no_signal(id == _difficulty)
	_refresh_start()

func _refresh_start() -> void:
	var verb: String = {"campaign": "Start", "endless": "Start endless run", "maze": "Enter the Labyrinth"}.get(_mode, "Start")
	var extra := "" if _challenges.is_empty() else "  ·  %d challenge%s" % [_challenges.size(), "" if _challenges.size() == 1 else "s"]
	_start_btn.text = "%s  ·  %s%s" % [verb, Defs.DIFFICULTIES[_difficulty]["name"], extra]

func _show_setup(on: bool) -> void:
	_maps_page.visible = not on
	_setup_page.visible = on
	for id in _chal_btns:
		_chal_btns[id].set_pressed_no_signal(_challenges.has(id))
