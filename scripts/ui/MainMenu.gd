# MainMenu.gd — root node must be Control type
extends Control

const FONT_PATH = "res://fonts/DeterminationMono.otf"
const C_BG     = Color(0.0,  0.0,  0.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.45, 0.45, 0.45)

const BACKGROUNDS: Array[String] = [
	"res://sprites/backgrounds/1.png",
]

# Labels are keys of localization/ui.csv: Godot translates them by the chosen language.
const OPTIONS = [
	{ "label": "MENU_PLAY",         "id": "play",         "enabled": true },
	{ "label": "MENU_TEST",         "id": "test",         "enabled": true },
	{ "label": "MENU_ACHIEVEMENTS", "id": "achievements", "enabled": true },
	{ "label": "MENU_SETTINGS",     "id": "settings",     "enabled": true },
	{ "label": "MENU_CREDITS",      "id": "credits",      "enabled": true },
	{ "label": "MENU_EXIT",         "id": "exit",         "enabled": true },
]

var cursor:        int      = 0
var font:          FontFile = null
var option_labels: Array    = []
var soul_node:     Control  = null

# Achievements Overlay
var achievements_overlay: PanelContainer
var is_achievements_open: bool = false

func _ready() -> void:
	anchor_right  = 1.0
	anchor_bottom = 1.0

	# Back from the Jamal fight (or never in it): secret off, Sans gets his slot back.
	GameManager.end_jamal_battle()
	GameManager.sans_known_rooms.clear()   # a new run: Sans does not know the Ruins yet
	GameManager.flowey_choice = ""         # ...and Flowey has not met the Human
	GameManager.intro = GameManager.INTRO_START.duplicate()   # ...and nobody has called Toriel
	GameManager.reset_round_story()                            # ...and Toriel is not home yet
	GameManager.sans_path = ""                                 # ...and Sans has not broken down
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_build_ui()
	_build_popups_and_achievements_ui()
	_build_settings()
	_build_credits()
	_find_first_enabled()
	_refresh_cursor()

func _build_ui() -> void:
	var screen = get_viewport().get_visible_rect().size

	# Background
	var valid_bgs = BACKGROUNDS.filter(func(p): return ResourceLoader.exists(p))
	if valid_bgs.size() > 0:
		var bg = TextureRect.new()
		bg.position = Vector2.ZERO
		bg.size = screen
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.texture = load(valid_bgs.pick_random())
		add_child(bg)

		var overlay = ColorRect.new()
		overlay.position = Vector2.ZERO
		overlay.size = screen
		overlay.color = Color(0, 0, 0, 0.5)
		add_child(overlay)
	else:
		var black = ColorRect.new()
		black.position = Vector2.ZERO
		black.size = screen
		black.color = C_BG
		add_child(black)

	# Title
	_add_label("DUSTTALE RACE", 38, C_WHITE, Vector2(140, 70))
	_add_label("MENU_SUBTITLE", 14, C_DIM, Vector2(200, 122))

	var div = ColorRect.new()
	div.color = C_DIM
	div.size  = Vector2(400, 1)
	div.position = Vector2(140, 148)
	add_child(div)

	# Options
	var start_y = 175.0
	for i in OPTIONS.size():
		var opt   = OPTIONS[i]
		var color = C_WHITE if opt["enabled"] else C_DIM
		var lbl   = _add_label(opt["label"], 22, color, Vector2(220, start_y + i * 44))
		option_labels.append(lbl)

	# Soul cursor
	soul_node = SoulCursor.make("human", 20)
	add_child(soul_node)

	# Hints
	_add_label("MENU_HINT", 13, C_DIM, Vector2(200, 470))
	_add_label("v0.1 — prototype", 12, C_DIM, Vector2(520, 500))

func _build_popups_and_achievements_ui() -> void:
	# Full Achievements List Overlay
	achievements_overlay = PanelContainer.new()
	achievements_overlay.visible = false
	var ov_style = StyleBoxFlat.new()
	ov_style.bg_color = Color(0, 0, 0, 0.95)
	ov_style.border_color = Color(1, 1, 1, 1)
	ov_style.set_border_width_all(4)
	ov_style.set_corner_radius_all(8)
	ov_style.content_margin_left = 24
	ov_style.content_margin_right = 24
	ov_style.content_margin_top = 20
	ov_style.content_margin_bottom = 20
	achievements_overlay.add_theme_stylebox_override("panel", ov_style)
	achievements_overlay.position = Vector2(220, 80)
	achievements_overlay.size = Vector2(712, 480)
	add_child(achievements_overlay)

var _ach_scroll: ScrollContainer

func _show_achievements_list() -> void:
	is_achievements_open = true
	if soul_node: soul_node.visible = false

	for child in achievements_overlay.get_children():
		child.queue_free()

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	var header = Label.new()
	var achs = GameManager.achievements
	var got := 0
	for key in achs.keys():
		if achs[key]["unlocked"]:
			got += 1
	header.text = "★ ДОСТИЖЕНИЯ  %d / %d ★" % [got, achs.size()]
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1))
	header.add_theme_font_size_override("font_size", 24)
	if font: header.add_theme_font_override("font", font)
	outer.add_child(header)

	_ach_scroll = ScrollContainer.new()
	_ach_scroll.custom_minimum_size = Vector2(660, 360)
	_ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_ach_scroll)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_ach_scroll.add_child(vbox)

	for group in [["game", "— ИГРА —"], ["jamal", "— СЕКРЕТ —"]]:
		var gl = Label.new()
		gl.text = group[1]
		gl.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 0.8))
		gl.add_theme_font_size_override("font_size", 16)
		if font: gl.add_theme_font_override("font", font)
		vbox.add_child(gl)
		for key in achs.keys():
			var ach = achs[key]
			if ach.get("group", "game") != group[0]:
				continue
			var secret: bool = group[0] == "jamal" and not ach["unlocked"]
			var item_hbox = HBoxContainer.new()
			# The game's pixel soul instead of an emoji: red when unlocked, dark grey when locked.
			var icon = SoulCursor.make_small("human", 20)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not ach["unlocked"]:
				icon.modulate = Color(0.3, 0.3, 0.3)
			item_hbox.add_child(icon)
			var gap = Control.new()
			gap.custom_minimum_size = Vector2(10, 0)
			item_hbox.add_child(gap)
			var text_vbox = VBoxContainer.new()
			var title = Label.new()
			title.text = "???" if secret else ach["title"]
			title.add_theme_color_override("font_color", Color(1, 1, 1, 1) if ach["unlocked"] else C_DIM)
			title.add_theme_font_size_override("font_size", 18)
			if font: title.add_theme_font_override("font", font)
			text_vbox.add_child(title)
			var desc = Label.new()
			desc.text = "???" if secret else ach["desc"]
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.custom_minimum_size = Vector2(580, 0)
			desc.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1) if ach["unlocked"] else Color(0.4, 0.4, 0.4, 1))
			desc.add_theme_font_size_override("font_size", 14)
			if font: desc.add_theme_font_override("font", font)
			text_vbox.add_child(desc)
			item_hbox.add_child(text_vbox)
			vbox.add_child(item_hbox)

	var close_hint = Label.new()
	close_hint.text = "↑ ↓ листать    X — закрыть"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_hint.add_theme_color_override("font_color", C_DIM)
	close_hint.add_theme_font_size_override("font_size", 14)
	if font: close_hint.add_theme_font_override("font", font)
	outer.add_child(close_hint)

	achievements_overlay.add_child(outer)
	achievements_overlay.visible = true

