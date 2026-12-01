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

# world.gd stamps players with this (msec) when they change rooms; doors wait until then.
const ARRIVAL_META := "door_ignore_until"
const ARRIVAL_GRACE_MS := 300


func _ready() -> void:
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	set_collision_mask_value(3, true)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _on_cooldown:
		return
	if not body.is_in_group("players"):
		return
	# Right after a room change, ignore this player for a moment: rooms all start at
	# (0, 0), so a door of the new room can sit where the player just stood in the
	# old one and would fling them straight on to the next room.
	if Time.get_ticks_msec() < int(body.get_meta(ARRIVAL_META, 0)):
		return
	if target_room == "" or spawn_name == "":
		push_error("[Door] target_room or spawn_name not set on " + name)
		return

	var player_key = "human" if body.is_in_group("human") else "sans"
	var world = get_tree().root.get_node_or_null("World")
	# The other player may be standing in another room right on top of this door.
	if world and world.has_method("is_player_in_room_of") \
			and not world.is_player_in_room_of(player_key, self):
		return

	# The start of the game: nobody leaves their start area before Sans's call.
	if not GameManager.intro_allows(player_key, target_room):
		_on_cooldown = true
		_say_not_yet(body, player_key)
		await get_tree().create_timer(1.5).timeout
		_on_cooldown = false
		return

	_on_cooldown = true

	if world and world.has_method("transition_room"):
		# Deferred: this runs inside a physics callback, and loading a room
		# (new bodies and areas) is not allowed until the physics step is over.
		world.transition_room.call_deferred(body, player_key, target_room, spawn_name)

	# Reset cooldown after a short delay so player doesn't immediately re-trigger
	await get_tree().create_timer(1.0).timeout
	_on_cooldown = false


# A door that is shut for now: Sans thinks it, the Human sees a note over his head.
func _say_not_yet(body: Node2D, player_key: String) -> void:
	if player_key == "sans":
		SansThoughts.say("не сейчас. сначала дело.", 2.0)
		return
	if "is_controlled" in body and not body.is_controlled:
		return
	var note := Label.new()
	note.text = "* Ториэль просила не уходить далеко."
	note.add_theme_font_size_override("font_size", 8)
	note.add_theme_color_override("font_color", Color(1, 1, 1))
	note.add_theme_color_override("font_outline_color", Color.BLACK)
	note.add_theme_constant_override("outline_size", 3)
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		note.add_theme_font_override("font", load("res://fonts/DeterminationMono.otf"))
	note.z_index = 50
	body.get_parent().add_child(note)
	note.global_position = body.global_position + Vector2(-note.get_minimum_size().x / 2.0, -46)
	var tw := note.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(note, "modulate:a", 0.0, 0.5)
	tw.tween_callback(note.queue_free)
