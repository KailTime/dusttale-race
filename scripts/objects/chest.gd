# chest.gd — Shared chest system
# ALL chests in a location share ONE inventory stored in GameManager.
# Any player can open any chest and see/take/store the same items.
#
# FUTURE: Sans sabotage — trap, break
extends Area2D

@export var chest_id: String = "chest_01"

# Starting items — only used the FIRST time this chest is registered.
# Since all chests share inventory, only one chest needs items defined.
@export var starting_items: Array[String] = []

# Chest state — read from GameManager
enum ChestState { CLOSED, OPEN, BROKEN }  # TRAPPED is visual-only, stored separately

var player_nearby: Node   = null
var player_key:    String = ""

# UI
var ui_open:       bool   = false
var left_cursor:   int    = 0
var right_cursor:  int    = 0
var active_side:   String = "right"
var ui_layer:      CanvasLayer = null

var font: FontFile = null
const FONT_PATH = "res://fonts/DeterminationMono.ttf"
const C_BG     = Color(0.04, 0.04, 0.04)
const C_BORDER = Color(1.0,  1.0,  1.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.55, 0.55, 0.55)
const C_RED    = Color(1.0,  0.3,  0.3)
const C_HEART  = Color(1.0,  0.18, 0.18)


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	# Register shared chest inventory in GameManager if not exists
	# Key "shared_chest" is the same for every chest in the location
	var chests = GameManager.get_chests()
	if not chests.has("shared_chest"):
		chests["shared_chest"] = {
			"items":   starting_items.duplicate(),
			"broken":  false,
			"trapped": false,
			"trap_timer": 0.0,
		}

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameManager.state_changed.connect(_sync_visual)
	_sync_visual()


# ════════════════════════════════════════
#  PROXIMITY
# ════════════════════════════════════════
func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("players"):
		return
	player_nearby = body
	player_key    = "human" if body.is_in_group("human") else "sans"
	_update_prompt()


func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("players"):
		return
	if ui_open:
		_close_ui()
	player_nearby = null
	player_key    = ""
	get_tree().call_group("hud", "hide_interact_prompt")


func _update_prompt() -> void:
	var chest = _chest_data()
	if chest["broken"]:
		get_tree().call_group("hud", "show_interact_prompt", "Broken")
	elif chest["trapped"] and player_key == "human":
		get_tree().call_group("hud", "show_interact_prompt", "Open chest  [Z]")  # trap triggers on open
	else:
		get_tree().call_group("hud", "show_interact_prompt", "Open chest  [Z]")


# ════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════
func _process(delta: float) -> void:
	# Tick trap timer
	var chest = _chest_data()
	if chest["trapped"] and chest["trap_timer"] > 0:
		chest["trap_timer"] -= delta
		if chest["trap_timer"] <= 0:
			chest["trapped"] = false
			chest["trap_timer"] = 0.0
			print("[Chest] Trap expired.")

	if ui_open:
		_handle_ui_input()
		return

	if player_nearby and Input.is_action_just_pressed("interact"):
		var c = _chest_data()
		if c["broken"]:
			return  # can't open broken chest
		if c["trapped"] and player_key == "human":
			_trigger_trap()
			return
		_open_ui()


func _handle_ui_input() -> void:
	if Input.is_action_just_pressed("run"):
		_close_ui()
		return

	if Input.is_action_just_pressed("ui_left"):
		active_side = "left"
		_refresh_ui()
	if Input.is_action_just_pressed("ui_right"):
		active_side = "right"
		_refresh_ui()

	if active_side == "left":
		var inv = _player_inv()
		if Input.is_action_just_pressed("ui_down") and inv.size() > 0:
			left_cursor = (left_cursor + 1) % inv.size()
			_refresh_ui()
		if Input.is_action_just_pressed("ui_up") and inv.size() > 0:
			left_cursor = (left_cursor - 1 + inv.size()) % inv.size()
			_refresh_ui()
		if Input.is_action_just_pressed("interact"):
			_transfer_to_chest()
	else:
		var cinv = _chest_inv()
		if Input.is_action_just_pressed("ui_down") and cinv.size() > 0:
			right_cursor = (right_cursor + 1) % cinv.size()
			_refresh_ui()
		if Input.is_action_just_pressed("ui_up") and cinv.size() > 0:
			right_cursor = (right_cursor - 1 + cinv.size()) % cinv.size()
			_refresh_ui()
		if Input.is_action_just_pressed("interact"):
			_transfer_to_player()


# ════════════════════════════════════════
#  TRANSFER
# ════════════════════════════════════════
func _transfer_to_chest() -> void:
	var inv = _player_inv()
	if inv.is_empty() or left_cursor >= inv.size():
		return
	var item_id = inv[left_cursor]
	GameManager.remove_item(player_key, item_id)
	_chest_inv().append(item_id)
	left_cursor = clamp(left_cursor, 0, max(0, _player_inv().size() - 1))
	_refresh_ui()
	print("[Chest] %s stored: %s" % [player_key, item_id])


