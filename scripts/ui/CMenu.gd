# CMenu.gd — The "C" side menu, Undertale-style
# Attach to a CanvasLayer that slides in from the left
# This node handles BOTH human and sans menus — shows different content per player
extends CanvasLayer

# ──────────────────────────────────────────
#  Nodes (build these in CMenu.tscn)
# ──────────────────────────────────────────
@onready var panel:           Control = $SlidePanel
@onready var tab_stats:       Button  = $SlidePanel/Tabs/BtnStats
@onready var tab_inventory:   Button  = $SlidePanel/Tabs/BtnInventory
@onready var content_stats:   Control = $SlidePanel/Content/Stats
@onready var content_inv:     Control = $SlidePanel/Content/Inventory

# Human-only
@onready var btn_break_soul:  Button  = $SlidePanel/Content/Stats/BtnBreakSoul

# Sans-only
@onready var btn_rest:        Button  = $SlidePanel/Content/Stats/BtnRest

# Stats labels
@onready var label_name:  Label = $SlidePanel/Content/Stats/LabelName
@onready var label_lv:    Label = $SlidePanel/Content/Stats/LabelLV
@onready var label_hp:    Label = $SlidePanel/Content/Stats/LabelHP
@onready var label_exp:   Label = $SlidePanel/Content/Stats/LabelEXP
@onready var label_extra: Label = $SlidePanel/Content/Stats/LabelExtra  # stamina/stress for Sans
@onready var inventory_list: VBoxContainer = $SlidePanel/Content/Inventory/List

# ──────────────────────────────────────────
#  State
# ──────────────────────────────────────────
var is_open: bool = false
var current_tab: String = "stats"
var current_player: String = "human"   # "human" or "sans"

# Slide animation
const PANEL_CLOSED_X: float = -300.0
const PANEL_OPEN_X:   float = 0.0
var tween: Tween


# ──────────────────────────────────────────
#  Ready
# ──────────────────────────────────────────
func _ready() -> void:
	add_to_group("hud")
	panel.position.x = PANEL_CLOSED_X

	tab_stats.pressed.connect(func(): _show_tab("stats"))
	tab_inventory.pressed.connect(func(): _show_tab("inventory"))
	btn_break_soul.pressed.connect(_on_break_soul)
	btn_rest.pressed.connect(_on_rest)

	GameManager.state_changed.connect(_refresh_content)


# ──────────────────────────────────────────
#  Open / close (called by player scripts via group)
# ──────────────────────────────────────────
func toggle_human_menu(open: bool) -> void:
	current_player = "human"
	_set_open(open)

func toggle_sans_menu(open: bool) -> void:
	current_player = "sans"
	_set_open(open)

func _set_open(open: bool) -> void:
	is_open = open
	_configure_for_player()
	_refresh_content()
	_animate_panel(open)

func _animate_panel(open: bool) -> void:
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var target_x = PANEL_OPEN_X if open else PANEL_CLOSED_X
	tween.tween_property(panel, "position:x", target_x, 0.25)


# ──────────────────────────────────────────
#  Show/hide player-specific elements
# ──────────────────────────────────────────
func _configure_for_player() -> void:
	btn_break_soul.visible = (current_player == "human")
	btn_rest.visible       = (current_player == "sans")
	label_extra.visible    = (current_player == "sans")


# ──────────────────────────────────────────
#  Refresh stats/inventory content
# ──────────────────────────────────────────
func _refresh_content() -> void:
	if not is_open:
		return

	if current_player == "human":
		var h = GameManager.get_human()
		label_name.text = "* Chara"
		label_lv.text   = "LV  %d" % h["lv"]
		label_hp.text   = "HP  %d / %d" % [h["hp"], h["hp_max"]]
		label_exp.text  = "EXP  %d / %d" % [h["exp"], h["exp_next"]]
		label_extra.text = ""
		_refresh_inventory(h["inventory"])

	else:
		var s = GameManager.get_sans()
		label_name.text  = "* Sans"
		label_lv.text    = "LV  %d" % s["lv"]
		label_hp.text    = "HP  %d / %d" % [s["hp"], s["hp_max"]]
		label_exp.text   = "EXP  %d / %d" % [s["exp"], s["exp_next"]]
		label_extra.text = (
			"STAMINA  %.0f / %.0f\nSTRESS   %.0f / %.0f" %
			[s["stamina"], s["stamina_max"], s["stress"], s["stress_max"]]
		)
		_refresh_inventory([])  # Sans has no inventory for now

func _refresh_inventory(items: Array) -> void:
	for child in inventory_list.get_children():
		child.queue_free()
	if items.is_empty():
		var lbl = Label.new()
		lbl.text = "— Empty —"
		inventory_list.add_child(lbl)
		return
	for item in items:
		var lbl = Label.new()
		lbl.text = "  " + item
		inventory_list.add_child(lbl)


# ──────────────────────────────────────────
#  Tab switching
# ──────────────────────────────────────────
func _show_tab(tab: String) -> void:
	current_tab = tab
	content_stats.visible     = (tab == "stats")
	content_inv.visible       = (tab == "inventory")


# ──────────────────────────────────────────
#  Action buttons
# ──────────────────────────────────────────
func _on_break_soul() -> void:
	# Human: reset to last save (= "Break Soul" / rewind)
	if not GameManager.has_save:
		print("[CMenu] No save to reset to.")
		return
	_set_open(false)
	GameManager.reset_to_save()
	# World will handle repositioning players
	get_tree().call_group("world", "on_reset")

func _on_rest() -> void:
	# Sans: toggle resting — forward to Sans node
	_set_open(false)
	var sans = get_tree().root.get_node_or_null("World/Players/Sans")
	if sans and sans.has_method("_toggle_rest"):
		sans._toggle_rest()


# ──────────────────────────────────────────
#  HUD group interface (called by players)
# ──────────────────────────────────────────
func show_interact_prompt(text: String) -> void:
	pass  # TODO: show "Z - text" near player

func hide_interact_prompt() -> void:
	pass  # TODO: hide prompt
