# Lobby.gd — Undertale-style name entry with letter grid & direct typing
extends Node

const FONT_PATH   = "res://fonts/DeterminationMono.otf"
const WORLD_SCENE = "res://scenes/world/World.tscn"
const MENU_SCENE  = "res://scenes/ui/MainMenu.tscn"

# Soul sprite paths
const SOUL_HUMAN = "res://sprites/general/Human_Souls.png"
const SOUL_SANS  = "res://sprites/general/Sans_Soul.png"

const C_BG     = Color(0.0,  0.0,  0.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.45, 0.45, 0.45)
const C_HEART  = Color(1.0,  0.18, 0.18)
const C_BLUE   = Color(0.4,  0.7,  1.0)
const C_RED    = Color(1.0,  0.3,  0.3)

enum State { PICK_MODE, ENTER_NAME, READY, WAITING_FOR_PLAYER, CONNECTING, CHAR_SELECT }

var state:       State  = State.PICK_MODE
var mode:        String = "solo"
var player_name: String = ""
var mode_cursor: int    = 0

var font: FontFile = null
var all_nodes: Array = []

# ── Letter grid ──
# Layout matches Undertale: A-Z uppercase, a-z lowercase, then special actions
const LETTERS = [
	["A","B","C","D","E","F","G"],
	["H","I","J","K","L","M","N"],
	["O","P","Q","R","S","T","U"],
	["V","W","X","Y","Z","",""],
	["a","b","c","d","e","f","g"],
	["h","i","j","k","l","m","n"],
	["o","p","q","r","s","t","u"],
	["v","w","x","y","z","",""],
]
# Bottom row actions
const ACTIONS = ["Quit", "", "Backspace", "", "Done"]

const MAX_NAME = 12
const GRID_COLS = 7
const GRID_ROWS = 8

var grid_col: int = 0
var grid_row: int = 0
var on_action_row: bool = false
var action_col: int = 0   # 0=Quit 1=Backspace 2=Done

# UI refs for refresh
var name_display:  Label = null
var letter_labels: Array = []
var action_labels: Array = []
var soul_sprite:   TextureRect = null

func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	if not GameManager.enter_char_select.is_connected(_on_enter_char_select):
		GameManager.enter_char_select.connect(_on_enter_char_select)
	if not GameManager.char_choice_updated.is_connected(_on_char_choice_updated):
		GameManager.char_choice_updated.connect(_on_char_choice_updated)
	if not GameManager.is_multiplayer:
		mode = "solo"
		_build_name_entry()
	else:
		_build_pick_mode()

# ════════════════════════════════════════
#  PICK MODE (Multiplayer Lobby)
# ════════════════════════════════════════
func _build_pick_mode() -> void:
	state = State.PICK_MODE
	mode_cursor = 0
	_clear()
	_add_bg()

	_add_label("How do you want to play?", 22, C_WHITE, Vector2(160, 70))
	if GameManager.secret_jamal:
		_add_label("★ СЕКРЕТНЫЙ РЕЖИМ: второй игрок — ДЖАМАЛ ★", 18, Color(1.0, 0.3, 0.3), Vector2(160, 105))

	# Soul cursor sprite
	soul_sprite = _make_soul_sprite(SOUL_HUMAN)
	soul_sprite.position = Vector2(168, 155)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)

	_add_label("Host a game",   20, C_WHITE, Vector2(200, 152), "opt_0")
	_add_label("Join a game",   20, C_WHITE, Vector2(200, 196), "opt_1")
	_add_label("← Back",        16, C_DIM,   Vector2(200, 258), "opt_2")

	_refresh_pick_cursor()

func _refresh_pick_cursor() -> void:
	var positions = [Vector2(200, 152), Vector2(200, 196), Vector2(200, 258)]
	var names     = ["opt_0", "opt_1", "opt_2"]
	for i in names.size():
		var lbl = get_node_or_null(names[i])
		if lbl:
			lbl.add_theme_color_override("font_color", C_YELLOW if i == mode_cursor else C_WHITE)
	if soul_sprite and mode_cursor < positions.size():
		soul_sprite.position = Vector2(positions[mode_cursor].x - 30, positions[mode_cursor].y + 2)

# ════════════════════════════════════════
#  NAME ENTRY — Undertale letter grid
# ════════════════════════════════════════
func _build_name_entry() -> void:
	state = State.ENTER_NAME
	grid_col = 0
	grid_row = 0
	on_action_row = false
	action_col = 0
	_clear()
	_add_bg()

	var role_text = "Name the fallen human." if mode != "join" else "Name the skeleton."
	_add_label(role_text, 22, C_WHITE, Vector2(160, 45))

	# Name display box
	var name_panel = Panel.new()
	name_panel.position = Vector2(160, 85)
	name_panel.custom_minimum_size = Vector2(360, 44)
	var style = StyleBoxFlat.new()
	style.bg_color = C_BG
	style.border_color = C_WHITE
	style.set_border_width_all(2)
	name_panel.add_theme_stylebox_override("panel", style)
	add_child(name_panel)
	all_nodes.append(name_panel)

	name_display = _make_label_raw("", 22, C_YELLOW)
	name_display.position = Vector2(172, 92)
	add_child(name_display)
	all_nodes.append(name_display)

	# Soul cursor for letter grid
	var soul_path = SOUL_HUMAN if mode != "join" else SOUL_SANS
	soul_sprite = _make_soul_sprite(soul_path)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)

	# Build letter grid
	letter_labels.clear()
	action_labels.clear()

	var grid_start = Vector2(100, 148)
	var cell_w = 46
	var cell_h = 36

	for row in GRID_ROWS:
		var row_labels = []
		for col in GRID_COLS:
			var ch = LETTERS[row][col]
			if ch == "":
				row_labels.append(null)
				continue
			var lbl = _make_label_raw(ch, 18, C_WHITE)
			lbl.position = grid_start + Vector2(col * cell_w, row * cell_h)
			add_child(lbl)
			all_nodes.append(lbl)
			row_labels.append(lbl)
		letter_labels.append(row_labels)

	# Action row: Quit | Backspace | Done
	var action_y = grid_start.y + GRID_ROWS * cell_h + 10
	var action_positions = [
		Vector2(grid_start.x, action_y),
		Vector2(grid_start.x + 140, action_y),
		Vector2(grid_start.x + 300, action_y),
	]
	for i in ACTIONS.size():
		if ACTIONS[i] == "": continue
		var lbl = _make_label_raw(ACTIONS[i], 18, C_WHITE)
		lbl.position = action_positions[_action_index(ACTIONS[i])]
		add_child(lbl)
		all_nodes.append(lbl)
		action_labels.append(lbl)

	_refresh_grid_cursor()
	_refresh_name_display()

	# Controls Info Box on the right for beginners
	var guide_panel = PanelContainer.new()
	guide_panel.position = Vector2(510, 130)
	guide_panel.size = Vector2(400, 310)
	var g_style = StyleBoxFlat.new()
	g_style.bg_color = Color(0.06, 0.06, 0.06, 0.95)
	g_style.border_color = Color(0.8, 0.8, 0.8, 1)
	g_style.set_border_width_all(2)
	g_style.set_corner_radius_all(8)
	g_style.content_margin_left = 18
	g_style.content_margin_right = 18
	g_style.content_margin_top = 16
	g_style.content_margin_bottom = 16
	guide_panel.add_theme_stylebox_override("panel", g_style)
	add_child(guide_panel)
	all_nodes.append(guide_panel)

	var guide_vbox = VBoxContainer.new()
	guide_vbox.add_theme_constant_override("separation", 12)

	var g_title = Label.new()
	g_title.text = "★ УПРАВЛЕНИЕ ★"
	g_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_title.add_theme_color_override("font_color", C_YELLOW)
	g_title.add_theme_font_size_override("font_size", 20)
	if font: g_title.add_theme_font_override("font", font)
	guide_vbox.add_child(g_title)

	var lines = [
		["[Стрелочки / WASD]", "Перемещение души / Выбор"],
		["[Z]", "Взаимодействие / Подтвердить"],
		["[X / ESC / SHIFT]", "Назад / Отмена / Быстрый бег"],
		["[C / CTRL]", "Открыть меню / Инвентарь"]
	]

	for item in lines:
		var key_vbox = VBoxContainer.new()
		key_vbox.add_theme_constant_override("separation", 2)
		
		var key_lbl = Label.new()
		key_lbl.text = item[0]
		key_lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0, 1))
		key_lbl.add_theme_font_size_override("font_size", 16)
		if font: key_lbl.add_theme_font_override("font", font)
		key_vbox.add_child(key_lbl)

		var desc_lbl = Label.new()
		desc_lbl.text = "   " + item[1]
		desc_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9, 1))
		desc_lbl.add_theme_font_size_override("font_size", 14)
		if font: desc_lbl.add_theme_font_override("font", font)
		key_vbox.add_child(desc_lbl)
		
		guide_vbox.add_child(key_vbox)

	guide_panel.add_child(guide_vbox)

func _action_index(action: String) -> int:
	match action:
		"Quit":      return 0
		"Backspace": return 1
		"Done":      return 2
	return 0

func _refresh_grid_cursor() -> void:
	var grid_start = Vector2(100, 148)
	var cell_w = 46
	var cell_h = 36

	# Color all letters
	for row in letter_labels.size():
		for col in letter_labels[row].size():
			var lbl = letter_labels[row][col]
			if lbl:
				var active = (not on_action_row and row == grid_row and col == grid_col)
				lbl.add_theme_color_override("font_color", C_YELLOW if active else C_WHITE)

	# Color action row
	var action_names = ["Quit", "Backspace", "Done"]
	for i in action_labels.size():
		if action_labels[i]:
			var active = (on_action_row and action_col == i)
			action_labels[i].add_theme_color_override("font_color", C_YELLOW if active else C_WHITE)

	# Move soul sprite
	if soul_sprite:
		if on_action_row:
			var action_y = grid_start.y + GRID_ROWS * cell_h + 10
			var action_x_positions = [grid_start.x - 28, grid_start.x + 112, grid_start.x + 272]
			soul_sprite.position = Vector2(action_x_positions[action_col], action_y + 2)
		else:
			var pos = grid_start + Vector2(grid_col * cell_w - 28, grid_row * cell_h + 2)
			soul_sprite.position = pos

func _refresh_name_display() -> void:
	if name_display:
		name_display.text = player_name + "_" if player_name.length() < MAX_NAME else player_name

# ════════════════════════════════════════
#  READY SCREEN
var join_ip: String = ""
var join_method_cursor: int = 0 # 0 = 127.0.0.1, 1 = Manual IP
var join_labels: Array = []
var upnp_label: Label = null
var ip_input_label: Label = null
var waiting_status_label: Label = null
var connecting_status_label: Label = null

# Character Selection State
var local_char_choice: int = 0 # 0 = Human, 1 = Sans
var local_ready: bool = false
var remote_char_choice: int = 1
var remote_ready: bool = false
var remote_player_name: String = "Игрок 2"
var char_status_label: Label = null
var card_human: PanelContainer = null
var card_sans: PanelContainer = null
var local_pick_label: Label = null
var remote_pick_label: Label = null

func _build_ready() -> void:
	state = State.READY
	_clear()
	_add_bg()

	var role  = "ХОСТ (Выбор роли при подключении)" if mode == "host" else ("КЛИЕНТ (Выбор роли при подключении)" if mode == "join" else "SOLO")
	var color = C_YELLOW if mode != "solo" else C_WHITE

	var soul_path = SOUL_HUMAN if mode != "join" else SOUL_SANS
	soul_sprite = _make_soul_sprite(soul_path)
	soul_sprite.position = Vector2(168, 155)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)

	_add_label("Welcome,",       18, C_DIM,    Vector2(200, 65))
	_add_label(player_name,      34, C_YELLOW, Vector2(200, 90))
	_add_label("Role: " + role,  17, color,    Vector2(200, 138))

	if mode == "host":
		upnp_label = _add_label("Настройка UPnP (открытие порта 8910)...", 15, Color(0.4, 0.8, 1.0), Vector2(200, 175))
		
		var radmin = GameManager.get_radmin_ip()
		var lan = GameManager.get_lan_ip()
		var ip_text = ""
		if radmin != "":
			ip_text = "Radmin VPN IP: %s (Порт 8910)" % radmin
		elif lan != "":
			ip_text = "Локальный IP: %s (Порт 8910)" % lan
		else:
			ip_text = "IP: 127.0.0.1 (Порт 8910)"
		ip_text += "\n★ Для игры через Playit.gg пробросьте: 8910 (UDP)"
			
		_add_label(ip_text, 15, Color(0.9, 0.9, 0.9), Vector2(200, 215))
		_add_label("Нажмите Z для запуска сервера и ожидания!", 18, C_YELLOW, Vector2(200, 290))
		_add_label("[ X / ESC: Назад в главное меню ]", 14, C_DIM, Vector2(200, 335))
		
		if not GameManager.upnp_completed.is_connected(_on_upnp_completed):
			GameManager.upnp_completed.connect(_on_upnp_completed)
		GameManager.start_upnp_async()
	elif mode == "join":
		_add_label("Выберите способ подключения:", 16, C_DIM, Vector2(200, 175))
		join_labels.clear()
		
		var l0 = _add_label("1. Быстрое подключение (127.0.0.1 - этот же ПК)", 16, C_YELLOW if join_method_cursor == 0 else C_DIM, Vector2(220, 205))
		var l1 = _add_label("2. Ввести адрес вручную (Playit.gg / Radmin VPN / Интернет)", 16, C_YELLOW if join_method_cursor == 1 else C_DIM, Vector2(220, 235))
		join_labels.append(l0)
		join_labels.append(l1)
		
		var display_ip = join_ip if join_ip != "" else "(вставьте адрес или введите)"
		ip_input_label = _add_label("Адрес: " + display_ip + "_", 18, C_YELLOW if join_method_cursor == 1 else Color(0.4, 0.4, 0.4), Vector2(240, 268))
		_add_label("(Стрелки ВВЕРХ/ВНИЗ. Вставка через Ctrl+V. Z — подключиться, X — назад)", 13, Color(0.4, 0.8, 1.0), Vector2(200, 305))
		_add_label("Нажмите Z для подключения!", 18, C_YELLOW, Vector2(200, 335))
		_add_label("[ X / ESC: Назад в главное меню ]", 14, C_DIM, Vector2(200, 370))
	else:
		_add_label("Press Z to begin!", 20, C_WHITE, Vector2(200, 240))
		_add_label("[ X / ESC: Назад в главное меню ]", 14, C_DIM, Vector2(200, 290))

func _refresh_join_options() -> void:
	if join_labels.size() >= 2:
		join_labels[0].add_theme_color_override("font_color", C_YELLOW if join_method_cursor == 0 else C_DIM)
		join_labels[1].add_theme_color_override("font_color", C_YELLOW if join_method_cursor == 1 else C_DIM)
	if is_instance_valid(ip_input_label):
		ip_input_label.text = "IP: " + join_ip + ("_" if join_method_cursor == 1 else "")
		ip_input_label.add_theme_color_override("font_color", C_YELLOW if join_method_cursor == 1 else Color(0.4, 0.4, 0.4))
	if is_instance_valid(soul_sprite):
		soul_sprite.position = Vector2(190, 207 if join_method_cursor == 0 else 237)

func _build_waiting_for_player() -> void:
	state = State.WAITING_FOR_PLAYER
	_clear()
	_add_bg()
	
	soul_sprite = _make_soul_sprite(SOUL_HUMAN)
	soul_sprite.position = Vector2(168, 80)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)
	
	_add_label("ОЖИДАНИЕ ВТОРОГО ИГРОКА...", 26, C_YELLOW, Vector2(200, 75))
	_add_label("Сервер запущен и слушает порт 8910", 17, C_WHITE, Vector2(200, 120))
	
	var radmin = GameManager.get_radmin_ip()
	var lan = GameManager.get_lan_ip()
	var info_text = ""
	if radmin != "":
		info_text += "Radmin VPN IP:  %s  (Порт 8910)\n" % radmin
	if lan != "":
		info_text += "Локальный IP:   %s  (Порт 8910)\n" % lan
	info_text += "Тест на одном ПК: 127.0.0.1"
	
	_add_label(info_text, 16, Color(0.4, 0.85, 1.0), Vector2(200, 165))
	_add_label("Сообщите этот IP второму игроку (Сансу).", 15, C_DIM, Vector2(200, 245))
	
	waiting_status_label = _add_label("Ожидание второго игрока (%s)..." % GameManager.second_player_title(), 20, C_YELLOW, Vector2(200, 290))
	_add_label("[ X / ESC: Отменить сервер и выйти в главное меню ]", 14, C_DIM, Vector2(200, 350))
	
	if not GameManager.client_connected_to_host.is_connected(_on_client_connected_to_host):
		GameManager.client_connected_to_host.connect(_on_client_connected_to_host)

func _on_client_connected_to_host(id: int) -> void:
	if is_instance_valid(waiting_status_label):
		waiting_status_label.text = "Игрок 2 подключился! Переход к выбору персонажей..."
		waiting_status_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))

func _build_connecting(ip: String) -> void:
	state = State.CONNECTING
	_clear()
	_add_bg()
	
	soul_sprite = _make_soul_sprite(SOUL_SANS)
	soul_sprite.position = Vector2(168, 80)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)
	
	_add_label("ПОДКЛЮЧЕНИЕ К СЕРВЕРУ...", 26, C_YELLOW, Vector2(200, 75))
	_add_label("Адрес хоста: " + ip + ":8910", 18, C_WHITE, Vector2(200, 125))
	
	connecting_status_label = _add_label("Ожидание ответа от хоста...", 19, C_YELLOW, Vector2(200, 185))
	_add_label("[ X / ESC: Отмена и назад ]", 14, C_DIM, Vector2(200, 280))
	
	if not GameManager.connection_failed.is_connected(_on_connection_failed):
		GameManager.connection_failed.connect(_on_connection_failed)

func _on_connection_failed() -> void:
	if is_instance_valid(connecting_status_label):
		connecting_status_label.text = "Не удалось подключиться к серверу!\nПроверьте IP и запущен ли хост."
		connecting_status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))

func _on_upnp_completed(success: bool, ext_ip: String, status_msg: String) -> void:
	if is_instance_valid(upnp_label):
		if success:
			upnp_label.text = "UPnP активен! Внешний IP: " + ext_ip + " (Порт 8910)"
			upnp_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		else:
			upnp_label.text = status_msg + " (UPnP недоступен)"
			upnp_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))

# ════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	match state:
		State.PICK_MODE:          _input_pick(event)
		State.ENTER_NAME:         _input_name(event)
		State.READY:              _input_ready(event)
		State.WAITING_FOR_PLAYER: _input_waiting(event)
		State.CONNECTING:         _input_connecting(event)
		State.CHAR_SELECT:        _input_char_select(event)

func _input_pick(event: InputEvent) -> void:
	if event.is_action("ui_down"):
		mode_cursor = (mode_cursor + 1) % 3
		_refresh_pick_cursor()
	elif event.is_action("ui_up"):
		mode_cursor = (mode_cursor - 1 + 3) % 3
		_refresh_pick_cursor()
	elif event.is_action("interact") or event.keycode == KEY_Z:
		match mode_cursor:
			0: mode = "host"; _build_name_entry()
			1: mode = "join"; _build_name_entry()
			2: get_tree().change_scene_to_file(MENU_SCENE)
	elif event.is_action("run") or event.keycode == KEY_X or event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file(MENU_SCENE)

func _input_name(event: InputEvent) -> void:
	# Cancel / Back: pressing X or ESC immediately exits to the Main Menu!
	if event.is_action("run") or event.keycode == KEY_X or event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file(MENU_SCENE)
		return

	# Navigation
	if event.is_action("ui_up") or event.keycode == KEY_UP or event.keycode == KEY_W:
		if on_action_row:
			on_action_row = false
			grid_row = GRID_ROWS - 1
		else:
			grid_row = (grid_row - 1 + GRID_ROWS) % GRID_ROWS
		_skip_empty()
		_refresh_grid_cursor()
		return

	if event.is_action("ui_down") or event.keycode == KEY_DOWN or event.keycode == KEY_S:
		if on_action_row:
			pass
		elif grid_row == GRID_ROWS - 1:
			on_action_row = true
		else:
			grid_row = (grid_row + 1) % GRID_ROWS
		_skip_empty()
		_refresh_grid_cursor()
		return

	if event.is_action("ui_left") or event.keycode == KEY_LEFT or event.keycode == KEY_A:
		if on_action_row:
			action_col = (action_col - 1 + 3) % 3
		else:
			grid_col = (grid_col - 1 + GRID_COLS) % GRID_COLS
		_skip_empty()
		_refresh_grid_cursor()
		return

	if event.is_action("ui_right") or event.keycode == KEY_RIGHT or event.keycode == KEY_D:
		if on_action_row:
			action_col = (action_col + 1) % 3
		else:
			grid_col = (grid_col + 1) % GRID_COLS
		_skip_empty()
		_refresh_grid_cursor()
		return

	# Confirm selection via Z (adds letter from grid or triggers action)
	if event.is_action("interact") or event.keycode == KEY_Z:
		_confirm_name_selection()
		return

	# Backspace key to delete
	if event.keycode == KEY_BACKSPACE:
		if player_name.length() > 0:
			player_name = player_name.left(player_name.length() - 1)
			_refresh_name_display()
		return

func _confirm_name_selection() -> void:
	if on_action_row:
		match action_col:
			0:  # Quit
				get_tree().change_scene_to_file(MENU_SCENE)
			1:  # Backspace
				if player_name.length() > 0:
					player_name = player_name.left(player_name.length() - 1)
					_refresh_name_display()
			2:  # Done
				_finish_name()
	else:
		var ch = LETTERS[grid_row][grid_col]
		if ch != "":
			_type_char(ch)

func _type_char(ch: String) -> void:
	if player_name.length() < MAX_NAME:
		player_name += ch
		_refresh_name_display()

func _finish_name() -> void:
	if player_name.strip_edges() == "":
		player_name = "Азамат" if mode != "join" else "Sans"
	_build_ready()

func _skip_empty() -> void:
	if on_action_row: return
	var ch = LETTERS[grid_row][grid_col]
	if ch == "":
		grid_col = (grid_col + 1) % GRID_COLS

