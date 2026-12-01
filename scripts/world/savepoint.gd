# savepoint.gd — Attach to SavePoint (Area2D)
extends Area2D

var player_nearby: Node = null
var is_glowing:    bool = false
var pulse_time:    float = 0.0

var ui_open:    bool = false
var ui_layer:   CanvasLayer = null
var cursor:     int  = 0
var start_time: float = 0.0

var font: FontFile = null
const FONT_PATH = "res://fonts/DeterminationMono.otf"
const C_BG    = Color(0.04, 0.04, 0.04)
const C_BORDER = Color(1.0, 1.0, 1.0)
const C_WHITE  = Color(1.0, 1.0, 1.0)
const C_DIM    = Color(0.55, 0.55, 0.55)
const C_HEART  = Color(1.0, 0.18, 0.18)
const C_SAVED  = Color(0.4, 1.0, 0.4)
# The save point starts counting the monsters left once fewer than this remain.
const COUNTER_FROM := 10

# Chara's flavor text per LV
const FLAVOR_TEXT = {
	1: ["No preamble.", "You are filled with d҈e҈t҈e҉r̷m҉i̶n̸a҈t̸i̸o҉n̶.", "You're hesitating."],
	2: [":)", "Keep going, partner."],
	3: ["We're faster.", "The bones turned out to be too heavy."],
	4: ["Got a bone stuck in your throat?", "Lazy bag of bones."],
}


func _ready() -> void:
	add_to_group("savepoint")
	set_collision_mask_value(2, true)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	start_time = Time.get_ticks_msec() / 1000.0
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("human"):  # Sans cannot see or use save points
		player_nearby = body
		is_glowing    = true
		get_tree().call_group("hud", "show_interact_prompt", "[Z] Save")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("human"):  # Sans cannot see or use save points
		if ui_open: _close_ui()
		player_nearby = null
		is_glowing    = false
		get_tree().call_group("hud", "hide_interact_prompt")


