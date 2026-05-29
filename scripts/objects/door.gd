# door.gd — Universal door / room transition trigger
# Attach to any Area2D that acts as a door
#
# HOW TO SET UP A DOOR:
#   1. Create an Area2D where the door is on the map
#   2. Add a CollisionShape2D child (rectangle covering the doorway)
#   3. Attach this script
#   4. In Inspector, set:
#        target_room     = "Room_02"          (the room to go to)
#        spawn_name      = "SpawnFromRoom01"  (SpawnPoint name in target room)
#        door_direction  = "south"            (which edge: north/south/east/west)

extends Area2D

@export var target_room:    String = ""       # e.g. "Room_02"
@export var spawn_name:     String = ""       # SpawnPoint name in target room
@export var door_direction: String = "south"  # for future use (fade direction etc.)

# Prevent double-triggering
var _on_cooldown: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _on_cooldown:
		return
	if not body.is_in_group("players"):
		return
	if target_room == "" or spawn_name == "":
		push_error("[Door] target_room or spawn_name not set on " + name)
		return

	_on_cooldown = true

	var player_key = "human" if body.is_in_group("human") else "sans"
	var world = get_tree().root.get_node_or_null("World")

	if world and world.has_method("transition_room"):
		world.transition_room(body, player_key, target_room, spawn_name)

	# Reset cooldown after a short delay so player doesn't immediately re-trigger
	await get_tree().create_timer(1.0).timeout
	_on_cooldown = false
