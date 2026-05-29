# Lobby.gd — Pre-game lobby: host or join, pick name
# Attach to root node of Lobby.tscn
# Flow: MainMenu → Lobby → (cutscene future) → World
extends Node

const FONT_PATH  = "res://fonts/DeterminationMono.ttf"
const WORLD_SCENE = "res://scenes/world/World.tscn"
const MENU_SCENE  = "res://scenes/ui/MainMenu.tscn"

const C_BG     = Color(0.0,  0.0,  0.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.45, 0.45, 0.45)
const C_HEART  = Color(1.0,  0.18, 0.18)
const C_BLUE   = Color(0.4,  0.7,  1.0)
const C_RED    = Color(1.0,  0.3,  0.3)

# ── Lobby state machine ──
enum State {
	PICK_MODE,       # Host or Join?
	ENTER_NAME,      # Type your name
	WAITING,         # Host waiting for player 2 (future networking)
	READY            # Both players ready → start
}

var state:       State  = State.PICK_MODE
var mode:        String = ""       # "host" or "join"
var player_name: String = ""
var cursor:      int    = 0

var font: FontFile = null

# Nodes
var all_nodes: Array = []   # track built nodes for clearing
var name_input: LineEdit     # for name entry


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_build_pick_mode()


# ════════════════════════════════════════════
#  SCREEN: Pick mode (Host / Join)
# ════════════════════════════════════════════
func _build_pick_mode() -> void:
	state = State.PICK_MODE
	cursor = 0
	_clear()

	_add_bg()
	_add_label("HOW DO YOU WANT TO PLAY?", 26, C_WHITE, Vector2(100, 80))
	_add_label("Host a game", 22, C_WHITE, Vector2(220, 180), "opt_0")
	_add_label("Join a game", 22, C_WHITE, Vector2(220, 228), "opt_1")
	_add_label("← Back to menu", 16, C_DIM, Vector2(220, 310), "opt_2")
	_add_heart()
	_refresh_pick_cursor()


func _refresh_pick_cursor() -> void:
	var positions = [Vector2(220, 180), Vector2(220, 228), Vector2(220, 310)]
	var labels    = ["opt_0", "opt_1", "opt_2"]
	for i in labels.size():
		var lbl = get_node_or_null(labels[i])
		if lbl:
			lbl.add_theme_color_override("font_color", C_YELLOW if i == cursor else C_WHITE)
	if cursor < positions.size():
		_move_heart(positions[cursor])


# ════════════════════════════════════════════
#  SCREEN: Enter name
# ════════════════════════════════════════════
func _build_enter_name() -> void:
	state = State.ENTER_NAME
	_clear()

	var role = "THE HUMAN" if mode == "host" else "SANS"
	var color = C_RED if mode == "host" else C_BLUE

	_add_bg()
	_add_label("You will play as:", 18, C_DIM, Vector2(180, 70))
	_add_label(role, 32, color, Vector2(200, 100))
	_add_label("Enter your name:", 20, C_WHITE, Vector2(180, 180))

	# LineEdit for name input
	name_input = LineEdit.new()
	name_input.name = "NameInput"
	name_input.placeholder_text = "Your name..."
	name_input.max_length = 12
	name_input.position = Vector2(180, 220)
	name_input.size = Vector2(280, 40)
	name_input.add_theme_font_size_override("font_size", 20)
	if font:
		name_input.add_theme_font_override("font", font)
	add_child(name_input)
	all_nodes.append(name_input)
	name_input.grab_focus()

	_add_label("Z / Enter: Confirm    X: Back", 14, C_DIM, Vector2(160, 300))

	# For now: skip networking, just go straight to world
	if mode == "host":
		_add_label("(Multiplayer coming soon — starting solo)", 13, C_DIM, Vector2(120, 360))


# ════════════════════════════════════════════
#  SCREEN: Ready / waiting
# ════════════════════════════════════════════
func _build_ready() -> void:
	state = State.READY
	_clear()
	_add_bg()

	var role  = "THE HUMAN" if mode == "host" else "SANS"
	var color = C_RED if mode == "host" else C_BLUE

	_add_label("Welcome,", 20, C_DIM, Vector2(200, 100))
	_add_label(player_name, 36, C_YELLOW, Vector2(200, 130))
	_add_label("Role: " + role, 22, color, Vector2(200, 190))
	_add_label("Press Z to begin!", 22, C_WHITE, Vector2(200, 280))
	_add_label("(Multiplayer lobby — coming soon)", 14, C_DIM, Vector2(160, 340))


# ════════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	match state:
		State.PICK_MODE:
			_input_pick_mode(event)
		State.ENTER_NAME:
			_input_enter_name(event)
		State.READY:
			_input_ready(event)


func _input_pick_mode(event: InputEvent) -> void:
	if event.is_action("ui_down"):
		cursor = (cursor + 1) % 3
		_refresh_pick_cursor()
	elif event.is_action("ui_up"):
		cursor = (cursor - 1 + 3) % 3
		_refresh_pick_cursor()
	elif event.is_action("interact"):
		match cursor:
			0:
				mode = "host"
				_build_enter_name()
			1:
				mode = "join"
				_build_enter_name()
			2:
				get_tree().change_scene_to_file(MENU_SCENE)
	elif event.is_action("run"):   # X = back
		get_tree().change_scene_to_file(MENU_SCENE)


func _input_enter_name(event: InputEvent) -> void:
	if event.is_action("interact") or event.keycode == KEY_ENTER:
		var typed = name_input.text.strip_edges() if name_input else ""
		player_name = typed if typed != "" else ("Chara" if mode == "host" else "Sans")
		_build_ready()
	elif event.is_action("run"):
		_build_pick_mode()


func _input_ready(event: InputEvent) -> void:
	if event.is_action("interact"):
		_start_game()
	elif event.is_action("run"):
		_build_pick_mode()


# ════════════════════════════════════════════
#  START GAME
# ════════════════════════════════════════════
func _start_game() -> void:
	# Store name and role in GameManager
	if mode == "host":
		GameManager.world_state["human"]["name"] = player_name
		GameManager.controlled_player = GameManager.PlayerType.HUMAN
	else:
		GameManager.world_state["sans"]["name"] = player_name
		GameManager.controlled_player = GameManager.PlayerType.SANS

	get_tree().change_scene_to_file(WORLD_SCENE)


# ════════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════════
var heart_node: Label = null

func _add_bg() -> void:
	var bg = ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	all_nodes.append(bg)

func _add_label(text: String, size: int, color: Color, pos: Vector2, node_name: String = "") -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	if node_name != "":
		lbl.name = node_name
	add_child(lbl)
	all_nodes.append(lbl)
	return lbl

func _add_heart() -> void:
	heart_node = _add_label("❤", 20, C_HEART, Vector2(180, 180))

func _move_heart(pos: Vector2) -> void:
	if heart_node:
		heart_node.position = Vector2(pos.x - 32, pos.y + 1)

func _clear() -> void:
	for node in all_nodes:
		if is_instance_valid(node):
			node.queue_free()
	all_nodes.clear()
	heart_node = null
	name_input = null