func _process(delta: float) -> void:
	# Hide visually from Sans
	visible = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	
	pulse_time += delta
	if is_glowing and not ui_open:
		var pulse = (sin(pulse_time * 3.0) + 1.0) / 2.0
		modulate = Color(1.0, 1.0, 0.6 + pulse * 0.4)
	elif not ui_open:
		modulate = Color(1.0, 1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not ui_open and player_nearby and event.is_action_pressed("interact"):
		# Only open if Human is currently controlled
		if GameManager.controlled_player == GameManager.PlayerType.HUMAN:
			_open_ui()
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not ui_open: return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.is_action("ui_left") or event.is_action("ui_right"):
		cursor = 1 - cursor
		_refresh_ui()
	elif event.is_action("interact"):
		if cursor == 0: _do_save()
		else: _close_ui()
	elif event.is_action("run"):
		_close_ui()
	get_viewport().set_input_as_handled()


func _do_save() -> void:
	GameManager.save_game()
	_refresh_ui(true)
	await get_tree().create_timer(1.2).timeout
	if ui_open: _refresh_ui(false)


func _open_ui() -> void:
	ui_open = true
	cursor  = 0
	if player_nearby: player_nearby.set("menu_open", true)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 8
	get_tree().root.add_child(ui_layer)
	_refresh_ui()
	get_tree().call_group("hud", "hide_interact_prompt")


func _close_ui() -> void:
	ui_open = false
	if is_instance_valid(ui_layer):
		ui_layer.queue_free()
		ui_layer = null
	if player_nearby:
		player_nearby.set("menu_open", false)
		get_tree().call_group("hud", "show_interact_prompt", "[Z] Save")


func _refresh_ui(saved_flash: bool = false) -> void:
	if not is_instance_valid(ui_layer): return
	for c in ui_layer.get_children(): c.queue_free()

	var h        = GameManager.get_human()
	var lv       = h["lv"]
	var flavor   = _get_flavor(lv)
	var left     = monsters_left()
	if left >= 0 and left < COUNTER_FROM:
		flavor = "Никого не осталось." if left == 0 else "Осталось монстров: %d." % left
	if saved_flash:
		var heal_cap = GameManager.get_human_save_heal_cap()
		var max_hp = h.get("hp_max", 20)
		if heal_cap < max_hp:
			flavor = "ОЗ восстановлены лишь до %d/%d.\nЧужая воля забирает решимость..." % [h["hp"], max_hp]
		else:
			flavor = "ОЗ полностью восстановлены."
	var viewport = get_viewport().get_visible_rect().size

	# Panel height depends on whether we have flavor text
	var panel_h  = 148.0
	var panel_w  = 480.0

	var panel = Panel.new()
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.position = Vector2((viewport.x - panel_w) / 2.0, (viewport.y - panel_h) / 2.0)
	var style = StyleBoxFlat.new()
	style.bg_color    = C_BG
	style.border_color = C_BORDER
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	ui_layer.add_child(panel)

	# ── Row 1: Name box | LV | Time ──
	var top = HBoxContainer.new()
	top.position = Vector2(16, 14)
	top.add_theme_constant_override("separation", 0)
	panel.add_child(top)

	var name_box = _outlined_box(Vector2(110, 32))
	top.add_child(name_box)
	var name_lbl = _make_label(h.get("name", "Chara"), 16, C_SAVED if saved_flash else C_WHITE)
	name_lbl.position = Vector2(8, 6)
	name_box.add_child(name_lbl)

	_spacer(top, 16)
	top.add_child(_make_label("LV %d" % lv, 16, C_WHITE))
	_spacer(top, 24)
	top.add_child(_make_label(_format_time(), 16, C_WHITE))

	# ── Row 2: dashes ──
	var dash = _make_label("——", 14, C_DIM)
	dash.position = Vector2(16, 52)
	panel.add_child(dash)

	# ── Row 3: Flavor text ──
	var flavor_lbl = _make_label(flavor, 14, C_DIM)
	flavor_lbl.position = Vector2(16, 70)
	panel.add_child(flavor_lbl)

	# ── Row 4: Save | Return ──
	var btn_row = HBoxContainer.new()
	btn_row.position = Vector2(16, 96)
	btn_row.add_theme_constant_override("separation", 48)
	panel.add_child(btn_row)

	_add_btn(btn_row, "Save",   cursor == 0)
	_add_btn(btn_row, "Return", cursor == 1)

	# ── Row 5: Hint (small, bottom) ──
	var hint = _make_label("← → select    Z confirm    X close", 10, Color(0.35, 0.35, 0.35))
	hint.position = Vector2(16, 126)
	panel.add_child(hint)


func _add_btn(parent: Node, label: String, active: bool) -> void:
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	parent.add_child(hbox)
	if active:
		var p_key = "human" if (GameManager.controlled_player == GameManager.PlayerType.HUMAN) else "sans"
		var soul = SoulCursor.make_small(p_key, 12)
		hbox.add_child(soul)
	else:
		var sp = Control.new()
		sp.custom_minimum_size = Vector2(12, 0)
		hbox.add_child(sp)
	hbox.add_child(_make_label(label, 15, C_WHITE if active else C_DIM))


# Monsters still alive in the whole location (-1 if the World can't tell).
func monsters_left() -> int:
	var world = get_tree().get_first_node_in_group("world")
	if world and world.has_method("monsters_left"):
		return world.monsters_left()
	return -1


func _get_flavor(lv: int) -> String:
	# Clamp to max defined level, pick random from that level's list
	var max_lv = 1
	for k in FLAVOR_TEXT.keys():
		if k <= lv and k > max_lv:
			max_lv = k
	if lv < 1: max_lv = 1
	var options: Array = FLAVOR_TEXT.get(max_lv, ["You are filled with determination."])
	# Deterministic pick based on save count so it doesn't change mid-session
	var idx = GameManager.world_state.get("save_count", 0) % options.size()
	return options[idx]


func _format_time() -> String:
	var elapsed = int(Time.get_ticks_msec() / 1000.0 - start_time)
	var h = elapsed / 3600
	var m = (elapsed % 3600) / 60
	var s = elapsed % 60
	return "%d:%02d:%02d" % [h, m, s] if h > 0 else "%d:%02d" % [m, s]


func _outlined_box(size: Vector2) -> Panel:
	var p = Panel.new()
	p.custom_minimum_size = size
	var style = StyleBoxFlat.new()
	style.bg_color    = C_BG
	style.border_color = C_BORDER
	style.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", style)
	return p


func _spacer(parent: Node, w: int) -> void:
	var s = Control.new()
	s.custom_minimum_size = Vector2(w, 0)
	parent.add_child(s)


func _make_label(text: String, size: int = 15, color: Color = C_WHITE) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font: lbl.add_theme_font_override("font", font)
	return lbl
