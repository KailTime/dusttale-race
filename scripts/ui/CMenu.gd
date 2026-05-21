# CMenu.gd — Undertale-style menu
# Two boxes: left = options, right = content
# Arrow keys navigate, Z confirms, X closes


extends CanvasLayer

# ── Font ──
const FONT_PATH = "res://fonts/DeterminationMono.otf"

# ── Colors ──
const C_BG     = Color(0.04, 0.04, 0.04)
const C_BORDER = Color(1.0,  1.0,  1.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.55, 0.55, 0.55)
const C_BLUE   = Color(0.4,  0.7,  1.0)
const C_RED    = Color(1.0,  0.3,  0.3)

# ── State ──
var is_open:        bool   = false
var current_player: String = "human"
var cursor:         int    = 0     # which option is highlighted
var right_open:     bool   = false # is right box showing

var font: FontFile = null

# ── Node refs ──
var left_box:   Panel
var right_box:  Panel
var option_labels: Array = []   # the three left-box labels
var right_content: VBoxContainer


# ════════════════════════════════════════════
#  Menu options per player
# ════════════════════════════════════════════
func _get_options() -> Array:
	if current_player == "human":
		return ["ITEM", "STAT", "BREAK\nSOUL"]
	else:
		return ["ITEM", "STAT", "REST"]


# ════════════════════════════════════════════
#  READY
# ════════════════════════════════════════════
func _ready() -> void:
	add_to_group("hud")
	layer = 5

	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	# ── Left box ──
	left_box = _make_panel(Vector2(130, 180))
	left_box.position = Vector2(20, 80)
	left_box.visible = false
	add_child(left_box)

	var vbox = VBoxContainer.new()
	vbox.position = Vector2(16, 16)
	vbox.add_theme_constant_override("separation", 18)
	left_box.add_child(vbox)

	for i in 3:
		var lbl = _make_label("", 18)
		option_labels.append(lbl)
		vbox.add_child(lbl)

	# ── Right box ──
	right_box = _make_panel(Vector2(380, 340))
	right_box.position = Vector2(165, 40)
	right_box.visible = false
	add_child(right_box)

	right_content = VBoxContainer.new()
	right_content.position = Vector2(20, 20)
	right_content.add_theme_constant_override("separation", 10)
	right_box.add_child(right_content)

	GameManager.state_changed.connect(_refresh_right)


# ════════════════════════════════════════════
#  OPEN / CLOSE  (called by player scripts)
# ════════════════════════════════════════════
func toggle_human_menu(open: bool) -> void:
	current_player = "human"
	_set_open(open)

func toggle_sans_menu(open: bool) -> void:
	current_player = "sans"
	_set_open(open)

func _set_open(open: bool) -> void:
	is_open = open
	cursor = 0
	right_open = false
	right_box.visible = false
	left_box.visible = open
	if open:
		_refresh_left()


# ════════════════════════════════════════════
#  INPUT  — keyboard navigation
# ════════════════════════════════════════════
func _process(_delta: float) -> void:
	if not is_open:
		return

	# Close with X
	if Input.is_action_just_pressed("run"):   # X key = run action
		if right_open:
			right_open = false
			right_box.visible = false
		else:
			# close whole menu
			_set_open(false)
			_notify_player_close()
		return

	# Navigate left box
	if not right_open:
		var options = _get_options()
		if Input.is_action_just_pressed("ui_down"):
			cursor = (cursor + 1) % options.size()
			_refresh_left()
		if Input.is_action_just_pressed("ui_up"):
			cursor = (cursor - 1 + options.size()) % options.size()
			_refresh_left()

	# Confirm with Z
	if Input.is_action_just_pressed("interact"):
		_confirm()


func _confirm() -> void:
	var options = _get_options()
	var selected = options[cursor]

	match selected:
		"ITEM":
			right_open = true
			right_box.visible = true
			_show_items()

		"STAT":
			right_open = true
			right_box.visible = true
			_show_stats()

		"BREAK\nSOUL":
			# Human reset
			if not GameManager.has_save:
				_show_message("No save point\nreached yet.")
				return
			_set_open(false)
			_notify_player_close()
			GameManager.reset_to_save()

		"REST":
			# Sans rest toggle
			_set_open(false)
			_notify_player_close()
			var sans = get_tree().root.get_node_or_null("World/Players/Sans")
			if sans and sans.has_method("_toggle_rest"):
				sans._toggle_rest()


