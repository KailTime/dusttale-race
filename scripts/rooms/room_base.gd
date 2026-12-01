# room_base.gd — attach to the root node of every room scene.
#
# HOW TO ADD A ROOM (start from scenes/rooms/_RoomTemplate.tscn):
#   1. Duplicate the template as scenes/rooms/Room_XX.tscn. The file name is the
#      room's ID — world.gd finds rooms by name, there is no list to update.
#   2. Background: set the texture. It is not centred, so the image's top-left
#      pixel sits at (0, 0) and image pixels match scene coordinates exactly.
#   3. Walls/FloorOutline: drag the polygon points along the edge of the floor.
#      Players stay inside the outline. Turn on grid snap (1 px) while editing.
#   4. Objects: one door (Area2D + door.gd) per exit. Set target_room to the
#      other room's ID and spawn_name to a Marker2D under that room's SpawnPoints.
#   5. SpawnPoints: one Marker2D per way in, placed a step away from the door so
#      the player does not land on the trigger.
#   6. Monsters: instance an NPC scene under Objects and give the node a unique
#      name. Once killed it turns to dust for both players (see world.gd).
#
# In debug builds the room checks itself on load and prints what is wrong.
class_name RoomBase
extends Node2D

const ROOMS_DIR := "res://scenes/rooms/"

## Where this room is on the minimap: a rectangle in the pixels of
## sprites/ui/ruins_map.png (open the picture in Aseprite to read the numbers).
## Empty = the room is not on the map.
@export var map_rect := Rect2()


func _ready() -> void:
	if OS.is_debug_build():
		_check_room.call_deferred()


func _check_room() -> void:
	if not has_node("SpawnPoints"):
		_warn("no SpawnPoints node, so players cannot be placed here")
	_check_children(self)


func _check_children(node: Node) -> void:
	for child in node.get_children():
		if (child is CollisionShape2D or child is CollisionPolygon2D) and not node is CollisionObject2D:
			_warn("%s is not a direct child of a StaticBody2D or Area2D, so it blocks nothing" % get_path_to(child))
		if "target_room" in child and "spawn_name" in child:
			_check_door(child)
		_check_children(child)


func _check_door(door: Node) -> void:
	var target: String = door.target_room
	var spawn: String = door.spawn_name
	# A fall hole may land by offset instead of on a spawn point.
	if spawn == "" and "land_offset" in door and target != "":
		if not ResourceLoader.exists(ROOMS_DIR + target + ".tscn"):
			_warn("hole %s drops into %s, which does not exist" % [door.name, target])
		return
	if target == "" or spawn == "":
		_warn("door %s has no target_room or spawn_name" % door.name)
		return
	var path := ROOMS_DIR + target + ".tscn"
	if not ResourceLoader.exists(path):
		_warn("door %s leads to %s, but %s does not exist" % [door.name, target, path])
		return
	var state := (load(path) as PackedScene).get_state()
	for i in state.get_node_count():
		if str(state.get_node_path(i)).ends_with("SpawnPoints/" + spawn):
			return
	_warn("door %s leads to %s, but that room has no SpawnPoints/%s" % [door.name, target, spawn])


func _warn(text: String) -> void:
	push_warning("[Room %s] %s" % [name, text])
