# world.gd — Attach to the root World node in World.tscn
extends Node2D

@onready var human_node: CharacterBody2D = $Players/Human
@onready var sans_node:  CharacterBody2D = $Players/Sans

# ── Simple on-screen admin label (no scene needed) ──
var admin_label: Label
var admin_visible: bool = true


func _ready() -> void:
	add_to_group("world")

	# Build a simple admin label directly in code — no tscn needed
	var canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	admin_label = Label.new()
	admin_label.position = Vector2(10, 10)
	admin_label.add_theme_font_size_override("font_size", 14)
	canvas.add_child(admin_label)

	GameManager.state_changed.connect(_refresh_admin)
	GameManager.player_switched.connect(_refresh_admin)
	_refresh_admin()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("toggle_admin"):
			admin_visible = !admin_visible
			admin_label.visible = admin_visible
		if event.is_action("switch_player"):
			GameManager.switch_controlled_player()


ыfunc _refresh_admin() -> void:
	if admin_label == null:
		return

	var h = GameManager.get_human()
	var s = GameManager.get_sans()
	var controlled = GameManager.get_controlled_name()

	admin_label.text = (
		"[F1: hide] [Tab: switch player]\n" +
		"Controlling: %s\n\n" % controlled +
		"HUMAN  LV%d  HP%d  EXP%d  Room:%s\n" % [h["lv"], h["hp"], h["exp"], h["room"]] +
		"SANS   LV%d  HP%d  EXP%d  Stamina:%.0f  Stress:%.0f  Room:%s" % [
			s["lv"], s["hp"], s["exp"], s["stamina"], s["stress"], s["room"]
		]
	)
