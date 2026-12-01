# CMenu.gd — the overworld menu (C), laid out like the classic RPG menu:
#
#   ┌ name ───┐  ┌ ITEM list / STAT sheet ───────────┐
#   │ LV HP G │  │  ♥ Палка                           │
#   └─────────┘  │    Бинт                            │
#   ┌─────────┐  │                                    │
#   │ ♥ ITEM  │  │  USE     INFO     DROP             │
#   │   STAT  │  └────────────────────────────────────┘
#   │   ...   │  ┌ * text after USE / INFO / DROP ─────┐
#   └─────────┘  └────────────────────────────────────┘
#
# Z = choose, X = back, C = close (C is handled by the player scripts).
# Attach to CanvasLayer "CMenu" in World.tscn.
extends CanvasLayer

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const C_WHITE := Color.WHITE
const C_YELLOW := Color(1.0, 0.92, 0.016)
const C_GREY := Color(0.5, 0.5, 0.5)
const C_BLUE := Color(0.4, 0.7, 1.0)
const BORDER := 5

const SUMMARY_RECT := Rect2(48, 40, 236, 150)
const OPTIONS_RECT := Rect2(48, 206, 236, 168)
const MAIN_RECT := Rect2(304, 40, 560, 430)
const DIALOGUE_RECT := Rect2(48, 486, 1056, 140)
const ACTIONS := ["USE", "INFO", "DROP"]

enum Mode { MAIN, ITEMS, ITEM_ACTION, STAT, DIALOGUE }

var is_open := false
var current_player := "human"
var mode := Mode.MAIN
var cursor := 0          # left options
var item_cursor := 0
var action_cursor := 0   # USE / INFO / DROP
var _dialogue_text := ""
var _dialogue_icon: Texture2D
var _dialogue_return := Mode.ITEMS

var font: Font
var _root: Control


func _ready() -> void:
	add_to_group("hud")
	layer = 12  # above the debug overlay (layer 10)
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	GameManager.state_changed.connect(_on_state_changed)


func _on_state_changed() -> void:
	if is_open and mode != Mode.DIALOGUE:
		_clamp_item_cursor()
		_render()


# ════════════════════════════════════════
#  OPEN / CLOSE (called through the "hud" group by human.gd / sans.gd)
# ════════════════════════════════════════
func toggle_human_menu(open: bool) -> void:
	current_player = "human"
	_set_open(open)


func toggle_sans_menu(open: bool) -> void:
	current_player = "sans"
	_set_open(open)


func _set_open(open: bool) -> void:
	is_open = open
	mode = Mode.MAIN
	cursor = 0
	item_cursor = 0
	action_cursor = 0
	_root.visible = open
	_render()


func _close() -> void:
	_set_open(false)
	_notify_player_close()


func _notify_player_close() -> void:
	var path = "Players/Human" if current_player == "human" else "Players/Sans"
	var node = get_parent().get_node_or_null(path) if get_parent() else null
	if node:
		node.menu_open = false


func show_interact_prompt(_text: String) -> void:
	pass


func hide_interact_prompt() -> void:
	pass


# ════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════
# While the menu is open, Z / X must not also open chests or save points.
func _input(event: InputEvent) -> void:
	if is_open and (event.is_action("interact") or event.is_action("run")):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not is_open:
		return
	var ok := Input.is_action_just_pressed("interact")
	var back := Input.is_action_just_pressed("run")
	var up := Input.is_action_just_pressed("ui_up")
	var down := Input.is_action_just_pressed("ui_down")
	var left := Input.is_action_just_pressed("ui_left")
	var right := Input.is_action_just_pressed("ui_right")
	if not (ok or back or up or down or left or right):
		return

	match mode:
		Mode.MAIN:
			var n := _options().size()
			if up: cursor = (cursor - 1 + n) % n
			if down: cursor = (cursor + 1) % n
			if back:
				_close()
				return
			if ok:
				_confirm_main()
				if not is_open:
					return
		Mode.ITEMS:
			var n := _inventory().size()
			if n > 0:
				if up: item_cursor = (item_cursor - 1 + n) % n
				if down: item_cursor = (item_cursor + 1) % n
			if back: mode = Mode.MAIN
			elif ok and n > 0:
				mode = Mode.ITEM_ACTION
				action_cursor = 0
		Mode.ITEM_ACTION:
			if left: action_cursor = (action_cursor - 1 + ACTIONS.size()) % ACTIONS.size()
			if right: action_cursor = (action_cursor + 1) % ACTIONS.size()
			if back: mode = Mode.ITEMS
			elif ok: _do_item_action()
		Mode.STAT:
			if ok or back: mode = Mode.MAIN
		Mode.DIALOGUE:
			if ok or back:
				mode = _dialogue_return
				_clamp_item_cursor()
				if mode == Mode.ITEMS and _inventory().is_empty():
					mode = Mode.MAIN
	_render()


func _options() -> Array:
	if current_player == "human":
		return ["ITEM", "STAT", "BREAK SOUL"]
	return ["ITEM", "STAT", "REST"]


func _confirm_main() -> void:
	match _options()[cursor]:
		"ITEM":
			if not _inventory().is_empty():
				mode = Mode.ITEMS
				_clamp_item_cursor()
		"STAT":
			mode = Mode.STAT
		"BREAK SOUL":
			if not GameManager.has_save:
				_say("* Сохранений ещё нет.\n* Ломать нечего.", null, Mode.MAIN)
				return
			_close()
			GameManager.rollback()
		"REST":
			_close()
			var sans = get_parent().get_node_or_null("Players/Sans") if get_parent() else null
			if sans and sans.has_method("_toggle_rest"):
				sans._toggle_rest()


func _do_item_action() -> void:
	var items := _inventory()
	if item_cursor >= items.size():
		return
	var id: String = items[item_cursor]
	var d := GameManager.get_item_data(id)
	var item_name: String = d.get("name", id)
	match ACTIONS[action_cursor]:
		"USE":
			_say(GameManager.use_item(current_player, id), null, Mode.ITEMS)
		"INFO":
			# The Human gets the narrator's description, Sans his own opinion.
			_say(GameManager.item_description(id, current_player), GameManager.item_icon(id), Mode.ITEMS)
		"DROP":
			if d.get("droppable", true):
				GameManager.remove_item(current_player, id)
				var who := "Ты выбросил" if current_player == "human" else "Санс выбросил"
				_say("* %s: %s." % [who, item_name], null, Mode.ITEMS)
			else:
				_say("* Это нельзя выбросить.", null, Mode.ITEMS)


func _say(text: String, icon: Texture2D, return_to: Mode) -> void:
	_dialogue_text = text
	_dialogue_icon = icon
	_dialogue_return = return_to
	mode = Mode.DIALOGUE


func _inventory() -> Array:
	return GameManager.world_state[current_player].get("inventory", [])


func _clamp_item_cursor() -> void:
	item_cursor = clampi(item_cursor, 0, maxi(0, _inventory().size() - 1))


# ════════════════════════════════════════
#  DRAWING — rebuilt on every change, it's a handful of nodes
# ════════════════════════════════════════
func _render() -> void:
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	if not is_open:
		return
	_render_summary()
	_render_options()
	match mode:
		Mode.ITEMS, Mode.ITEM_ACTION:
			_render_items()
		Mode.STAT:
			_render_stats()
		Mode.DIALOGUE:
			_render_dialogue()


func _render_summary() -> void:
	var p: Dictionary = GameManager.world_state[current_player]
	var box := _box(SUMMARY_RECT)
	_text(box, p.get("name", "Sans" if current_player == "sans" else "Chara"), Vector2(20, 12), 26)
	_text(box, "LV  %d" % p.get("lv", 1), Vector2(20, 54), 20)
	_text(box, "HP  %d/%d" % [p.get("hp", 0), p.get("hp_max", 0)], Vector2(20, 80), 20)
	_text(box, "G   %d" % p.get("gold", 0), Vector2(20, 106), 20)


func _render_options() -> void:
	var box := _box(OPTIONS_RECT)
	var options := _options()
	for i in options.size():
		var y := 22 + i * 46
		var col := C_WHITE
		if options[i] == "ITEM" and _inventory().is_empty():
			col = C_GREY
		_text(box, options[i], Vector2(52, y), 26, col)
		if mode == Mode.MAIN and i == cursor:
			_soul(box, Vector2(20, y + 8))


func _render_items() -> void:
	var box := _box(MAIN_RECT)
	var items := _inventory()
	var p: Dictionary = GameManager.world_state[current_player]
	for i in items.size():
		var y := 26 + i * 40
		var d := GameManager.get_item_data(items[i])
		_text(box, d.get("name", items[i]), Vector2(60, y), 24)
		if p.get("weapon", "") == items[i] or p.get("armor", "") == items[i]:
			_text(box, "[E]", Vector2(440, y + 2), 20, C_GREY)
		if mode == Mode.ITEMS and i == item_cursor:
			_soul(box, Vector2(26, y + 8))
	var row_y := MAIN_RECT.size.y - 62
	for a in ACTIONS.size():
		var x := 60 + a * 170
		_text(box, ACTIONS[a], Vector2(x, row_y), 24)
		if mode == Mode.ITEM_ACTION and a == action_cursor:
			_soul(box, Vector2(x - 34, row_y + 8))


func _render_stats() -> void:
	var p: Dictionary = GameManager.world_state[current_player]
	var box := _box(MAIN_RECT)
	_text(box, '"%s"' % p.get("name", "Sans"), Vector2(32, 24), 26)
	_text(box, "LV  %d" % p.get("lv", 1), Vector2(32, 84), 22)
	_text(box, "HP  %d / %d" % [p.get("hp", 0), p.get("hp_max", 0)], Vector2(32, 116), 22)

	var w_id: String = p.get("weapon", "")
	var a_id: String = p.get("armor", "")
	var w_bonus: int = GameManager.get_item_data(w_id).get("at_bonus", 0)
	var a_bonus: int = GameManager.get_item_data(a_id).get("df_bonus", 0)
	_text(box, "AT  %d (%d)" % [p.get("at", 0), w_bonus], Vector2(32, 176), 22)
	_text(box, "DF  %d (%d)" % [p.get("df", 0), a_bonus], Vector2(32, 208), 22)
	_text(box, "EXP: %d" % p.get("exp", 0), Vector2(300, 176), 22)
	_text(box, "NEXT: %d" % maxi(0, p.get("exp_next", 0) - p.get("exp", 0)), Vector2(300, 208), 22)

	_text(box, "WEAPON: %s" % GameManager.get_item_data(w_id).get("name", "—"), Vector2(32, 268), 22)
	_text(box, "ARMOR:  %s" % GameManager.get_item_data(a_id).get("name", "—"), Vector2(32, 300), 22)
	_text(box, "GOLD: %d" % p.get("gold", 0), Vector2(32, 360), 22)
	if current_player == "sans":
		# Stamina is Sans's visible resource. His madness stays hidden on purpose.
		_text(box, "STAMINA: %d/%d" % [roundi(p.get("stamina", 0.0)), roundi(p.get("stamina_max", 100.0))],
			Vector2(300, 360), 22, C_BLUE)


func _render_dialogue() -> void:
	var box := _box(DIALOGUE_RECT)
	var x := 32.0
	if _dialogue_icon:
		var icon := TextureRect.new()
		icon.texture = _dialogue_icon
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.position = Vector2(28, 38)
		icon.size = Vector2(64, 64)
		box.add_child(icon)
		x = 116.0
	var lbl := _text(box, _dialogue_text, Vector2(x, 20), 24)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size = Vector2(DIALOGUE_RECT.size.x - x - 24, DIALOGUE_RECT.size.y - 30)


# ── building blocks ──

func _box(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = C_WHITE
	style.set_border_width_all(BORDER)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	return panel


func _text(parent: Control, text: String, pos: Vector2, size: int, color: Color = C_WHITE) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	parent.add_child(lbl)
	return lbl


func _soul(parent: Control, pos: Vector2) -> void:
	var soul := SoulCursor.make(current_player, 16)
	soul.position = pos
	parent.add_child(soul)
