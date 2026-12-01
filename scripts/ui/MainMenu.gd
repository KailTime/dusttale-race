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

const OPTIONS = [
	{ "label": "Play (1vs1)",     "id": "play",         "enabled": true  },
	{ "label": "Test (Offline)",  "id": "test",         "enabled": true  },
	{ "label": "Достижения",      "id": "achievements", "enabled": true  },
	{ "label": "Settings",        "id": "settings",     "enabled": false },
	{ "label": "Credits",         "id": "credits",      "enabled": false },
	{ "label": "Exit",            "id": "exit",         "enabled": true  },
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
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_build_ui()
	_build_popups_and_achievements_ui()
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
	_add_label("an Undertale fan game", 14, C_DIM, Vector2(200, 122))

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
	_add_label("Z: Select    X: Back", 13, C_DIM, Vector2(200, 470))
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

func _show_achievements_list() -> void:
	is_achievements_open = true
	if soul_node: soul_node.visible = false

	for child in achievements_overlay.get_children():
		child.queue_free()

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)

	var header = Label.new()
	header.text = "★ СПИСОК ДОСТИЖЕНИЙ ★"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1))
	header.add_theme_font_size_override("font_size", 24)
	if font: header.add_theme_font_override("font", font)
	vbox.add_child(header)

	var achs = GameManager.achievements
	for key in achs.keys():
		var ach = achs[key]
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
		title.text = (ach["title"] if ach["unlocked"] else "???") + (" [ВЫПОЛНЕНО]" if ach["unlocked"] else " [ЗАКРЫТО]")
		title.add_theme_color_override("font_color", Color(1, 1, 1, 1) if ach["unlocked"] else C_DIM)
		title.add_theme_font_size_override("font_size", 18)
		if font: title.add_theme_font_override("font", font)
		text_vbox.add_child(title)

		var desc = Label.new()
		desc.text = ach["desc"] if ach["unlocked"] else "???"
		desc.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1) if ach["unlocked"] else Color(0.35, 0.35, 0.35, 1))
		desc.add_theme_font_size_override("font_size", 14)
		if font: desc.add_theme_font_override("font", font)
		text_vbox.add_child(desc)

		item_hbox.add_child(text_vbox)
		vbox.add_child(item_hbox)

	var close_hint = Label.new()
	close_hint.text = "\n[ Нажмите X или ESC чтобы закрыть ]"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_hint.add_theme_color_override("font_color", C_DIM)
	close_hint.add_theme_font_size_override("font_size", 14)
	if font: close_hint.add_theme_font_override("font", font)
	vbox.add_child(close_hint)

	achievements_overlay.add_child(vbox)
	achievements_overlay.visible = true

func _close_achievements_list() -> void:
	is_achievements_open = false
	achievements_overlay.visible = false
	if soul_node: soul_node.visible = true

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if is_achievements_open:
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
