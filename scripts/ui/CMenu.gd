# CMenu.gd — Undertale-style side menu
# HOW TO ADD TO YOUR GAME:
#   1. In World.tscn, add a new child node: CanvasLayer (name it "CMenu")
#   2. Attach this script to it
#   3. Done — no other setup needed

extends CanvasLayer

# ── Font path — put DeterminationMono.otf in res://fonts/ ──
const FONT_PATH = "res://fonts/DeterminationMono.otf"

# ── Colors (Undertale palette) ──
const COLOR_BG        = Color(0.04, 0.04, 0.04)   # near-black
const COLOR_BORDER    = Color(1.0,  1.0,  1.0)    # white border
const COLOR_TEXT      = Color(1.0,  1.0,  1.0)    # white text
const COLOR_TEXT_DIM  = Color(0.6,  0.6,  0.6)    # grey
const COLOR_YELLOW    = Color(1.0,  0.92, 0.016)  # Undertale yellow (selected)
const COLOR_RED       = Color(1.0,  0.2,  0.2)    # danger / break soul
const COLOR_BLUE      = Color(0.2,  0.6,  1.0)    # Sans color

# ── Layout ──
const PANEL_WIDTH  = 280
const PANEL_HEIGHT = 400
const MARGIN       = 16
const SLIDE_SPEED  = 0.18   # seconds to open/close

# ── State ──
var is_open:        bool = false
var current_player: String = "human"   # "human" or "sans"
var current_tab:    int  = 0           # 0=STAT  1=ITEM
var selected_item:  int  = 0           # for inventory cursor

# ── Nodes built in _ready ──
var panel:          Panel
var tween:          Tween
var font:           FontFile

# Content labels
var lbl_name:       Label
var lbl_lv:         Label
var lbl_hp:         Label
var lbl_exp:        Label
var lbl_next:       Label
var lbl_extra:      Label   # stamina/stress for Sans
var lbl_weapon:     Label
var lbl_armor:      Label

# Tab buttons
var btn_stat:       Button
var btn_item:       Button

# Action button
var btn_action:     Button  # BREAK SOUL / REST

# Inventory container
var inv_container:  VBoxContainer
var inv_cursor:     int = 0


# ════════════════════════════════════════════
#  READY — build everything in code
# ════════════════════════════════════════════
func _ready() -> void:
	add_to_group("hud")
	layer = 5

	# Load font if available
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	# ── Root panel ──
	panel = Panel.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	panel.position = Vector2(-PANEL_WIDTH - 10, 60)   # hidden off-screen left

	# Style — black with white border
	var style = StyleBoxFlat.new()
	style.bg_color = COLOR_BG
	style.border_color = COLOR_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	# ── Tab row ──
	var tab_row = HBoxContainer.new()
	tab_row.position = Vector2(MARGIN, MARGIN)
	tab_row.add_theme_constant_override("separation", 24)
	panel.add_child(tab_row)

	btn_stat = _make_tab_button("STAT")
	btn_item = _make_tab_button("ITEM")
	tab_row.add_child(btn_stat)
	tab_row.add_child(btn_item)
	btn_stat.pressed.connect(func(): _set_tab(0))
	btn_item.pressed.connect(func(): _set_tab(1))

	# ── Divider line ──
	var divider = ColorRect.new()
	divider.color = COLOR_BORDER
	divider.size = Vector2(PANEL_WIDTH - MARGIN * 2, 2)
	divider.position = Vector2(MARGIN, 48)
	panel.add_child(divider)

	# ── STAT content ──
	var stat_box = VBoxContainer.new()
	stat_box.name = "StatBox"
	stat_box.position = Vector2(MARGIN, 60)
	stat_box.add_theme_constant_override("separation", 6)
	panel.add_child(stat_box)

	lbl_name   = _make_label("", 20, COLOR_YELLOW)
	lbl_lv     = _make_label("")
	lbl_hp     = _make_label("")
	lbl_exp    = _make_label("")
	lbl_next   = _make_label("")
	lbl_extra  = _make_label("", 14, COLOR_BLUE)
	lbl_weapon = _make_label("", 14, COLOR_TEXT_DIM)
	lbl_armor  = _make_label("", 14, COLOR_TEXT_DIM)

	for lbl in [lbl_name, lbl_lv, lbl_hp, lbl_exp, lbl_next, lbl_extra, lbl_weapon, lbl_armor]:
		stat_box.add_child(lbl)

	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	stat_box.add_child(spacer)

	# Action button (BREAK SOUL / REST)
	btn_action = Button.new()
	btn_action.custom_minimum_size = Vector2(PANEL_WIDTH - MARGIN * 2, 36)
	_style_action_button(btn_action, COLOR_RED)
	btn_action.pressed.connect(_on_action_pressed)
	stat_box.add_child(btn_action)

	# ── ITEM content ──
	var item_box = VBoxContainer.new()
	item_box.name = "ItemBox"
	item_box.position = Vector2(MARGIN, 60)
	item_box.add_theme_constant_override("separation", 8)
	panel.add_child(item_box)

	var item_header = _make_label("ITEM", 16, COLOR_YELLOW)
	item_box.add_child(item_header)

	inv_container = VBoxContainer.new()
	inv_container.add_theme_constant_override("separation", 4)
	item_box.add_child(inv_container)

	# Connect to GameManager
	GameManager.state_changed.connect(_refresh)
	GameManager.player_switched.connect(_on_player_switched)

	_set_tab(0)
	_refresh()


