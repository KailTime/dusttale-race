# fall_hole.gd — cracked floor: step on it and you fall into the room below.
#
# HOW TO USE
#   1. Add an Area2D under the room's Objects and attach this script.
#   2. Give it CollisionShape2D children (RectangleShape2D) and/or CollisionPolygon2D
#      children covering the cracked tiles. A player falls when their FEET (their own
#      CollisionShape2D) are inside one of them — brushing the edge is safe.
#   3. target_room = the room below.
#      Where you land:
#        spawn_name set   → on that Marker2D in the target room's SpawnPoints;
#        spawn_name empty → right under the spot you fell from, moved by land_offset
#                           (for a basement drawn exactly under the room above).
#
# The fall itself (shrink, room change, drop onto the floor) is done by
# world.gd fall_player(), because this room may unload while the player falls.
extends Area2D

@export var target_room := ""
@export var spawn_name := ""
@export var land_offset := Vector2.ZERO

# Same stamp door.gd uses: right after arriving in a room, holes ignore the player.
const ARRIVAL_META := "door_ignore_until"


func _ready() -> void:
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	set_collision_mask_value(3, true)


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if not body.is_in_group("players") or body.get_meta("falling", false):
			continue
		if Time.get_ticks_msec() < int(body.get_meta(ARRIVAL_META, 0)):
			continue
		# Only players who are in this room fall (see world.gd is_player_in_room_of).
		var world = get_tree().root.get_node_or_null("World")
		if world and not world.is_player_in_room_of(_key_of(body), self):
			continue
		if contains_point(feet_of(body)):
			_fall(body)


static func _key_of(body: Node) -> String:
	return "human" if body.is_in_group("human") else "sans"


static func feet_of(body: Node2D) -> Vector2:
	var shape := body.get_node_or_null("CollisionShape2D") as Node2D
	return shape.global_position if shape else body.global_position


func contains_point(point: Vector2) -> bool:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D and not child.disabled:
			var local: Vector2 = child.global_transform.affine_inverse() * point
			if Rect2(-child.shape.size / 2, child.shape.size).has_point(local):
				return true
		elif child is CollisionPolygon2D and not child.disabled:
			var local: Vector2 = child.global_transform.affine_inverse() * point
			if Geometry2D.is_point_in_polygon(local, child.polygon):
				return true
	return false


func _fall(body: CharacterBody2D) -> void:
	if target_room == "":
		push_error("[FallHole] target_room not set on " + name)
		return
	var world = get_tree().root.get_node_or_null("World")
	if world == null or not world.has_method("fall_player"):
		return
	world.fall_player(body, _key_of(body), target_room, spawn_name, body.global_position + land_offset)