func _close_achievements_list() -> void:
	is_achievements_open = false
	achievements_overlay.visible = false
	if soul_node: soul_node.visible = true

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if _settings_open:
		_settings_input(event)
		get_viewport().set_input_as_handled()
		return
	if _credits_open:
		_credits_input(event)
		get_viewport().set_input_as_handled()
		return

	if is_achievements_open:
		if is_instance_valid(_ach_scroll) and (event.is_action("ui_down") or event.keycode in [KEY_DOWN, KEY_S]):
			_ach_scroll.scroll_vertical += 40
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(_ach_scroll) and (event.is_action("ui_up") or event.keycode in [KEY_UP, KEY_W]):
			_ach_scroll.scroll_vertical -= 40
			get_viewport().set_input_as_handled()
			return
		if event.is_action("ui_cancel") or event.keycode == KEY_X or event.keycode == KEY_ESCAPE or event.keycode == KEY_Z:
			_close_achievements_list()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R and (Input.is_key_pressed(KEY_ALT) or event.alt_pressed or Input.is_key_pressed(KEY_SHIFT) or event.shift_pressed):
			# Secret shortcut to reset achievements for export testing (Shift+R / Alt+R)
			GameManager.reset_achievements()
			_show_achievements_list() # refresh UI
			get_viewport().set_input_as_handled()
		return

	if _check_secret_code(event):
		get_viewport().set_input_as_handled()
		return

	if event.is_action("ui_down") or event.keycode == KEY_DOWN or event.keycode == KEY_S:
		_move_cursor(1)
	elif event.is_action("ui_up") or event.keycode == KEY_UP or event.keycode == KEY_W:
		_move_cursor(-1)
	elif event.is_action("interact") or event.keycode == KEY_Z:
		_confirm()

# ── Secret: type G A Y (physical keys, any layout) → host a game where the
# second player is Jamal instead of Sans. ──
const SECRET_CODE := [KEY_G, KEY_A, KEY_Y]
const SECRET_SOUND := "res://sounds/sfx/bottle_smash.mp3"
var _code_pos := 0
var _secret_started := false

func _check_secret_code(event: InputEventKey) -> bool:
	if _secret_started:
		return true
	var key: Key = event.physical_keycode
	if key == SECRET_CODE[_code_pos]:
		_code_pos += 1
		if _code_pos == SECRET_CODE.size():
			_unlock_jamal()
		return true
	_code_pos = 1 if key == SECRET_CODE[0] else 0
	return false

func _unlock_jamal() -> void:
	_secret_started = true
	GameManager.secret_jamal = true
	var msg = _add_label("* Джамал хочет поиграть.", 26, Color(1.0, 0.25, 0.25), Vector2(0, 0))
	msg.position = Vector2((get_viewport().get_visible_rect().size.x - msg.get_minimum_size().x) / 2.0, 560)
	if ResourceLoader.exists(SECRET_SOUND):
		var snd = AudioStreamPlayer.new()
		snd.stream = load(SECRET_SOUND)
		add_child(snd)
		snd.play()
	await get_tree().create_timer(1.4).timeout
	GameManager.is_multiplayer = true
	get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")

func _move_cursor(dir: int) -> void:
	var tries = 0
	while tries < OPTIONS.size():
		cursor = (cursor + dir + OPTIONS.size()) % OPTIONS.size()
		if OPTIONS[cursor]["enabled"]: break
		tries += 1
	_refresh_cursor()

func _find_first_enabled() -> void:
	for i in OPTIONS.size():
		if OPTIONS[i]["enabled"]:
			cursor = i
			return

func _confirm() -> void:
	match OPTIONS[cursor]["id"]:
		"play":
			GameManager.is_multiplayer = true
			get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")
		"test": 
			GameManager.is_multiplayer = false
			get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")
		"achievements":
			_show_achievements_list()
		"settings":
			_open_settings()
		"credits":
			_open_credits()
		"exit": get_tree().quit()

func _refresh_cursor() -> void:
	for i in option_labels.size():
		var lbl: Label = option_labels[i]
		lbl.add_theme_color_override("font_color",
			C_YELLOW if i == cursor else (C_WHITE if OPTIONS[i]["enabled"] else C_DIM))
	if soul_node and cursor < option_labels.size():
		var sel: Label = option_labels[cursor]
		soul_node.position = Vector2(sel.position.x - 30, sel.position.y + 2)

func _add_label(text: String, size: int, color: Color, pos: Vector2) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font: lbl.add_theme_font_override("font", font)
	add_child(lbl)
	return lbl