func _input_ready(event: InputEvent) -> void:
	if mode == "join":
		if event.is_action("ui_up") or event.keycode in [KEY_UP, KEY_W]:
			join_method_cursor = 0
			_refresh_join_options()
			return
		elif event.is_action("ui_down") or event.keycode in [KEY_DOWN, KEY_S]:
			join_method_cursor = 1
			_refresh_join_options()
			return

		if join_method_cursor == 1:
			if (event.is_command_or_control_pressed() or Input.is_key_pressed(KEY_CTRL)) and event.keycode == KEY_V and event.pressed:
				var clip = DisplayServer.clipboard_get().strip_edges()
				if clip != "":
					join_ip = clip
					_refresh_join_options()
				return
			if event.keycode == KEY_BACKSPACE and event.pressed:
				if join_ip.length() > 0:
					join_ip = join_ip.left(join_ip.length() - 1)
					_refresh_join_options()
				return
			elif event.unicode >= 32 and event.pressed and not event.keycode in [KEY_Z, KEY_X]:
				# Z connects and X goes back, so they never type into the address
				# (an address with z/x goes in through Ctrl+V).
				var ch = char(event.unicode)
				if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in [".", ":", "-", "_", "/"]:
					if join_ip.length() < 50:
						join_ip += ch
						_refresh_join_options()
					return

	if event.is_action("interact") or event.keycode == KEY_Z:
		_start_game()
	elif event.is_action("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		get_tree().change_scene_to_file(MENU_SCENE)

func _input_waiting(event: InputEvent) -> void:
	if event.is_action("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		GameManager.stop_multiplayer()
		get_tree().change_scene_to_file(MENU_SCENE)

func _input_connecting(event: InputEvent) -> void:
	if event.is_action("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		GameManager.stop_multiplayer()
		_build_ready()

# ════════════════════════════════════════
#  START
# ════════════════════════════════════════
func _start_game() -> void:
	if mode == "host":
		GameManager.host_game()
		_build_waiting_for_player()
	elif mode == "join":
		var connect_ip = "127.0.0.1" if join_method_cursor == 0 else join_ip.strip_edges()
		if connect_ip == "": connect_ip = "127.0.0.1"
		_build_connecting(connect_ip)
		GameManager.join_game(connect_ip)
	else:
		GameManager.is_multiplayer = false
		GameManager.controlled_player = GameManager.PlayerType.HUMAN
		GameManager.world_state["human"]["name"] = player_name
		GameManager.round_seed = randi() | 1
		get_tree().change_scene_to_file(WORLD_SCENE)

# ════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════
func _make_soul_sprite(path: String) -> Control:
	var tr = TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(20, 20)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(path):
		tr.texture = load(path)
	return tr

func _add_bg() -> void:
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.size = Vector2(1920, 1080)
	bg.position = Vector2.ZERO
	bg.z_index = -50
	add_child(bg)
	all_nodes.append(bg)

func _add_label(text: String, size: int, color: Color, pos: Vector2,
				node_name: String = "") -> Label:
	var lbl = _make_label_raw(text, size, color)
	lbl.position = pos
	if node_name != "": lbl.name = node_name
	add_child(lbl)
	all_nodes.append(lbl)
	return lbl

func _make_label_raw(text: String, size: int, color: Color) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font: lbl.add_theme_font_override("font", font)
	return lbl

func _clear() -> void:
	for node in all_nodes:
		if is_instance_valid(node): node.queue_free()
	all_nodes.clear()
	letter_labels.clear()
	action_labels.clear()
	soul_sprite   = null
	name_display  = null

# ════════════════════════════════════════
#  CHARACTER SELECTION SCREEN
# ════════════════════════════════════════
func _on_enter_char_select() -> void:
	_build_char_select()

func _on_char_choice_updated(peer_id: int, choice: int, is_ready: bool, p_name: String) -> void:
	remote_char_choice = choice
	remote_ready = is_ready
	if p_name != "":
		remote_player_name = p_name
	_refresh_char_select_ui()
	_check_both_ready()

func _build_char_select() -> void:
	state = State.CHAR_SELECT
	_clear()
	_add_bg()
	
	if mode == "host":
		local_char_choice = 0
		remote_char_choice = 1
	else:
		local_char_choice = 1
		remote_char_choice = 0
	local_ready = false
	remote_ready = false
	
	GameManager.send_char_choice(local_char_choice, false, player_name)
	
	_add_label("★ ВЫБОР ПЕРСОНАЖА ★", 28, C_YELLOW, Vector2(200, 35))
	_add_label("Стрелки [ ← / → ]: Сменить выбор | [ Z ]: ГОТОВ | [ X ]: Отмена", 15, C_WHITE, Vector2(200, 75))
	
	# Card 1: Human
	card_human = PanelContainer.new()
	card_human.position = Vector2(200, 115)
	card_human.size = Vector2(265, 230)
	var sb_h = StyleBoxFlat.new()
	sb_h.bg_color = Color(0.08, 0.05, 0.05, 0.95)
	sb_h.set_border_width_all(3)
	sb_h.set_corner_radius_all(6)
	sb_h.content_margin_left = 14
	sb_h.content_margin_right = 14
	sb_h.content_margin_top = 10
	sb_h.content_margin_bottom = 10
	card_human.add_theme_stylebox_override("panel", sb_h)
	add_child(card_human)
	all_nodes.append(card_human)
	
	var vbox_h = VBoxContainer.new()
	vbox_h.add_theme_constant_override("separation", 6)
	card_human.add_child(vbox_h)
	
	_card_title(vbox_h, "human", "ЧЕЛОВЕК (Frisk)", C_RED)
	
	var h_stats = Label.new()
	h_stats.text = "ОЗ: 20/20 | АТК: 10 | ЗАЩ: 10\nРоль: Беглец / Исследователь"
	h_stats.add_theme_color_override("font_color", Color(1.0, 0.8, 0.8))
	if font: h_stats.add_theme_font_override("font", font)
	h_stats.add_theme_font_size_override("font_size", 13)
	vbox_h.add_child(h_stats)
	
	var h_desc = Label.new()
	h_desc.text = "Сбегите из Руин!\nИспользуйте решимость, экипировку\nи предметы, чтобы выжить в схватке\nс Сансом в коробке арены."
	h_desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	if font: h_desc.add_theme_font_override("font", font)
	h_desc.add_theme_font_size_override("font_size", 12)
	if GameManager.secret_jamal:
		h_desc.text = "Победите Джамала\nили договоритесь о мире:\nпощада, только если её\nвыберут оба."
	vbox_h.add_child(h_desc)
	
	# Card 2: Sans
	card_sans = PanelContainer.new()
	card_sans.position = Vector2(510, 115)
	card_sans.size = Vector2(265, 230)
	var sb_s = StyleBoxFlat.new()
	sb_s.bg_color = Color(0.05, 0.06, 0.1, 0.95)
	sb_s.set_border_width_all(3)
	sb_s.set_corner_radius_all(6)
	sb_s.content_margin_left = 14
	sb_s.content_margin_right = 14
	sb_s.content_margin_top = 10
	sb_s.content_margin_bottom = 10
	card_sans.add_theme_stylebox_override("panel", sb_s)
	add_child(card_sans)
	all_nodes.append(card_sans)
	
	var vbox_s = VBoxContainer.new()
	vbox_s.add_theme_constant_override("separation", 6)
	card_sans.add_child(vbox_s)
	
	_card_title(vbox_s, "sans", "ДЖАМАЛ (секрет)" if GameManager.secret_jamal else "САНС (Sans)", C_BLUE)
	
	var s_stats = Label.new()
	s_stats.text = "ОЗ: 1/1 | СТАМИНА: 100\nРоль: Судья / Охотник"
	s_stats.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	if font: s_stats.add_theme_font_override("font", font)
	s_stats.add_theme_font_size_override("font_size", 13)
	vbox_s.add_child(s_stats)
	
	var s_desc = Label.new()
	s_desc.text = "Остановите Человека!\nШвыряйте душу по стенам телекинезом,\nменяйте гравитацию и призывайте\nГастер Бластеры курсором мыши."
	s_desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	if font: s_desc.add_theme_font_override("font", font)
	s_desc.add_theme_font_size_override("font_size", 12)
	if GameManager.secret_jamal:
		s_stats.text = "ОЗ: 30/30 | Пузо-блок (Shift)\nРоль: Босс"
		s_desc.text = "Разовый босс-бой, без Руин.\nБутылки, BMW, Жнец,\nзелёная душа с Варденом."
	vbox_s.add_child(s_desc)
	
	soul_sprite = _make_soul_sprite(SOUL_HUMAN if local_char_choice == 0 else SOUL_SANS)
	soul_sprite.position = Vector2(170, 125)
	add_child(soul_sprite)
	all_nodes.append(soul_sprite)
	
	local_pick_label = _add_label("", 16, C_YELLOW, Vector2(200, 360))
	remote_pick_label = _add_label("", 16, Color(0.7, 0.85, 1.0), Vector2(200, 390))
	char_status_label = _add_label("", 17, C_YELLOW, Vector2(200, 425))
	
	_refresh_char_select_ui()

# A character card's title: the game's pixel soul (not an emoji) + the name.
func _card_title(parent: Control, soul_key: String, text: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var soul := SoulCursor.make_small(soul_key, 18)
	soul.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	soul.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(soul)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	if font: lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 20)
	row.add_child(lbl)


func _refresh_char_select_ui() -> void:
	if not is_instance_valid(card_human) or not is_instance_valid(card_sans):
		return
		
	var sb_h = card_human.get_theme_stylebox("panel") as StyleBoxFlat
	var sb_s = card_sans.get_theme_stylebox("panel") as StyleBoxFlat
	
	if local_char_choice == 0:
		sb_h.border_color = Color(1.0, 0.9, 0.2) if local_ready else Color(1.0, 0.3, 0.3)
		sb_s.border_color = Color(0.2, 0.2, 0.3)
	else:
		sb_h.border_color = Color(0.3, 0.2, 0.2)
		sb_s.border_color = Color(1.0, 0.9, 0.2) if local_ready else Color(0.3, 0.7, 1.0)
		
	if is_instance_valid(soul_sprite):
		soul_sprite.position = Vector2(170 if local_char_choice == 0 else 480, 125)
		var tr = soul_sprite as TextureRect
		if tr:
			var path = SOUL_HUMAN if local_char_choice == 0 else SOUL_SANS
			if ResourceLoader.exists(path):
				tr.texture = load(path)
				
	var my_name = player_name if player_name != "" else ("Хост" if mode == "host" else "Клиент")
	var my_char_str = "ЧЕЛОВЕК" if local_char_choice == 0 else GameManager.second_player_title()
	if local_ready:
		local_pick_label.text = "Вы (%s): %s  ★ [ ГОТОВ! ] (Нажмите X для отмены)" % [my_name, my_char_str]
		local_pick_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	else:
		local_pick_label.text = "Вы (%s): %s  (Нажмите Z чтобы подтвердить)" % [my_name, my_char_str]
		local_pick_label.add_theme_color_override("font_color", C_YELLOW)
		
	var rem_char_str = "ЧЕЛОВЕК" if remote_char_choice == 0 else GameManager.second_player_title()
	if remote_ready:
		remote_pick_label.text = "Второй игрок (%s): %s  ★ [ ГОТОВ! ]" % [remote_player_name, rem_char_str]
		remote_pick_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	else:
		remote_pick_label.text = "Второй игрок (%s): %s  (выбирает...)" % [remote_player_name, rem_char_str]
		remote_pick_label.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))

func _input_char_select(event: InputEvent) -> void:
	if event.is_action("ui_left") or event.is_action("ui_right") or event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		if not local_ready:
			local_char_choice = 1 - local_char_choice
			_refresh_char_select_ui()
			GameManager.send_char_choice(local_char_choice, false, player_name)
		return
		
	if event.is_action("interact") or event.keycode == KEY_Z:
		if not local_ready:
			local_ready = true
			_refresh_char_select_ui()
			GameManager.send_char_choice(local_char_choice, true, player_name)
			_check_both_ready()
		return
		
	if event.is_action("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		if local_ready:
			local_ready = false
			_refresh_char_select_ui()
			GameManager.send_char_choice(local_char_choice, false, player_name)
		else:
			GameManager.stop_multiplayer()
			get_tree().change_scene_to_file(MENU_SCENE)
		return

func _check_both_ready() -> void:
	if local_ready and remote_ready:
		if multiplayer.is_server():
			_resolve_roles_and_start()

func _resolve_roles_and_start() -> void:
	if not multiplayer.is_server():
		return
		
	var h_peer = 1
	var s_peer = GameManager.client_peer_id
	var h_name = player_name
	var s_name = remote_player_name
	
	if local_char_choice == 0 and remote_char_choice == 1:
		h_peer = 1
		s_peer = GameManager.client_peer_id
		h_name = player_name
		s_name = remote_player_name
		if is_instance_valid(char_status_label):
			char_status_label.text = "Роли согласованы! Запуск игры..."
			char_status_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	elif local_char_choice == 1 and remote_char_choice == 0:
		h_peer = GameManager.client_peer_id
		s_peer = 1
		h_name = remote_player_name
		s_name = player_name
		if is_instance_valid(char_status_label):
			char_status_label.text = "Роли согласованы! Запуск игры..."
			char_status_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	else:
		# Conflict: Both players chose the same character!
		if is_instance_valid(char_status_label):
			char_status_label.text = "Оба выбрали одного персонажа! Жребий решается (50/50)..."
			char_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.2))
		await get_tree().create_timer(1.2).timeout
		
		var coin_flip = (randf() < 0.5)
		if local_char_choice == 0: # Both wanted Human
			if coin_flip:
				h_peer = 1
				s_peer = GameManager.client_peer_id
				h_name = player_name
				s_name = remote_player_name
			else:
				h_peer = GameManager.client_peer_id
				s_peer = 1
				h_name = remote_player_name
				s_name = player_name
		else: # Both wanted Sans
			if coin_flip:
				s_peer = 1
				h_peer = GameManager.client_peer_id
				s_name = player_name
				h_name = remote_player_name
			else:
				s_peer = GameManager.client_peer_id
				h_peer = 1
				s_name = remote_player_name
				h_name = player_name
				
	await get_tree().create_timer(0.8).timeout
	GameManager.rpc_round_seed.rpc(randi() | 1)      # this round's save points / chests
	GameManager.sync_roles_and_start_match.rpc(h_peer, s_peer, h_name, s_name)