# ════════════════════════════════════════════
#  LEFT BOX — option labels with cursor
# ════════════════════════════════════════════
func _refresh_left() -> void:
	var options = _get_options()
	for i in option_labels.size():
		var lbl: Label = option_labels[i]
		if i < options.size():
			lbl.text = options[i]
			lbl.add_theme_color_override(
				"font_color",
				C_YELLOW if i == cursor else C_WHITE
			)
		else:
			lbl.text = ""


# ════════════════════════════════════════════
#  RIGHT BOX CONTENT
# ════════════════════════════════════════════
func _clear_right() -> void:
	for child in right_content.get_children():
		child.queue_free()

func _show_stats() -> void:
	_clear_right()
	if current_player == "human":
		var h = GameManager.get_human()
		_add_line('"%s"' % "Chara", 20, C_YELLOW)
		_add_spacer(2)
		_add_line("LV  %d" % h["lv"])
		_add_line("HP  %d / %d" % [h["hp"], h["hp_max"]])
		_add_spacer(2)
		_add_line("AT  10 (1)", 16, C_WHITE)
		_add_line("DF  10 (0)", 16, C_WHITE)
		_add_spacer(2)
		_add_line("EXP:   %d" % h["exp"])
		_add_line("NEXT:  %d" % h["exp_next"])
		_add_spacer(2)
		_add_line("WEAPON: Knife",  15, C_DIM)
		_add_line("ARMOR:  Locket", 15, C_DIM)
	else:
		var s = GameManager.get_sans()
		_add_line('"Sans"', 20, C_YELLOW)
		_add_spacer(2)
		_add_line("LV  %d" % s["lv"])
		_add_line("HP  %d / %d" % [s["hp"], s["hp_max"]])
		_add_spacer(2)
		_add_line("EXP:   %d" % s["exp"])
		_add_line("NEXT:  %d" % s["exp_next"])
		_add_spacer(2)
		_add_line("STAMINA  %.0f / %.0f" % [s["stamina"], s["stamina_max"]], 15, C_BLUE)
		_add_line("STRESS   %.0f / %.0f" % [s["stress"],  s["stress_max"]],  15, C_RED)
		_add_spacer(2)
		_add_line("WEAPON: Blaster", 15, C_DIM)
		_add_line("ARMOR:  Jacket",  15, C_DIM)

func _show_items() -> void:
	_clear_right()
	_add_line("ITEM", 18, C_YELLOW)
	_add_spacer(6)

	var items: Array = []
	if current_player == "human":
		items = GameManager.get_human()["inventory"]
	else:
		items = GameManager.get_sans().get("inventory", [])

	if items.is_empty():
		_add_line("— Empty —", 15, C_DIM)
	else:
		for item in items:
			_add_line("  * " + item)

func _show_message(msg: String) -> void:
	right_open = true
	right_box.visible = true
	_clear_right()
	_add_line(msg, 16, C_WHITE)

func _refresh_right() -> void:
	if not right_open:
		return
	var options = _get_options()
	match options[cursor]:
		"STAT": _show_stats()
		"ITEM": _show_items()


# ════════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════════
func _notify_player_close() -> void:
	# Tell the current player their menu is closed
	if current_player == "human":
		var h = get_tree().root.get_node_or_null("World/Players/Human")
		if h: h.menu_open = false
	else:
		var s = get_tree().root.get_node_or_null("World/Players/Sans")
		if s: s.menu_open = false

func _make_panel(size: Vector2) -> Panel:
	var p = Panel.new()
	p.custom_minimum_size = size
	var style = StyleBoxFlat.new()
	style.bg_color = C_BG
	style.border_color = C_BORDER
	style.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", style)
	return p

func _make_label(text: String, size: int = 16, color: Color = C_WHITE) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl

func _add_line(text: String, size: int = 16, color: Color = C_WHITE) -> void:
	right_content.add_child(_make_label(text, size, color))

func _add_spacer(height: int) -> void:
	var s = Control.new()
	s.custom_minimum_size = Vector2(0, height)
	right_content.add_child(s)