# ════════════════════════════════════════
#  SETTINGS
# ════════════════════════════════════════
const SET_ROWS := ["SET_LANGUAGE", "SET_TUTORIAL", "SET_BACK"]
const SET_NOTES := ["SET_NOTE_LANGUAGE", "SET_NOTE_TUTORIAL", ""]
var _settings_root: Control
var _settings_open := false
var _set_cursor := 0
var _set_names: Array[Label] = []
var _set_values: Array[Label] = []
var _set_note: Label
var _set_soul: Control


func _build_settings() -> void:
	_settings_root = _overlay()
	_center(_label_in(_settings_root, "SET_TITLE", 30, C_WHITE, Vector2(0, 110)))
	for i in SET_ROWS.size():
		_set_names.append(_label_in(_settings_root, SET_ROWS[i], 24, C_WHITE, Vector2(330, 200 + i * 52)))
		_set_values.append(_label_in(_settings_root, "", 24, C_WHITE, Vector2(600, 200 + i * 52)))
	_set_note = _label_in(_settings_root, "", 15, C_DIM, Vector2(330, 375))
	_set_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_note.size = Vector2(520, 70)
	_center(_label_in(_settings_root, "SET_HINT", 13, C_DIM, Vector2(0, 500)))
	_set_soul = SoulCursor.make("human", 18)
	_settings_root.add_child(_set_soul)


func _open_settings() -> void:
	_settings_open = true
	_set_cursor = 0
	_settings_root.visible = true
	_refresh_settings()


func _refresh_settings() -> void:
	var skip: bool = GameManager.settings.get("skip_tutorial", false)
	_set_values[0].text = "< %s >" % tr("SET_LANG_NAME")
	_set_values[1].text = "< %s >" % tr("SET_TUTORIAL_SKIP" if skip else "SET_TUTORIAL_ON")
	_set_values[2].text = ""
	for i in SET_ROWS.size():
		var col := C_YELLOW if i == _set_cursor else C_WHITE
		_set_names[i].add_theme_color_override("font_color", col)
		_set_values[i].add_theme_color_override("font_color", col)
	_set_note.text = SET_NOTES[_set_cursor]
	var sel := _set_names[_set_cursor]
	_set_soul.position = Vector2(sel.position.x - 30, sel.position.y + 4)


func _settings_input(event: InputEventKey) -> void:
	var cancel := event.is_action("ui_cancel") or event.keycode in [KEY_X, KEY_ESCAPE]
	var confirm := event.is_action("interact") or event.keycode == KEY_Z
	if cancel or (confirm and _set_cursor == 2):
		_settings_open = false
		_settings_root.visible = false
		return
	var left := event.is_action("ui_left") or event.keycode in [KEY_LEFT, KEY_A]
	var right := event.is_action("ui_right") or event.keycode in [KEY_RIGHT, KEY_D]
	if event.is_action("ui_down") or event.keycode in [KEY_DOWN, KEY_S]:
		_set_cursor = (_set_cursor + 1) % SET_ROWS.size()
	elif event.is_action("ui_up") or event.keycode in [KEY_UP, KEY_W]:
		_set_cursor = (_set_cursor - 1 + SET_ROWS.size()) % SET_ROWS.size()
	elif confirm or left or right:
		match _set_cursor:
			0:
				var langs: Array = GameManager.LANGUAGES
				var dir := -1 if left else 1
				var i := langs.find(GameManager.settings["language"])
				GameManager.set_setting("language", langs[(i + dir + langs.size()) % langs.size()])
			1:
				GameManager.set_setting("skip_tutorial", not GameManager.settings.get("skip_tutorial", false))
	_refresh_settings()


