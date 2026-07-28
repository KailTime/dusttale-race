# CMenu.gd — Undertale-style C menu
# Attach to a CanvasLayer node named "CMenu" in World.tscn
extends CanvasLayer

const FONT_PATH = "res://fonts/DeterminationMono.ttf"

const C_BG     = Color(0.04, 0.04, 0.04)
const C_BORDER = Color(1.0,  1.0,  1.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.55, 0.55, 0.55)
const C_BLUE   = Color(0.4,  0.7,  1.0)
const C_RED    = Color(1.0,  0.3,  0.3)
const C_HEART  = Color(1.0,  0.18, 0.18)

# ── State ──
var is_open:        bool   = false
var current_player: String = "human"
var cursor:         int    = 0
var right_open:     bool   = false

# Item submenu state
var item_cursor:    int    = 0
var item_action_cursor: int = 0
var item_action_open: bool = false
# item_action_open = true means we're showing Use/Drop/Info/Back for an item

var font: FontFile = null

var left_box:      Panel
var right_box:     Panel
var option_labels: Array = []
var right_content: VBoxContainer
var heart_label:   Label


# ════════════════════════════════════════
#  OPTIONS per player
# ════════════════════════════════════════
func _get_options() -> Array:
	if current_player == "human":
		return ["ITEM", "STAT", "BREAK\nSOUL"]
	else:
		return ["ITEM", "STAT", "REST"]


# ════════════════════════════════════════
#  READY
# ════════════════════════════════════════
func _ready() -> void:
	add_to_group("hud")
	layer = 5

	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	# Left box
	left_box = _make_panel(Vector2(140, 200))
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

	# Heart
	heart_label = _make_label("❤", 18, C_HEART)
	heart_label.visible = false
	add_child(heart_label)

	# Right box
	right_box = _make_panel(Vector2(380, 340))
	right_box.position = Vector2(175, 40)
	right_box.visible = false
	add_child(right_box)

	right_content = VBoxContainer.new()
	right_content.position = Vector2(20, 20)
	right_content.add_theme_constant_override("separation", 8)
	right_box.add_child(right_content)

	GameManager.state_changed.connect(_on_state_changed)


func _on_state_changed() -> void:
	if right_open:
		_refresh_right()


# ════════════════════════════════════════
#  OPEN / CLOSE
# ════════════════════════════════════════
func toggle_human_menu(open: bool) -> void:
	current_player = "human"
	_set_open(open)

func toggle_sans_menu(open: bool) -> void:
	current_player = "sans"
	_set_open(open)

func _set_open(open: bool) -> void:
	is_open       = open
	cursor        = 0
	right_open    = false
	item_cursor   = 0
	item_action_open = false
	right_box.visible  = false
	left_box.visible   = open
	heart_label.visible = open
	if open:
		_refresh_left()


# ════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════
func _process(_delta: float) -> void:
	if not is_open:
		return

	# X / run = back
	if Input.is_action_just_pressed("run"):
		_go_back()
		return

	if item_action_open:
		_input_item_action()
	elif right_open and _get_options()[cursor] == "ITEM":
		_input_item_list()
	elif not right_open:
		_input_left()
	# STAT right box is read-only, no input needed


func _input_left() -> void:
	var options = _get_options()
	if Input.is_action_just_pressed("ui_down"):
		cursor = (cursor + 1) % options.size()
		_refresh_left()
	if Input.is_action_just_pressed("ui_up"):
		cursor = (cursor - 1 + options.size()) % options.size()
		_refresh_left()
	if Input.is_action_just_pressed("interact"):
		_confirm_left()


func _input_item_list() -> void:
	var items = _current_inventory()
	if items.is_empty():
		return
	if Input.is_action_just_pressed("ui_down"):
		item_cursor = (item_cursor + 1) % items.size()
		_show_items()
	if Input.is_action_just_pressed("ui_up"):
		item_cursor = (item_cursor - 1 + items.size()) % items.size()
		_show_items()
	if Input.is_action_just_pressed("interact"):
		item_action_cursor = 0
		item_action_open   = true
		_show_item_action()