# ════════════════════════════════════════════
#  OPEN / CLOSE
# ════════════════════════════════════════════
func toggle_human_menu(open: bool) -> void:
	current_player = "human"
	_set_open(open)

func toggle_sans_menu(open: bool) -> void:
	current_player = "sans"
	_set_open(open)

func _set_open(open: bool) -> void:
	is_open = open
	_refresh()

	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

	var target_x = 10.0 if open else -PANEL_WIDTH - 10.0
	tween.tween_property(panel, "position:x", target_x, SLIDE_SPEED)


# ════════════════════════════════════════════
#  TABS
# ════════════════════════════════════════════
func _set_tab(tab: int) -> void:
	current_tab = tab

	# Highlight active tab
	_set_tab_active(btn_stat, tab == 0)
	_set_tab_active(btn_item, tab == 1)

	# Show/hide content
	panel.get_node("StatBox").visible = (tab == 0)
	panel.get_node("ItemBox").visible = (tab == 1)

	if tab == 1:
		_refresh_inventory()


# ════════════════════════════════════════════
#  REFRESH — update all labels from GameManager
# ════════════════════════════════════════════
func _refresh() -> void:
	if not is_open:
		return

	if current_player == "human":
		var h = GameManager.get_human()
		lbl_name.text   = "* Chara"
		lbl_lv.text     = "LV   %d" % h["lv"]
		lbl_hp.text     = "HP   %d / %d" % [h["hp"], h["hp_max"]]
		lbl_exp.text    = "EXP  %d" % h["exp"]
		lbl_next.text   = "NEXT %d" % h["exp_next"]
		lbl_extra.text  = ""
		lbl_weapon.text = "WEAPON: Knife"
		lbl_armor.text  = "ARMOR:  Locket"
		btn_action.text = "BREAK SOUL"
		_style_action_button(btn_action, COLOR_RED)
		lbl_extra.visible = false

	else:
		var s = GameManager.get_sans()
		lbl_name.text   = "* Sans"
		lbl_lv.text     = "LV   %d" % s["lv"]
		lbl_hp.text     = "HP   %d / %d" % [s["hp"], s["hp_max"]]
		lbl_exp.text    = "EXP  %d" % s["exp"]
		lbl_next.text   = "NEXT %d" % s["exp_next"]
		lbl_extra.visible = true
		lbl_extra.text  = (
			"STAMINA  %.0f / %.0f\nSTRESS   %.0f / %.0f" %
			[s["stamina"], s["stamina_max"], s["stress"], s["stress_max"]]
		)
		lbl_weapon.text = "WEAPON: Blaster"
		lbl_armor.text  = "ARMOR:  Jacket"
		btn_action.text = "REST"
		_style_action_button(btn_action, COLOR_BLUE)
		lbl_extra.visible = true

	if current_tab == 1:
		_refresh_inventory()


func _refresh_inventory() -> void:
	for child in inv_container.get_children():
		child.queue_free()

	var items: Array = []
	if current_player == "human":
		items = GameManager.get_human()["inventory"]
	else:
		items = GameManager.get_sans().get("inventory", [])

	if items.is_empty():
		var empty_lbl = _make_label("  — Empty —", 14, COLOR_TEXT_DIM)
		inv_container.add_child(empty_lbl)
		return

	for i in items.size():
		var row = _make_label(("  > " if i == inv_cursor else "    ") + items[i], 14)
		inv_container.add_child(row)


# ════════════════════════════════════════════
#  ACTION BUTTONS
# ════════════════════════════════════════════
func _on_action_pressed() -> void:
	if current_player == "human":
		# BREAK SOUL = reset to last save
		if not GameManager.has_save:
			print("[CMenu] No save yet.")
			return
		_set_open(false)
		# Notify Human to close menu
		var human = get_tree().root.get_node_or_null("World/Players/Human")
		if human:
			human.menu_open = false
		GameManager.reset_to_save()
	else:
		# REST = toggle Sans resting
		_set_open(false)
		var sans = get_tree().root.get_node_or_null("World/Players/Sans")
		if sans and sans.has_method("_toggle_rest"):
			sans.menu_open = false
			sans._toggle_rest()


func _on_player_switched() -> void:
	# If menu was open for wrong player, close it
	if is_open:
		_set_open(false)


# ════════════════════════════════════════════
#  HELPERS — build styled nodes
# ════════════════════════════════════════════
func _make_label(text: String, size: int = 15, color: Color = COLOR_TEXT) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", size)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl


func _make_tab_button(text: String) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.flat = true
	btn.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT)
	btn.add_theme_font_size_override("font_size", 15)
	if font:
		btn.add_theme_font_override("font", btn.get_theme_font("font"))
	return btn


func _set_tab_active(btn: Button, active: bool) -> void:
	btn.add_theme_color_override(
		"font_color",
		COLOR_YELLOW if active else COLOR_TEXT_DIM
	)


func _style_action_button(btn: Button, color: Color) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(color.r * 0.3, color.g * 0.3, color.b * 0.3)
	style.border_color = color
	style.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", style)

	var style_hover = style.duplicate()
	style_hover.bg_color = Color(color.r * 0.5, color.g * 0.5, color.b * 0.5)
	btn.add_theme_stylebox_override("hover", style_hover)

	btn.add_theme_color_override("font_color", color)
	btn.add_theme_font_size_override("font_size", 16)
	if font:
		btn.add_theme_font_override("font", font)