# ════════════════════════════════════════
#  CREDITS — they scroll up by themselves; ↑ ↓ to scroll, X to close
# ════════════════════════════════════════
# [kind, text]: "title" / "h" header / "t" line / "s" small print / "gap".
# Texts in CAPS_WITH_UNDERSCORES are keys of localization/ui.csv; the rest is shown as is.
const CREDITS := [
	["title", "CR_TITLE"], ["t", "CR_TAGLINE"], ["gap", ""],
	["h", "CR_GAME"], ["t", "Kail"], ["s", "CR_GAME_BY"], ["gap", ""],
	["h", "CR_UNDERTALE"], ["t", "Toby Fox"], ["s", "CR_UNDERTALE_TEXT"], ["gap", ""],
	["h", "CR_SPRITES"], ["t", "UNDERTALE Organized Sprite Archive"], ["t", "The Spriters Resource"], ["gap", ""],
	["h", "CR_INSPIRED"], ["t", "Dusttale AU"], ["gap", ""],
	["h", "CR_FONT"], ["t", "Determination Mono"], ["gap", ""],
	["h", "CR_MUSIC"], ["t", "CR_MUSIC_SUNO"], ["gap", ""],
	["h", "CR_ENGINE"], ["t", "Godot Engine — godotengine.org"],
	["s", "This game uses Godot Engine, available under the following license:"],
	["s", "Copyright (c) 2014-present Godot Engine contributors. Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur."],
	["s", "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:"],
	["s", "The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software."],
	["s", "THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."],
	["s", "Portions of this software are copyright © The FreeType Project (www.freetype.org). All rights reserved."],
	["s", "ENet — Copyright (c) 2002-2020 Lee Salzman."],
	["gap", ""],
	["h", "CR_THANKS"], ["t", "CR_THANKS_TEXT"], ["gap", ""], ["t", "CR_THANKS_YOU"],
]
const CREDITS_SPEED := 32.0          # px per second
const CREDITS_VIEW := Rect2(176, 40, 800, 540)
var _credits_root: Control
var _credits_box: VBoxContainer
var _credits_open := false
var _credits_y := 0.0


func _build_credits() -> void:
	_credits_root = _overlay()
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = CREDITS_VIEW.position
	clip.size = CREDITS_VIEW.size
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_root.add_child(clip)
	_credits_box = VBoxContainer.new()
	_credits_box.add_theme_constant_override("separation", 6)
	clip.add_child(_credits_box)
	for entry in CREDITS:
		var kind: String = entry[0]
		var l := Label.new()
		l.text = entry[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(CREDITS_VIEW.size.x, 0)
		var fsize := 20
		var col := C_WHITE
		match kind:
			"title":
				fsize = 40
			"h":
				fsize = 22
				col = C_YELLOW
			"s":
				fsize = 12
				col = C_DIM
			"gap":
				l.custom_minimum_size.y = 26
		l.add_theme_font_size_override("font_size", fsize)
		l.add_theme_color_override("font_color", col)
		if font:
			l.add_theme_font_override("font", font)
		_credits_box.add_child(l)
	_center(_label_in(_credits_root, "CR_HINT", 13, C_DIM, Vector2(0, 600)))


func _open_credits() -> void:
	_credits_open = true
	_credits_root.visible = true
	_credits_y = CREDITS_VIEW.size.y            # start just under the bottom edge


func _credits_input(event: InputEventKey) -> void:
	if event.is_action("ui_cancel") or event.keycode in [KEY_X, KEY_ESCAPE, KEY_Z]:
		_credits_open = false
		_credits_root.visible = false
	elif event.is_action("ui_down") or event.keycode in [KEY_DOWN, KEY_S]:
		_credits_y -= 60.0
	elif event.is_action("ui_up") or event.keycode in [KEY_UP, KEY_W]:
		_credits_y += 60.0


func _process(delta: float) -> void:
	if not _credits_open:
		return
	_credits_y -= CREDITS_SPEED * delta
	var h := _credits_box.get_combined_minimum_size().y
	if _credits_y < -h:
		_credits_y = CREDITS_VIEW.size.y        # round again
	_credits_y = minf(_credits_y, CREDITS_VIEW.size.y)
	_credits_box.position.y = _credits_y


# ── helpers for the two screens ──
func _overlay() -> Control:
	var root := Control.new()
	root.size = get_viewport().get_visible_rect().size
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.94)
	dim.size = root.size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	return root


func _label_in(parent: Control, text: String, fsize: int, color: Color, pos: Vector2) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	parent.add_child(lbl)
	return lbl


# Full-width label with centred text (stays centred when the language changes).
func _center(lbl: Label) -> void:
	lbl.position.x = 0
	lbl.size = Vector2(get_viewport().get_visible_rect().size.x, lbl.size.y)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