func _input_item_action() -> void:
	var actions = _get_item_actions()
	if Input.is_action_just_pressed("ui_down"):
		item_action_cursor = (item_action_cursor + 1) % actions.size()
		_show_item_action()
	if Input.is_action_just_pressed("ui_up"):
		item_action_cursor = (item_action_cursor - 1 + actions.size()) % actions.size()
		_show_item_action()
	if Input.is_action_just_pressed("interact"):
		_confirm_item_action()


func _go_back() -> void:
	if item_action_open:
		item_action_open = false
		_show_items()
	elif right_open:
		right_open = false
		right_box.visible = false
	else:
		_set_open(false)
		_notify_player_close()


# ════════════════════════════════════════
#  LEFT BOX
# ════════════════════════════════════════
func _refresh_left() -> void:
	var options = _get_options()
	for i in option_labels.size():
		var lbl: Label = option_labels[i]
		lbl.text = options[i] if i < options.size() else ""
		lbl.add_theme_color_override("font_color", C_YELLOW if i == cursor else C_WHITE)

	# Position heart
	if cursor < option_labels.size():
		var sel: Label = option_labels[cursor]
		heart_label.position = Vector2(
			left_box.position.x + 4,
			left_box.position.y + 16 + cursor * (18 + 18) + 1
		)


# ════════════════════════════════════════
#  LEFT CONFIRM
# ════════════════════════════════════════
func _confirm_left() -> void:
	var options = _get_options()
	match options[cursor]:
		"ITEM":
			right_open = true
			right_box.visible = true
			item_cursor = 0
			_show_items()
		"STAT":
			right_open = true
			right_box.visible = true
			_show_stats()
		"BREAK\nSOUL":
			if not GameManager.has_save:
				right_open = true
				right_box.visible = true
				_show_message("No save reached yet.\nYou cannot reset.")
				return
			_set_open(false)
			_notify_player_close()
			GameManager.reset_to_save()
			get_tree().call_group("world", "on_reset")
		"REST":
			_set_open(false)
			_notify_player_close()
			var sans = get_tree().root.get_node_or_null("World/Players/Sans")
			if sans and sans.has_method("_toggle_rest"):
				sans._toggle_rest()


# ════════════════════════════════════════
#  RIGHT BOX — STAT
# ════════════════════════════════════════
func _show_stats() -> void:
	_clear_right()
	if current_player == "human":
		var h = GameManager.get_human()
		_add_line('"%s"' % h.get("name", "Chara"), 20, C_YELLOW)
		_add_spacer(6)
		_add_line("LV  %d" % h["lv"])
		_add_line("HP  %d / %d" % [h["hp"], h["hp_max"]])
		_add_spacer(6)
		_add_line("AT  %d (%d)" % [h["at"], GameManager.get_equipped_at("human")], 15)
		_add_line("DF  %d (%d)" % [h["df"], GameManager.get_equipped_df("human")], 15)
		_add_spacer(6)
		_add_line("EXP:   %d" % h["exp"])
		_add_line("NEXT:  %d" % h["exp_next"])
		_add_spacer(6)
		var w = GameManager.get_item_data(h.get("weapon","")).get("name","Nothing")
		var a = GameManager.get_item_data(h.get("armor","")).get("name","Nothing")
		_add_line("WEAPON: " + w, 14, C_DIM)
		_add_line("ARMOR:  " + a, 14, C_DIM)
	else:
		var s = GameManager.get_sans()
		_add_line('"Sans"', 20, C_YELLOW)
		_add_spacer(6)
		_add_line("LV  %d" % s["lv"])
		_add_line("HP  %d / %d" % [s["hp"], s["hp_max"]])
		_add_spacer(6)
		_add_line("EXP:   %d" % s["exp"])
		_add_line("NEXT:  %d" % s["exp_next"])
		_add_spacer(6)
		_add_line("STAMINA  %.0f / %.0f" % [s["stamina"], s["stamina_max"]], 14, C_BLUE)
		_add_line("STRESS   %.0f / %.0f" % [s["stress"],  s["stress_max"]],  14, C_RED)