func _transfer_to_player() -> void:
	var cinv = _chest_inv()
	if cinv.is_empty() or right_cursor >= cinv.size():
		return
	var item_id = cinv[right_cursor]
	cinv.remove_at(right_cursor)
	GameManager.add_item(player_key, item_id)
	right_cursor = clamp(right_cursor, 0, max(0, _chest_inv().size() - 1))
	_refresh_ui()
	print("[Chest] %s took: %s" % [player_key, item_id])


# ════════════════════════════════════════
#  TRAP (placeholder — expand into battle later)
# ════════════════════════════════════════
func _trigger_trap() -> void:
	var chest = _chest_data()
	chest["trapped"] = false
	chest["trap_timer"] = 0.0
	print("[Chest] TRAP triggered on Human! (battle TODO)")
	# TODO: start dodge minigame / deal damage to Human
	_open_ui()


# ════════════════════════════════════════
#  SANS SABOTAGE (stubs — called from future sans.gd interaction)
# ════════════════════════════════════════
func sans_set_trap(duration: float = 30.0) -> void:
	var chest = _chest_data()
	if chest["broken"]:
		return
	chest["trapped"]    = true
	chest["trap_timer"] = duration
	_sync_visual()
	print("[Chest] Sans set a trap! Duration: %.0fs" % duration)

func sans_break() -> void:
	var chest = _chest_data()
	chest["broken"]  = true
	chest["trapped"] = false
	_sync_visual()
	GameManager.emit_signal("state_changed")
	print("[Chest] Sans broke the chest!")


# ════════════════════════════════════════
#  UI
# ════════════════════════════════════════
func _open_ui() -> void:
	ui_open      = true
	left_cursor  = 0
	right_cursor = 0
	active_side  = "right"
	if player_nearby:
		player_nearby.set("menu_open", true)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 6
	get_tree().root.add_child(ui_layer)
	_rebuild_ui()


func _close_ui() -> void:
	ui_open = false
	if is_instance_valid(ui_layer):
		ui_layer.queue_free()
		ui_layer = null
	if player_nearby:
		player_nearby.set("menu_open", false)
	_update_prompt()


func _rebuild_ui() -> void:
	if not is_instance_valid(ui_layer):
		return
	for c in ui_layer.get_children():
		c.queue_free()

	# Overlay
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.5)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(overlay)

	# Title
	_add_floating_label(ui_layer, "— CHEST —", 18, C_WHITE, Vector2(280, 28))
	_add_floating_label(ui_layer, "← → switch    Z transfer    X close", 12, C_DIM, Vector2(160, 54))

	# Left = player inventory
	var p_name = GameManager.world_state[player_key].get("name", player_key)
	_build_panel(Vector2(60, 85), Vector2(240, 290),
		p_name + " (you)", _player_inv(), left_cursor, active_side == "left")

	# Right = shared chest
	var chest_title = "Chest"
	if _chest_data()["trapped"]:
		chest_title = "Chest ⚠"
	_build_panel(Vector2(320, 85), Vector2(240, 290),
		chest_title, _chest_inv(), right_cursor, active_side == "right")


func _build_panel(pos: Vector2, size: Vector2, title: String,
				  items: Array, cursor_idx: int, is_active: bool) -> void:
	var panel = Panel.new()
	panel.position = pos
	panel.custom_minimum_size = size
	var style = StyleBoxFlat.new()
	style.bg_color    = C_BG
	style.border_color = C_BORDER if is_active else C_DIM
	style.set_border_width_all(3 if is_active else 1)
	panel.add_theme_stylebox_override("panel", style)
	ui_layer.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.position = Vector2(12, 12)
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	vbox.add_child(_make_label(title, 15, C_YELLOW if is_active else C_DIM))

	var div = ColorRect.new()
	div.color = C_DIM
	div.custom_minimum_size = Vector2(size.x - 24, 1)
	vbox.add_child(div)

	if items.is_empty():
		vbox.add_child(_make_label("  — Empty —", 13, C_DIM))
	else:
		for i in items.size():
			var d      = GameManager.get_item_data(items[i])
			var label  = d.get("name", items[i])
			var active = (i == cursor_idx and is_active)
			vbox.add_child(_make_label(
				("❤ " if active else "  ") + label,
				14,
				C_YELLOW if active else C_WHITE
			))


func _refresh_ui() -> void:
	_rebuild_ui()


# ════════════════════════════════════════
#  VISUAL SYNC
# ════════════════════════════════════════
func _sync_visual() -> void:
	var chest = _chest_data()
	if chest.is_empty():
		return
	if chest["broken"]:
		modulate = Color(0.3, 0.3, 0.3)   # dark = broken
	elif chest["trapped"]:
		modulate = Color(1.0, 0.5, 0.1)   # orange tint = trapped
	else:
		modulate = Color(1.0, 1.0, 1.0)   # normal


# ════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════
func _chest_data() -> Dictionary:
	var chests = GameManager.get_chests()
	return chests.get("shared_chest", {})

func _chest_inv() -> Array:
	return _chest_data().get("items", [])

func _player_inv() -> Array:
	return GameManager.world_state[player_key]["inventory"]

func _add_floating_label(parent: Node, text: String, size: int,
						  color: Color, pos: Vector2) -> void:
	var lbl = _make_label(text, size, color)
	lbl.position = pos
	parent.add_child(lbl)

func _make_label(text: String, size: int = 14, color: Color = C_WHITE) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl
