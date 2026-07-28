# world.gd — attach to World (Node2D) root in World.tscn
extends Node2D

@onready var room_container: Node2D          = $RoomContainer
@onready var human_node:     CharacterBody2D = $Players/Human
@onready var sans_node:      CharacterBody2D = $Players/Sans
@onready var camera_human:   Camera2D        = $Players/Human/Camera2D
@onready var camera_sans:    Camera2D        = $Players/Sans/Camera2D

const ROOM_SCENES = {
	"Room_01": "res://scenes/rooms/Room_01.tscn",
	"Room_02": "res://scenes/rooms/Room_02.tscn",
	"Room_03": "res://scenes/rooms/Room_03.tscn",
	"Room_04": "res://scenes/rooms/Room_04.tscn",
}

const BATTLE_SCREEN := preload("res://scripts/ui/battle_screen.gd")
var battle_screen

const HIDDEN_OFFSET = Vector2(99999, 99999)

var admin_label:   Label
var admin_visible: bool = true


func _ready() -> void:
	add_to_group("world")
	battle_screen = BATTLE_SCREEN.new()
	add_child(battle_screen)
	_build_admin_label()

	# ── Step 1: load rooms ──
	var h_room = GameManager.get_human()["room"]
	var s_room = GameManager.get_sans()["room"]

	var h_node = _load_room(h_room)
	var s_node = _load_room(s_room) if s_room != h_room else h_node

	# ── Step 2: move rooms to origin BEFORE reading spawn positions ──
	if h_node: h_node.position = Vector2.ZERO
	if s_node and s_node != h_node: s_node.position = Vector2.ZERO

	# ── Step 3: place players at spawn points ──
	_place_player(human_node, "human", "SpawnHuman")
	_place_player(sans_node,  "sans",  "SpawnSans")

	# ── Step 4: now hide rooms that aren't on camera ──
	GameManager.player_switched.connect(_on_player_switched)
	GameManager.state_changed.connect(_refresh_admin)
	_update_camera()
	_update_visibility()
	_refresh_admin()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("toggle_admin"):
			admin_visible = !admin_visible
			admin_label.visible = admin_visible
		if event.is_action("switch_player"):
			GameManager.switch_controlled_player()
		if event.is_action("battle_test"):
			battle_screen.toggle()


func _on_player_switched() -> void:
	_update_camera()
	_update_visibility()
	_refresh_admin()


# ════════════════════════════════════════
#  CAMERA
# ════════════════════════════════════════
func _update_camera() -> void:
	var is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	camera_human.enabled = is_human
	camera_sans.enabled  = not is_human


# ════════════════════════════════════════
#  VISIBILITY
#  Camera room → position (0,0), visible
#  Other rooms → position (99999,99999), invisible
#  This moves colliders away so they can't be triggered
# ════════════════════════════════════════
func _update_visibility() -> void:
	var h_room = GameManager.get_human()["room"]
	var s_room = GameManager.get_sans()["room"]

	var camera_room: String
	if GameManager.controlled_player == GameManager.PlayerType.HUMAN:
		camera_room = h_room
	else:
		camera_room = s_room

	for room in room_container.get_children():
		if room.name == camera_room:
			room.visible  = true
			room.position = Vector2.ZERO
		else:
			room.visible  = false
			room.position = HIDDEN_OFFSET

	# Show other player only if in same room as camera
	human_node.visible = (h_room == camera_room)
	sans_node.visible  = (s_room == camera_room)


# ════════════════════════════════════════
#  ROOM LOADING
# ════════════════════════════════════════
func _load_room(room_id: String) -> Node:
	var existing = room_container.get_node_or_null(room_id)
	if existing:
		return existing

	if not ROOM_SCENES.has(room_id):
		push_error("[World] Unknown room: " + room_id)
		return null

	var packed = load(ROOM_SCENES[room_id]) as PackedScene
	if packed == null:
		push_error("[World] Cannot load: " + room_id)
		return null

	var instance = packed.instantiate()
	instance.name     = room_id
	instance.position = HIDDEN_OFFSET
	instance.visible  = false
	room_container.add_child(instance)
	return instance


func _unload_if_empty(room_id: String) -> void:
	var h = GameManager.get_human()["room"]
	var s = GameManager.get_sans()["room"]
	if h == room_id or s == room_id:
		return
	var node = room_container.get_node_or_null(room_id)
	if node:
		node.queue_free()


# ════════════════════════════════════════
#  TRANSITION — called by door.gd
# ════════════════════════════════════════
func transition_room(player_node: CharacterBody2D, player_key: String,
					  target_room: String, spawn_name: String) -> void:

	var old_room = GameManager.world_state[player_key]["room"]
	GameManager.update_player_room(player_key, target_room)

	var new_room = _load_room(target_room)
	if new_room == null:
		return

	# Move to origin before reading spawn global_position
	new_room.position = Vector2.ZERO
	_place_player(player_node, player_key, spawn_name)
	_update_visibility()
	_unload_if_empty(old_room)
	print("[World] %s → %s" % [player_key, target_room])


# ════════════════════════════════════════
#  SPAWN
# ════════════════════════════════════════
func _place_player(player_node: CharacterBody2D, player_key: String, spawn_name: String) -> void:
	var room_id = GameManager.world_state[player_key]["room"]
	var room    = room_container.get_node_or_null(room_id)
	if not room:
		push_error("[World] Room not loaded: " + room_id)
		return
	var spawn = room.get_node_or_null("SpawnPoints/" + spawn_name)
	if spawn:
		player_node.global_position = spawn.global_position
		print("[World] %s placed at %s = %v" % [player_key, spawn_name, spawn.global_position])
	else:
		push_error("[World] SpawnPoints/%s not found in %s" % [spawn_name, room_id])


# ════════════════════════════════════════
#  RESET
# ════════════════════════════════════════
func on_reset() -> void:
	for child in room_container.get_children():
		child.queue_free()
	await get_tree().process_frame

	var h_room = GameManager.get_human()["room"]
	var s_room = GameManager.get_sans()["room"]

	var h_node = _load_room(h_room)
	if h_node: h_node.position = Vector2.ZERO
	if s_room != h_room:
		var s_node = _load_room(s_room)
		if s_node: s_node.position = Vector2.ZERO

	_place_player(human_node, "human", "SpawnHuman")
	_place_player(sans_node,  "sans",  "SpawnSans")
	_update_visibility()


# ════════════════════════════════════════
#  ADMIN LABEL
# ════════════════════════════════════════
func _build_admin_label() -> void:
	var canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	admin_label = Label.new()
	admin_label.position = Vector2(10, 10)
	admin_label.add_theme_font_size_override("font_size", 13)
	canvas.add_child(admin_label)

func _refresh_admin() -> void:
	if not admin_label: return
	var h = GameManager.get_human()
	var s = GameManager.get_sans()
	admin_label.text = (
		"[F1] [Tab:switch]  Now: %s\n" % GameManager.get_controlled_name() +
		"HUMAN  LV%d HP%d EXP%d  Room:%s\n" % [h["lv"], h["hp"], h["exp"], h["room"]] +
		"SANS   LV%d HP%d Stam:%.0f Stress:%.0f  Room:%s" % [s["lv"], s["hp"], s["stamina"], s["stress"], s["room"]]
	)