# ════════════════════════════════════════
#  RIGHT BOX — ITEM LIST
# ════════════════════════════════════════
func _show_items() -> void:
	_clear_right()
	_add_line("ITEM", 17, C_YELLOW)
	_add_spacer(4)

	var items = _current_inventory()
	if items.is_empty():
		_add_line("  — Empty —", 14, C_DIM)
		return

	for i in items.size():
		var item_data = GameManager.get_item_data(items[i])
		var item_name = item_data.get("name", items[i])
		var prefix    = "❤ " if i == item_cursor else "  "
		var color     = C_YELLOW if i == item_cursor else C_WHITE
		_add_line(prefix + item_name, 15, color)

	# Show description of selected item below
	if item_cursor < items.size():
		_add_spacer(8)
		var sel_data = GameManager.get_item_data(items[item_cursor])
		_add_line(sel_data.get("description", ""), 13, C_DIM)


# ════════════════════════════════════════
#  RIGHT BOX — ITEM ACTION (Use / Drop / Back)
# ════════════════════════════════════════
func _get_item_actions() -> Array:
	var items    = _current_inventory()
	if item_cursor >= items.size():
		return ["Back"]
	var item_id  = items[item_cursor]
	var item_data = GameManager.get_item_data(item_id)
	var actions  = []
	match item_data.get("type", ""):
		"consumable": actions = ["Use", "Drop", "Info", "Back"]
		"weapon":     actions = ["Equip", "Drop", "Info", "Back"]
		"armor":      actions = ["Equip", "Drop", "Info", "Back"]
		_:            actions = ["Info", "Back"]
	return actions


func _show_item_action() -> void:
	_clear_right()
	var items = _current_inventory()
	if item_cursor >= items.size():
		return

	var item_id   = items[item_cursor]
	var item_data = GameManager.get_item_data(item_id)
	_add_line(item_data.get("name", item_id), 18, C_YELLOW)
	_add_spacer(6)

	var actions = _get_item_actions()
	for i in actions.size():
		var color  = C_YELLOW if i == item_action_cursor else C_WHITE
		var prefix = "❤ " if i == item_action_cursor else "  "
		_add_line(prefix + actions[i], 16, color)


func _confirm_item_action() -> void:
	var items    = _current_inventory()
	if item_cursor >= items.size():
		return
	var item_id  = items[item_cursor]
	var actions  = _get_item_actions()
	var action   = actions[item_action_cursor]

	match action:
		"Use", "Equip":
			GameManager.use_item(current_player, item_id)
			item_action_open = false
			item_cursor      = clamp(item_cursor, 0, _current_inventory().size() - 1)
			_show_items()
		"Drop":
			if GameManager.get_item_data(item_id).get("droppable", true):
				GameManager.remove_item(current_player, item_id)
				item_action_open = false
				item_cursor      = clamp(item_cursor, 0, max(0, _current_inventory().size() - 1))
				_show_items()
		"Info":
			item_action_open = false
			_show_items()   # description already shown in item list
		"Back":
			item_action_open = false
			_show_items()


# ════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════
func _current_inventory() -> Array:
	if current_player == "human":
		return GameManager.get_human()["inventory"]
	else:
		return GameManager.get_sans().get("inventory", [])


func _refresh_right() -> void:
	if not right_open:
		return
	var options = _get_options()
	match options[cursor]:
		"STAT": _show_stats()
		"ITEM":
			if item_action_open:
				_show_item_action()
			else:
				_show_items()


func _show_message(msg: String) -> void:
	_clear_right()
	_add_line(msg, 15, C_WHITE)


func _notify_player_close() -> void:
	if current_player == "human":
		var h = get_tree().root.get_node_or_null("World/Players/Human")
		if h: h.menu_open = false
	else:
		var s = get_tree().root.get_node_or_null("World/Players/Sans")
		if s: s.menu_open = false


func _clear_right() -> void:
	for child in right_content.get_children():
		child.queue_free()


func _add_line(text: String, size: int = 15, color: Color = C_WHITE) -> void:
	right_content.add_child(_make_label(text, size, color))


func _add_spacer(h: int) -> void:
	var s = Control.new()
	s.custom_minimum_size = Vector2(0, h)
	right_content.add_child(s)


func _make_panel(size: Vector2) -> Panel:
	var p = Panel.new()
	p.custom_minimum_size = size
	var style = StyleBoxFlat.new()
	style.bg_color = C_BG
	style.border_color = C_BORDER
	style.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", style)
	return p


func _make_label(text: String, size: int = 15, color: Color = C_WHITE) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl


# Called by objects in the world
func show_interact_prompt(text: String) -> void:
	pass  # will add HUD prompt later

func hide_interact_prompt() -> void:
	pass
