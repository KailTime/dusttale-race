# door.gd — Room transition trigger
# Attach to Door Area2D nodes inside room scenes
extends Area2D

@export var target_room: String = "Room_02"          # room_id to load
@export var target_scene_path: String = ""            # res://scenes/rooms/Room_02.tscn
@export var spawn_point_name: String = "SpawnSouth"   # which SpawnPoint to use in target room
@export var door_label: String = "North"              # for debugging

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	# Only players trigger doors
	if body.is_in_group("players"):
		var world = get_tree().root.get_node_or_null("World")
		if world and world.has_method("transition_room"):
			var player_key = "human" if body.is_in_group("human") else "sans"
			world.transition_room(body, player_key, target_room, target_scene_path, spawn_point_name)
