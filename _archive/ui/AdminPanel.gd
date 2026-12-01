# world.gd — Attach to World (Node2D) in World.tscn
extends Node2D

# ── Node refs ──
@onready var room_container: Node2D          = $RoomContainer
@onready var human_node:     CharacterBody2D = $Players/Human
@onready var sans_node:      CharacterBody2D = $Players/Sans
@onready var camera_human:   Camera2D        = $Players/Human/Camera2D
@onready var camera_sans:    Camera2D        = $Players/Sans/Camera2D

# ── Room scene registry — add every room here ──
const ROOM_SCENES = {
	"Room_01": "res://scenes/rooms/Room_01.tscn",
	"Room_02": "res://scenes/rooms/Room_02.tscn",
}

# ── Admin label ──
var admin_label:   Label
var admin_visible: bool = true


# ════════════════════════════════════════════
#  READY
# ════════════════════════════════════════════
func _ready() -> void:
	add_to_group("world")

	_build_admin_label()

	# Load starting rooms
	var h_room = GameManager.get_human()["room"]
	var s_room  = GameManager.get_sans()["room"]
	_load_room(h_room)
	if s_room != h_room:
		_load_room(s_room)

	# Place players at spawn points
	_place_player(human_node, "human", "SpawnHuman")
	_place_player(sans_node,  "sans",  "SpawnSans")

	# Camera: follow controlled player
	GameManager.player_switched.connect(_update_camera)
	GameManager.state_changed.connect(_refresh_admin)
	_update_camera()
	_refresh_admin()


# ════════════════════════════════════════════
#  INPUT
# ════════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("toggle_admin"):
			admin_visible = !admin_visible
			admin_label.visible = admin_visible
		if event.is_action("switch_player"):
			GameManager.switch_controlled_player()


# ════════════════════════════════════════════
#  CAMERA
# ════════════════════════════════════════════
func _update_camera() -> void:
	var controlling_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	camera_human.enabled = controlling_human
	camera_sans.enabled  = not controlling_human


# ════════════════════════════════════════════
#  ROOM LOADING
# ════════════════════════════════════════════
func _load_room(room_id: String) -> Node:
	# Already loaded?
	var existing = room_container.get_node_or_null(room_id)
	if existing:
		return existing

	if not ROOM_SCENES.has(room_id):
		push_error("[World] Unknown room: " + room_id)
		return null

	var packed = load(ROOM_SCENES[room_id]) as PackedScene
	if packed == null:
		push_error("[World] Cannot load: " + ROOM_SCENES[room_id])
		return null

	var instance = packed.instantiate()
	instance.name = room_id
	room_container.add_child(instance)
	print("[World] Loaded: ", room_id)
	return instance


func _unload_if_empty(room_id: String) -> void:
	var h = GameManager.get_human()["room"]
	var s = GameManager.get_sans()["room"]
	if h == room_id or s == room_id:
		return  # still occupied
	var node = room_container.get_node_or_null(room_id)
	if node:
		node.queue_free()
		print("[World] Unloaded: ", room_id)


# ════════════════════════════════════════════
#  ROOM TRANSITION — called by door.gd
# ════════════════════════════════════════════
func transition_room(player_node: CharacterBody2D, player_key: String,
					  target_room: String, spawn_name: String) -> void:

	var old_room = GameManager.world_state[player_key]["room"]

	# Update state
	GameManager.update_player_room(player_key, target_room)

	# Load new room
	var new_room = _load_room(target_room)
	if new_room == null:
		return

	# Place player at the correct spawn point
	_place_player(player_node, player_key, spawn_name)

	# Unload old room if now empty
	_unload_if_empty(old_room)

	print("[World] %s → %s" % [player_key, target_room])


# ════════════════════════════════════════════
#  SPAWN PLACEMENT
# ════════════════════════════════════════════
func _place_player(player_node: CharacterBody2D, player_key: String, spawn_name: String) -> void:
	var room_id  = GameManager.world_state[player_key]["room"]
	var room     = room_container.get_node_or_null(room_id)
	if room == null:
		return

	var spawn = room.get_node_or_null("SpawnPoints/" + spawn_name)
	if spawn:
		player_node.global_position = spawn.global_position
	else:
		# Fallback — just use saved position or center
		var saved_pos = GameManager.world_state[player_key]["pos"]
		player_node.global_position = saved_pos if saved_pos != Vector2.ZERO else Vector2(200, 200)
		print("[World] Spawn '%s' not found in %s, using fallback" % [spawn_name, room_id])


# ════════════════════════════════════════════
#  RESET handler (called after GameManager.reset_to_save)
# ════════════════════════════════════════════
func on_reset() -> void:
	# Unload all rooms and reload from fresh state
	for child in room_container.get_children():
		child.queue_free()
	await get_tree().process_frame  # wait one frame for queue_free to finish

	var h_room = GameManager.get_human()["room"]
	var s_room  = GameManager.get_sans()["room"]
	_load_room(h_room)
	if s_room != h_room:
		_load_room(s_room)

	_place_player(human_node, "human", "SpawnHuman")
	_place_player(sans_node,  "sans",  "SpawnSans")
	print("[World] Reset complete.")


# ════════════════════════════════════════════
#  ADMIN LABEL
# ════════════════════════════════════════════
func _build_admin_label() -> void:
	var canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	admin_label = Label.new()
	admin_label.position = Vector2(10, 10)
	admin_label.add_theme_font_size_override("font_size", 13)
	canvas.add_child(admin_label)

func _refresh_admin() -> void:
	if not admin_label:
		return
	var h = GameManager.get_human()
	var s = GameManager.get_sans()
	admin_label.text = (
		"[F1:hide] [Tab:switch]  Controlling: %s\n" % GameManager.get_controlled_name() +
		"HUMAN  LV%d  HP%d  EXP%d  Room:%s\n" % [h["lv"], h["hp"], h["exp"], h["room"]] +
		"SANS   LV%d  HP%d  Stamina:%.0f  Stress:%.0f  Room:%s" % [s["lv"], s["hp"], s["stamina"], s["stress"], s["room"]]
	)
