# Grey-box placeholder room: draws itself and builds its walls and doors in code.
# Replace with a real scene made from _RoomTemplate.tscn.
extends RoomBase

@export var room_title := "RUINS - QUIET HALL"
@export var next_room := ""
@export var previous_room := ""

const DOOR_SCRIPT := preload("res://scripts/objects/door.gd")

func _ready() -> void:
	queue_redraw()
	_add_wall(Vector2(576, 82), Vector2(1056, 20))
	_add_wall(Vector2(576, 638), Vector2(1056, 20))
	_add_wall(Vector2(58, 242), Vector2(20, 300))
	_add_wall(Vector2(58, 526), Vector2(20, 200))
	_add_wall(Vector2(1094, 242), Vector2(20, 300))
	_add_wall(Vector2(1094, 526), Vector2(20, 200))
	_add_wall(Vector2(576, 306), Vector2(190, 38))
	_add_wall(Vector2(770, 474), Vector2(120, 38))
	_add_door(Vector2(58, 392), previous_room, "SpawnFromNext")
	_add_door(Vector2(1094, 392), next_room, "SpawnFromPrevious")
	super._ready()

func _draw() -> void:
	draw_rect(Rect2(48, 72, 1056, 576), Color("10101a"), true)
	draw_rect(Rect2(48, 72, 1056, 576), Color("75607f"), false, 5.0)
	draw_circle(Vector2(576, 390), 120, Color("29243a"))
	draw_circle(Vector2(576, 390), 82, Color("403755"))
	draw_string(ThemeDB.fallback_font, Vector2(430, 150), room_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("e5d8ff"))
	draw_string(ThemeDB.fallback_font, Vector2(510, 590), "The Ruins", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("aaa0bd"))

func _add_wall(at: Vector2, size: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.name = "Wall"
	wall.position = at
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	wall.add_child(collision)
	add_child(wall)

func _add_door(at: Vector2, target: String, spawn: String) -> void:
	if target.is_empty():
		return
	var door := Area2D.new()
	door.name = "Door"
	door.position = at
	door.script = DOOR_SCRIPT
	door.set("target_room", target)
	door.set("spawn_name", spawn)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(32, 96)
	collision.shape = shape
	door.add_child(collision)
	add_child(door)
