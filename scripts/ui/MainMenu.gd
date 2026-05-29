# MainMenu.gd — Undertale-style main menu
# Attach to a CanvasLayer node in MainMenu.tscn
# This script builds the entire UI in code — no manual node setup needed.
extends Node

const FONT_PATH = "res://fonts/DeterminationMono.ttf"
const WORLD_SCENE = "res://scenes/world/World.tscn"

# ── Colors ──
const C_BG     = Color(0.0,  0.0,  0.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.45, 0.45, 0.45)
const C_HEART  = Color(1.0,  0.18, 0.18)

# ── Menu options ──
# "disabled" ones show dimmed cant be selected
const OPTIONS = [
	{ "label": "Play (1vs1)", "id": "play",     "enabled": true  },
	{ "label": "Settings",    "id": "settings", "enabled": false },
	{ "label": "Credits",     "id": "credits",  "enabled": false },
	{ "label": "Exit",        "id": "exit",     "enabled": true  },
]

var cursor:  int  = 0   # points to first enabled option
var font:    FontFile = null

# Node refs
var option_labels: Array = []
var heart_label:   Label         # the heart cursor


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	_build_ui()
	_find_first_enabled()
	_refresh_cursor()


# ════════════════════════════════════════════
#  BUILD UI IN CODE
# ════════════════════════════════════════════
func _build_ui() -> void:
	# Black background
	var bg = ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Title
	var title = _make_label("DUSTTALE RACE", 38, C_WHITE)
	title.position = Vector2(140, 80)
	add_child(title)

	# Subtitle
	var subtitle = _make_label("an Undertale fan game", 14, C_DIM)
	subtitle.position = Vector2(200, 132)
	add_child(subtitle)

	# Divider
	var div = ColorRect.new()
	div.color = C_DIM
	div.size = Vector2(400, 1)
	div.position = Vector2(140, 158)
	add_child(div)

	# Menu options
	var start_y = 200.0
	for i in OPTIONS.size():
		var opt = OPTIONS[i]
		var color = C_WHITE if opt["enabled"] else C_DIM
		var lbl = _make_label(opt["label"], 22, color)
		lbl.position = Vector2(200, start_y + i * 48)
		add_child(lbl)
		option_labels.append(lbl)

	# Heart cursor ❤
	heart_label = _make_label("❤", 20, C_HEART)
	add_child(heart_label)

	# Bottom hint
	var hint = _make_label("Z: Select    X: Back", 13, C_DIM)
	hint.position = Vector2(200, 420)
	add_child(hint)

	# Version
	var ver = _make_label("v0.1 — prototype", 12, C_DIM)
	ver.position = Vector2(520, 460)
	add_child(ver)


# ════════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if event.is_action("ui_down"):
		_move_cursor(1)
	elif event.is_action("ui_up"):
		_move_cursor(-1)
	elif event.is_action("interact"):   # Z
		_confirm()


func _move_cursor(dir: int) -> void:
	var tries = 0
	while tries < OPTIONS.size():
		cursor = (cursor + dir + OPTIONS.size()) % OPTIONS.size()
		if OPTIONS[cursor]["enabled"]:
			break
		tries += 1
	_refresh_cursor()


func _find_first_enabled() -> void:
	for i in OPTIONS.size():
		if OPTIONS[i]["enabled"]:
			cursor = i
			return


# ════════════════════════════════════════════
#  CONFIRM
# ════════════════════════════════════════════
func _confirm() -> void:
	var id = OPTIONS[cursor]["id"]
	match id:
		"play":
			_go_to_lobby()
		"exit":
			get_tree().quit()


func _go_to_lobby() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")


# ════════════════════════════════════════════
#  CURSOR REFRESH
# ════════════════════════════════════════════
func _refresh_cursor() -> void:
	for i in option_labels.size():
		var lbl: Label = option_labels[i]
		var opt = OPTIONS[i]
		if i == cursor:
			lbl.add_theme_color_override("font_color", C_YELLOW)
		else:
			lbl.add_theme_color_override("font_color", C_WHITE if opt["enabled"] else C_DIM)

	# Position heart to the left of selected option
	if cursor < option_labels.size():
		var selected: Label = option_labels[cursor]
		heart_label.position = Vector2(selected.position.x - 32, selected.position.y + 1)


# ════════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════════
func _make_label(text: String, size: int, color: Color) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl
