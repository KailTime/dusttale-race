# flowey_npc.gd — Flowey on the grass of Room_02.
#
# The Human walks up to him → his "lesson" (scripts/battle/flowey_intro.gd), once per run.
# After it he is gone for good (GameManager.flowey_choice), for both players.
# Sans walks past him for now — his side comes later.
extends Area2D
class_name FloweyNPC

const INTRO := preload("res://scripts/battle/flowey_intro.gd")
const IDLE_FRAME_TIME := 0.6

var _busy := false
var _t := 0.0
@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D")


func _ready() -> void:
	set_collision_mask_value(2, true)   # human
	set_collision_mask_value(3, true)   # sans
	GameManager.flowey_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = _busy or GameManager.flowey_choice == ""


func _process(delta: float) -> void:
	if not visible:
		return
	if _sprite and _sprite.hframes > 1:
		_t += delta
		_sprite.frame = int(_t / IDLE_FRAME_TIME) % _sprite.hframes
	if _busy or GameManager.flowey_choice != "":
		return
	for body in get_overlapping_bodies():
		if _can_start(body):
			_start(body)
			return


func _can_start(body: Node) -> bool:
	if not body.is_in_group("human") or not body.is_physics_processing():
		return false                     # Sans, or the Human frozen by a talk / a battle
	if "is_controlled" in body and not body.is_controlled:
		return false                     # the other player's Human: his own PC runs it
	if "menu_open" in body and body.menu_open:
		return false
	var world = get_tree().root.get_node_or_null("World")
	return world == null or world.is_player_in_room_of("human", self)


func _start(body: Node2D) -> void:
	_busy = true
	var intro = INTRO.new()
	get_tree().root.add_child(intro)
	intro.finished.connect(_on_intro_finished)
	intro.start(body, self)


func _on_intro_finished(choice: String) -> void:
	_busy = false
	GameManager.set_flowey_choice(choice)
	_refresh()
