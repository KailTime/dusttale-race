# AdminPanel.gd — Debug control panel (your personal cheat panel)
# Attach to AdminPanel CanvasLayer node
extends CanvasLayer

# UI refs — create these nodes in AdminPanel.tscn
@onready var label_controlled:  Label  = $Panel/VBox/LabelControlled
@onready var btn_switch:        Button = $Panel/VBox/BtnSwitch
@onready var label_human_stats: Label  = $Panel/VBox/LabelHumanStats
@onready var label_sans_stats:  Label  = $Panel/VBox/LabelSansStats
@onready var btn_save:          Button = $Panel/VBox/BtnSave
@onready var btn_reset:         Button = $Panel/VBox/BtnReset
@onready var label_rooms:       Label  = $Panel/VBox/LabelRooms

var visible_panel: bool = true


func _ready() -> void:
	btn_switch.pressed.connect(_on_switch_pressed)
	btn_save.pressed.connect(_on_save_pressed)
	btn_reset.pressed.connect(_on_reset_pressed)

	GameManager.state_changed.connect(_refresh_ui)
	GameManager.player_switched.connect(_refresh_ui)
	_refresh_ui()


# ──────────────────────────────────────────
#  Toggle panel visibility (F1)
# ──────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if event.is_action_just_pressed("toggle_admin"):
		visible_panel = !visible_panel
		$Panel.visible = visible_panel


# ──────────────────────────────────────────
#  Button handlers
# ──────────────────────────────────────────
func _on_switch_pressed() -> void:
	GameManager.switch_controlled_player()

func _on_save_pressed() -> void:
	GameManager.save_game()

func _on_reset_pressed() -> void:
	GameManager.reset_to_save()


# ──────────────────────────────────────────
#  UI refresh
# ──────────────────────────────────────────
func _refresh_ui() -> void:
	var controlled = GameManager.get_controlled_name()
	label_controlled.text = "Controlling: " + controlled
	btn_switch.text = "Switch to " + ("Sans" if controlled == "Human" else "Human")

	var h = GameManager.get_human()
	label_human_stats.text = (
		"[HUMAN]\n" +
		"Room: %s\n" % h["room"] +
		"HP: %d/%d\n" % [h["hp"], h["hp_max"]] +
		"LV: %d  EXP: %d/%d\n" % [h["lv"], h["exp"], h["exp_next"]] +
		"Items: %s" % str(h["inventory"])
	)

	var s = GameManager.get_sans()
	label_sans_stats.text = (
		"[SANS]\n" +
		"Room: %s\n" % s["room"] +
		"HP: %d/%d\n" % [s["hp"], s["hp_max"]] +
		"LV: %d  EXP: %d/%d\n" % [s["lv"], s["exp"], s["exp_next"]] +
		"Stamina: %.0f/%.0f\n" % [s["stamina"], s["stamina_max"]] +
		"Stress:  %.0f/%.0f" % [s["stress"],  s["stress_max"]]
	)

	label_rooms.text = (
		"Rooms loaded: %d" % get_tree().root.get_node("World/RoomContainer").get_child_count()
		if get_tree().root.has_node("World/RoomContainer") else "Rooms: ?"
	)
