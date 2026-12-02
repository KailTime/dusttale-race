# world.gd — attach to World (Node2D) root in World.tscn
extends Node2D

@onready var room_container: Node2D          = $RoomContainer
@onready var human_node:     CharacterBody2D = $Players/Human
@onready var sans_node:      CharacterBody2D = $Players/Sans
@onready var camera_human:   Camera2D        = $Players/Human/Camera2D
@onready var camera_sans:    Camera2D        = $Players/Sans/Camera2D

# Rooms are found by name: a door with target_room = "Room_05" loads
# res://scenes/rooms/Room_05.tscn. No list to maintain — just add the scene.
const ROOMS_DIR = "res://scenes/rooms/"

const SAVEPOINT_SCENE = preload("res://scenes/objects/savepoint.tscn")
const CHEST_SCENE := preload("res://scenes/objects/Chest.tscn")
const PICKUP_SCENE := preload("res://scenes/objects/ItemPickup.tscn")
# What the shared chest holds at the start of a round.
const CHEST_START_ITEMS := ["heal_small", "candy"]
# This round's save points and chests (scripts/world/round_layout.gd).
var round_layout := {"savepoints": [], "chests": [], "items": []}
const DUST_PILE := preload("res://scripts/objects/dust_pile.gd")

const HIDDEN_OFFSET = Vector2(99999, 99999)

var admin_label:   Label
var admin_visible: bool = true

var pvp_grace_timer: float = 0.0
var pvp_battle_in_progress: bool = false
var last_room_entrant: String = ""

const ADMIN_PANEL_SCENE = preload("res://scenes/ui/admin_panel.tscn")
const RESET_HOLD = preload("res://scripts/ui/reset_hold.gd")
const MINIMAP = preload("res://scripts/ui/minimap.gd")
const HUMAN_INTRO := preload("res://scripts/story/human_intro.gd")
const SANS_INTRO := preload("res://scripts/story/sans_intro.gd")

func _ready() -> void:
	add_to_group("world")
	GameManager.monster_killed.connect(_on_monster_killed)

	var admin_panel = ADMIN_PANEL_SCENE.instantiate()
	add_child(admin_panel)

	# The Human's RESET: hold ] to roll the whole world back to the last save.
	var reset_hold = RESET_HOLD.new()
	reset_hold.name = "ResetHold"
	add_child(reset_hold)

	# Minimap (top right) and the big map on M; Sans teleports from the big map.
	var minimap = MINIMAP.new()
	minimap.name = "Minimap"
	add_child(minimap)

	# The Human's start with Toriel (until Sans's call has happened).
	if not GameManager.intro["call_done"]:
		var intro = HUMAN_INTRO.new()
		intro.name = "HumanIntro"
		add_child(intro)
		if GameManager.settings.get("skip_tutorial", false):
			_skip_tutorial.call_deferred()

	_build_admin_label()
	GameManager.round_over.connect(_on_round_over)
	if not GameManager.secret_jamal:
		GameManager.unlock_achievement("start_" + GameManager.local_key())
	# Sans's breakdown waits for his stress to fill up (scripts/story/breakdown.gd)
	var breakdown = preload("res://scripts/story/breakdown.gd").new()
	breakdown.name = "Breakdown"
	add_child(breakdown)

	# This round's save points and chests: the same for both players (one seed from the host).
	if GameManager.round_seed == 0:
		GameManager.round_seed = randi() | 1
	round_layout = RoundLayout.build(GameManager.round_seed)

	# Scan every room once: the monster list, and what the shared chest starts with
	# (so a player who starts far from the chest sees the same chest).
	location_monster_ids()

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
	GameManager.reveal_room_for_sans(s_room)   # Sans knows the room he starts in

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

	# Only collide with each other if both players are in the same room
	var in_same_room = (h_room == s_room)
	human_node.set_collision_mask_value(3, in_same_room)
	sans_node.set_collision_mask_value(2, in_same_room)


# ════════════════════════════════════════
#  ROOM LOADING
# ════════════════════════════════════════
func _load_room(room_id: String) -> Node:
	var existing = room_container.get_node_or_null(room_id)
	if existing:
		return existing

	var room_path = ROOMS_DIR + room_id + ".tscn"
	if not ResourceLoader.exists(room_path):
		push_error("[World] Unknown room: %s (expected %s)" % [room_id, room_path])
		return null

	var packed = load(room_path) as PackedScene
	if packed == null:
		push_error("[World] Cannot load: " + room_id)
		return null

	var instance = packed.instantiate()
	instance.name     = room_id
	instance.position = HIDDEN_OFFSET
	instance.visible  = false
	room_container.add_child(instance)
	
	_add_round_things(instance, room_id)

	_apply_monster_state(instance)
	return instance


# ════════════════════════════════════════
#  MONSTERS & DUST
#  One shared pool: a monster killed by either player is gone for both.
#  A monster's ID is its room plus its path inside the room,
#  e.g. "Room_02/Objects/FroggitNPC" — so just give NPC nodes unique names.
# ════════════════════════════════════════
# The loaded room a node is in ("" if it is not inside one).
func room_id_of(node: Node) -> String:
	for room in room_container.get_children():
		if room.is_ancestor_of(node):
			return String(room.name)
	return ""


# Every room sits at (0, 0) while on camera, so a player standing in ANOTHER room
# can overlap a door or hole of this one. Triggers call this to ignore such players.
func is_player_in_room_of(player_key: String, node: Node) -> bool:
	var room_id := room_id_of(node)
	return room_id == "" or room_id == GameManager.world_state[player_key]["room"]


func monster_id_of(monster: Node) -> String:
	for room in room_container.get_children():
		if room.is_ancestor_of(monster):
			return "%s/%s" % [room.name, room.get_path_to(monster)]
	return ""


func on_monster_defeated(monster: Node, killer_key: String) -> void:
	var id = monster_id_of(monster)
	if id == "":
		# Not part of a room (spawned by code) — nothing to remember, just remove it.
		monster.queue_free()
		return
	if "is_in_battle" in monster:
		monster.is_in_battle = false
	GameManager.kill_monster(id, killer_key)


# Re-checks every loaded room, e.g. after a battle that the other player's kill interrupted.
func refresh_monsters() -> void:
	for room in room_container.get_children():
		_apply_monster_state(room)


func _on_monster_killed(_monster_id: String, _killer_key: String) -> void:
	refresh_monsters()


func _apply_monster_state(room: Node) -> void:
	for monster in get_tree().get_nodes_in_group("enemies"):
		if monster.is_queued_for_deletion() or not room.is_ancestor_of(monster):
			continue
		# Leave a monster alone while this player is still fighting it.
		if "is_in_battle" in monster and monster.is_in_battle:
			continue
		var id = "%s/%s" % [room.name, room.get_path_to(monster)]
		if GameManager.is_monster_dead(id):
			_turn_to_dust(monster)


func _turn_to_dust(monster: Node) -> void:
	if _is_training(monster):
		_tear(monster)
		return
	var data = monster.get("enemy_resource")
	var fell: Dictionary = GameManager.world_state["monsters"].get(monster_id_of(monster), {})
	if data != null and data.leaves_when_killed_by(fell.get("killer", "")):
		# he left: no dust, just gone
		monster.remove_from_group("enemies")
		var tw := monster.create_tween()
		tw.tween_property(monster, "modulate:a", 0.0, 0.6)
		tw.tween_callback(monster.queue_free)
		return
	var dust = DUST_PILE.new()
	dust.name = "Dust_" + monster.name
	dust.position = monster.position
	monster.add_sibling(dust)
	monster.remove_from_group("enemies")
	monster.queue_free()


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
# land_at: put the player at this exact point instead of at spawn_name (falls).
func transition_room(player_node: CharacterBody2D, player_key: String,
					  target_room: String, spawn_name: String, land_at: Variant = null) -> void:

	var old_room = GameManager.world_state[player_key]["room"]
	last_room_entrant = player_key
	# Doors of the new room ignore this player for a moment (see door.gd).
	player_node.set_meta("door_ignore_until", Time.get_ticks_msec() + 300)
	GameManager.update_player_room(player_key, target_room)

	var new_room = _load_room(target_room)
	if new_room == null:
		return

	# Move to origin before reading spawn global_position
	new_room.position = Vector2.ZERO
	if land_at is Vector2:
		player_node.global_position = land_at
	else:
		_place_player(player_node, player_key, spawn_name)
	_update_visibility()
	_unload_if_empty(old_room)
	print("[World] %s → %s" % [player_key, target_room])


# ════════════════════════════════════════
#  FALL — called by fall_hole.gd (cracked floor)
# ════════════════════════════════════════
const FALL_OUT_TIME := 0.3     # shrinking into the hole
const FALL_IN_TIME := 0.35     # dropping onto the floor below
const FALL_IN_HEIGHT := 90.0   # px above the landing spot the drop starts

# The player sinks into the hole, changes room, then drops from above onto
# spawn_name (or onto land_at when spawn_name is empty). No control meanwhile.
func fall_player(player_node: CharacterBody2D, player_key: String, target_room: String,
				 spawn_name: String, land_at: Vector2) -> void:
	if player_node.get_meta("falling", false):
		return
	player_node.set_meta("falling", true)
	player_node.velocity = Vector2.ZERO
	player_node.set_physics_process(false)

	var sprite := player_node.get_node_or_null("AnimatedSprite2D") as Node2D
	var base_scale := sprite.scale if sprite else Vector2.ONE
	var base_pos := sprite.position if sprite else Vector2.ZERO
	if sprite:
		var out := create_tween().set_parallel()
		out.tween_property(sprite, "scale", base_scale * 0.2, FALL_OUT_TIME).set_ease(Tween.EASE_IN)
		out.tween_property(sprite, "position:y", base_pos.y + 10.0, FALL_OUT_TIME)
		out.tween_property(sprite, "modulate:a", 0.0, FALL_OUT_TIME)
		await out.finished

	if spawn_name != "":
		transition_room(player_node, player_key, target_room, spawn_name)
	else:
		transition_room(player_node, player_key, target_room, "", land_at)
	print("[World] %s fell into %s" % [player_key, target_room])

	if sprite:
		sprite.scale = base_scale
		sprite.modulate.a = 1.0
		sprite.position.y = base_pos.y - FALL_IN_HEIGHT
		var drop := create_tween()
		drop.tween_property(sprite, "position:y", base_pos.y, FALL_IN_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await drop.finished
	player_node.set_physics_process(true)
	player_node.remove_meta("falling")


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
# Rebuilds the world from GameManager.world_state after a rollback.
# Both players go back to where they stood when the game was saved.
func on_reset() -> void:
	# Read the saved positions now: the players keep writing their live
	# position into world_state every physics frame.
	var h_pos: Vector2 = GameManager.get_human()["pos"]
	var s_pos: Vector2 = GameManager.get_sans()["pos"]
	var h_room = GameManager.get_human()["room"]
	var s_room = GameManager.get_sans()["room"]
	human_node.set_physics_process(false)
	sans_node.set_physics_process(false)

	for child in room_container.get_children():
		room_container.remove_child(child)
		child.queue_free()

	var h_node = _load_room(h_room)
	if h_node: h_node.position = Vector2.ZERO
	if s_room != h_room:
		var s_node = _load_room(s_room)
		if s_node: s_node.position = Vector2.ZERO

	for pair in [[human_node, "human", h_pos], [sans_node, "sans", s_pos]]:
		var node: CharacterBody2D = pair[0]
		node.velocity = Vector2.ZERO
		node.global_position = pair[2]
		GameManager.update_player_pos(pair[1], pair[2])
	human_node.set_physics_process(true)
	sans_node.set_physics_process(true)
	last_room_entrant = ""
	_update_camera()
	_update_visibility()


# ════════════════════════════════════════
#  MONSTERS LEFT IN THE LOCATION (save point counter)
#  For now every room in ROOMS_DIR belongs to the Ruins. A monster is any node
#  in the "enemies" group (set in the monster's own scene, e.g. FroggitNPC.tscn).
# ════════════════════════════════════════
static var _location_monsters: Array = []
static var _location_scanned := false

func location_monster_ids() -> Array:
	if _location_scanned:
		return _location_monsters
	_location_scanned = true
	for file in DirAccess.get_files_at(ROOMS_DIR):
		var scene_file := file.trim_suffix(".remap")
		if not scene_file.ends_with(".tscn") or scene_file.begins_with("_"):
			continue
		var packed := load(ROOMS_DIR + scene_file) as PackedScene
		if packed == null:
			continue
		var room := packed.instantiate()
		var room_id := scene_file.get_basename()
		_collect_monsters(room, room, room_id)
		_collect_chest_items(room)
		room.free()
	# The shared chest starts with the starting_items of every chest in the Ruins.
	var chests: Dictionary = GameManager.world_state["chests"]
	if not chests.has("shared_chest"):
		chests["shared_chest"] = {"items": CHEST_START_ITEMS + _chest_start_items, "broken": false, "trapped": false, "trap_timer": 0.0}
	return _location_monsters


var _chest_start_items: Array = []


# Save points and chests of this round that stand in this room.
func _add_round_things(room: Node, room_id: String) -> void:
	var parent: Node = room.get_node_or_null("Objects")
	if parent == null:
		parent = room
	# the knife, the ribbon, Napstablook move a little every round (RoundLayout.WANDER)
	var moved: Dictionary = round_layout.get("moved", {})
	for id in moved:
		var to: Array = moved[id]
		var from_room: String = id.get_slice("/", 0)
		if from_room == room_id:
			var orig = room.get_node_or_null(id.substr(from_room.length() + 1))
			if orig:
				if to[0] == room_id:
					orig.position = to[1]
				else:
					orig.get_parent().remove_child(orig)
					orig.queue_free()
		elif to[0] == room_id:
			var thing := _take_from_home(id)
			if thing:
				thing.position = to[1]
				parent.add_child(thing)
	# a mini-boss's room: nobody else this round (RoundLayout.LONELY)
	if room_id in round_layout.get("lonely", []):
		_clear_lonely_room(parent)
	for i in round_layout["savepoints"].size():
		var sp: Array = round_layout["savepoints"][i]
		if sp[0] == room_id:
			var savepoint = SAVEPOINT_SCENE.instantiate()
			savepoint.name = "SavePoint_%d" % i
			savepoint.position = sp[1]
			parent.add_child(savepoint)
	for i in round_layout["chests"].size():
		var ch: Array = round_layout["chests"][i]
		if ch[0] == room_id:
			var chest = CHEST_SCENE.instantiate()
			chest.name = "Chest_%d" % i
			chest.chest_id = "chest_%d" % i
			chest.position = ch[1]
			parent.add_child(chest)
	for i in round_layout.get("items", []).size():
		var it: Array = round_layout["items"][i]
		if it[0] == room_id:
			var pickup = PICKUP_SCENE.instantiate()
			pickup.name = "RoundItem_%d" % i
			pickup.item_id = it[2]
			pickup.pickup_id = "round_item_%d" % i      # once per round, shared by both
			pickup.position = it[1]
			parent.add_child(pickup)

func _clear_lonely_room(node: Node) -> void:
	var keep := []
	for id in RoundLayout.LONELY:
		keep.append(String(id).get_file())
	for child in node.get_children():
		if child.is_in_group("enemies") and not child.name in keep and not _is_training(child) \
				and not child.has_method("is_story_npc"):
			child.remove_from_group("enemies")
			child.get_parent().remove_child(child)
			child.queue_free()
		else:
			_clear_lonely_room(child)


# A WANDER thing, taken out of a fresh copy of its home room (with everything set on it
# there, and its children — Napstablook's z's). A pickup keeps its home id: taken is taken.
func _take_from_home(id: String) -> Node:
	var room_name := id.get_slice("/", 0)
	var path := "res://scenes/rooms/%s.tscn" % room_name
	if not ResourceLoader.exists(path):
		return null
	var room: Node = (load(path) as PackedScene).instantiate()
	var node = room.get_node_or_null(id.substr(room_name.length() + 1))
	if node:
		if "pickup_id" in node and node.pickup_id == "":
			node.pickup_id = room_name + "/" + node.name
		node.get_parent().remove_child(node)
		_drop_owner(node)
	room.free()
	return node


func _drop_owner(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_drop_owner(c)


func _collect_chest_items(node: Node) -> void:
	for child in node.get_children():
		if "starting_items" in child and "chest_id" in child:
			_chest_start_items.append_array(child.starting_items)
		_collect_chest_items(child)


func _collect_monsters(room: Node, node: Node, room_id: String) -> void:
	for child in node.get_children():
		if child.is_in_group("enemies") and not _is_training(child) and not child.has_method("is_story_npc") \
				and not (child.get("enemy_resource") != null and child.enemy_resource.not_a_kill):
			_location_monsters.append("%s/%s" % [room_id, room.get_path_to(child)])
		_collect_monsters(room, child, room_id)


func monsters_left() -> int:
	var left := 0
	var lonely: Array = round_layout.get("lonely", [])
	for id in location_monster_ids():
		if String(id).get_slice("/", 0) in lonely:
			continue                                   # not there this round
		if not GameManager.is_monster_dead(id):
			left += 1
	return left


# ════════════════════════════════════════
#  MAP
#  Each room says where it is on the minimap (RoomBase.map_rect).
# ════════════════════════════════════════
static var _map_rects := {}
static var _map_scanned := false

# room id → Rect2 in the pixels of the map picture (rooms without one are left out)
func room_map_rects() -> Dictionary:
	if _map_scanned:
		return _map_rects
	_map_scanned = true
	for file in DirAccess.get_files_at(ROOMS_DIR):
		var scene_file := file.trim_suffix(".remap")
		if not scene_file.ends_with(".tscn") or scene_file.begins_with("_"):
			continue
		var packed := load(ROOMS_DIR + scene_file) as PackedScene
		if packed == null:
			continue
		var room := packed.instantiate()
		if "map_rect" in room and room.map_rect.has_area():
			_map_rects[scene_file.get_basename()] = room.map_rect
		room.free()
	return _map_rects


# Sans's map teleport: straight into another room, at its Sans spawn
# (or the Human spawn, or the first marker it has).
func teleport_to_room(player_node: CharacterBody2D, player_key: String, room_id: String) -> bool:
	var room = _load_room(room_id)
	if room == null:
		return false
	var spawn := ""
	for candidate in ["SpawnSans", "SpawnHuman"]:
		if room.has_node("SpawnPoints/" + candidate):
			spawn = candidate
			break
	if spawn == "":
		var points = room.get_node_or_null("SpawnPoints")
		if points == null or points.get_child_count() == 0:
			return false
		spawn = points.get_child(0).name
	transition_room(player_node, player_key, room_id, spawn)
	return true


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

# ════════════════════════════════════════
#  PVP ENCOUNTER & SAME-ROOM CHECK
# ════════════════════════════════════════
func _process(delta: float) -> void:
	_handle_pvp_checks(delta)

func _handle_pvp_checks(delta: float) -> void:
	var h_room = GameManager.get_human()["room"]
	var s_room = GameManager.get_sans()["room"]
	var in_same_room = (h_room == s_room)
	
	if not in_same_room:
		if pvp_grace_timer > 0.0:
			pvp_grace_timer = 0.0
		if is_instance_valid(human_node): human_node.modulate.a = 1.0
		if is_instance_valid(sans_node):  sans_node.modulate.a = 1.0
		return

	# Both players are in the same room!
	if pvp_battle_in_progress:
		return
		
	if pvp_grace_timer > 0.0:
		pvp_grace_timer -= delta
		# Visual flicker effect during grace period
		var flicker = 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.02)
		if is_instance_valid(human_node): human_node.modulate.a = flicker
		if is_instance_valid(sans_node):  sans_node.modulate.a = flicker
		
		# Check if players physically bump into each other:
		if is_instance_valid(human_node) and is_instance_valid(sans_node):
			var dist = human_node.global_position.distance_to(sans_node.global_position)
			if dist < 28.0:
				print("[World] Players collided during grace period! Starting battle...")
				pvp_grace_timer = 0.0
				_trigger_pvp_battle()
				return
				
		if pvp_grace_timer <= 0.0:
			print("[World] Grace period expired in same room! Starting battle...")
			if is_instance_valid(human_node): human_node.modulate.a = 1.0
			if is_instance_valid(sans_node):  sans_node.modulate.a = 1.0
			_trigger_pvp_battle()
	else:
		if is_instance_valid(human_node): human_node.modulate.a = 1.0
		if is_instance_valid(sans_node):  sans_node.modulate.a = 1.0
		_trigger_pvp_battle()

func _trigger_pvp_battle() -> void:
	if pvp_battle_in_progress or _is_any_battle_active():
		return
		
	if GameManager.is_multiplayer:
		if multiplayer.is_server():
			var first_attacker = _determine_first_attacker()
			_start_pvp_battle_multiplayer.rpc(first_attacker)
		else:
			_request_pvp_battle.rpc_id(1)
	else:
		_start_pvp_battle_local(_determine_first_attacker())

@rpc("any_peer", "call_remote", "reliable")
func _request_pvp_battle() -> void:
	if multiplayer.is_server():
		_trigger_pvp_battle()

func _determine_first_attacker() -> String:
	# Rule: The player who was ALREADY in the room attacks first!
	# If Sans entered last, Human was in room -> Human attacks first.
	# If Human entered last, Sans was in room -> Sans attacks first.
	# If both were already in room (last_room_entrant == "") -> 50/50 random!
	if last_room_entrant == "sans":
		return "human"
	elif last_room_entrant == "human":
		return "sans"
	else:
		return "human" if randf() < 0.5 else "sans"

@rpc("call_local", "authority", "reliable")
func _start_pvp_battle_multiplayer(first_attacker: String) -> void:
	_start_pvp_battle_local(first_attacker)

func _start_pvp_battle_local(first_attacker: String) -> void:
	if pvp_battle_in_progress or _is_any_battle_active():
		return
		
	# 1. Cancel any active monster battles first!
	_cancel_active_monster_battles()
	
	pvp_battle_in_progress = true
	pvp_grace_timer = 0.0
	
	if is_instance_valid(human_node): human_node.modulate.a = 1.0
	if is_instance_valid(sans_node):  sans_node.modulate.a = 1.0
	
	var is_human = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)
	var active_node = human_node if is_human else sans_node
	var opponent_node = sans_node if is_human else human_node
	var opponent_key = "sans" if is_human else "human"
	var pvp_enemy_data = _create_pvp_enemy_data(opponent_key)
	
	print("[World] Starting PvP encounter: %s vs %s! First attacker: %s" % [active_node.name, opponent_node.name, first_attacker])
	if _sans_draws_knife_now():
		await _sans_draws_knife()
	BattleTransition.start_encounter(active_node, opponent_node, pvp_enemy_data, "res://scenes/battle/BattleCore.tscn", first_attacker)

func _is_any_battle_active() -> bool:
	for node in get_tree().root.get_children():
		if node is BattleTransition:
			return true
		if node is CanvasLayer:
			for child in node.get_children():
				if child is BattleCore:
					return true
	return false

func _cancel_active_monster_battles() -> void:
	for child in get_tree().root.get_children():
		if child is CanvasLayer:
			for b in child.get_children():
				if b is BattleCore:
					if b.enemy_data and not (b.enemy_data.name.to_lower().contains("sans") or b.enemy_data.name.to_lower().contains("human")):
						child.queue_free()
						break
		elif child is BattleTransition:
			if child.enemy_data and not (child.enemy_data.name.to_lower().contains("sans") or child.enemy_data.name.to_lower().contains("human")):
				child.queue_free()
				
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if "is_in_battle" in enemy:
			enemy.is_in_battle = false
		if "interaction_cooldown" in enemy:
			enemy.interaction_cooldown = 3.0

func _create_pvp_enemy_data(opponent_key: String) -> EnemyData:
	var ed = EnemyData.new()
	if opponent_key == "sans":
		var s_data = GameManager.get_sans()
		ed.name = "Sans"
		ed.max_hp = s_data.get("hp_max", 1)
		ed.attack = s_data.get("at", 1)
		ed.defense = s_data.get("df", 1)
		ed.exp_reward = 200
		ed.gold_reward = 100
		var sans_acts: Array = ["Check", "Reason", "Taunt"]
		ed.act_options = sans_acts
		ed.check_description = "* SANS 1 ATK 1 DEF\n* The easiest enemy.\n* Can only deal 1 damage."
		ed.encounter_text = "Вы чувствуете, как ваши грехи ползут по спине..."
		var sans_quotes: Array = ["грязный братоубийца...", "в такие дни дети как ты...", "должны гореть в аду."]
		ed.speech_quotes = sans_quotes
		if ResourceLoader.exists("res://sprites/player/Sans/simple/soul_sans.png"):
			ed.soul_texture = load("res://sprites/player/Sans/simple/soul_sans.png")
	else:
		var h_data = GameManager.get_human()
		ed.name = "Human"
		ed.max_hp = h_data.get("hp_max", 20)
		ed.attack = h_data.get("at", 10)
		ed.defense = h_data.get("df", 10)
		ed.exp_reward = 500
		ed.gold_reward = 250
		var human_acts: Array = ["Check", "Threaten", "Pity"]
		ed.act_options = human_acts
		ed.check_description = "* ЧЕЛОВЕК LV%d\n* Движим чистой Решимостью." % h_data.get("lv", 1)
		ed.encounter_text = "Человек обнажает оружие с ледяным взглядом..."
		var human_quotes: Array = ["...", "=)", "..."]
		ed.speech_quotes = human_quotes
		if ResourceLoader.exists("res://sprites/player/Frisk/simple/soul_human.png"):
			ed.soul_texture = load("res://sprites/player/Frisk/simple/soul_human.png")
		if ResourceLoader.exists("res://sprites/player/Frisk/simple/FriskWalkV2.png"):
			var atlas = AtlasTexture.new()
			atlas.atlas = load("res://sprites/player/Frisk/simple/FriskWalkV2.png")
			atlas.region = Rect2(0, 0, 24, 38)
			ed.sprite = atlas
	return ed

func on_pvp_fled() -> void:
	pvp_battle_in_progress = false
	pvp_grace_timer = 7.0
	last_room_entrant = ""
	print("[World] Fled from PvP battle! Grace period: 7.0s")

func on_pvp_ended() -> void:
	pvp_battle_in_progress = false
	pvp_grace_timer = 2.0
	last_room_entrant = ""

func respawn_player_at_start(player_key: String) -> void:
	var spawn_name = "SpawnHuman" if player_key == "human" else "SpawnSans"
	var player_node = human_node if player_key == "human" else sans_node
	var start_room = GameManager.HUMAN_START_ROOM if player_key == "human" else GameManager.SANS_START_ROOM
	GameManager.update_player_room(player_key, start_room)
	var room_node = _load_room(start_room)
	if room_node: room_node.position = Vector2.ZERO
	_place_player(player_node, player_key, spawn_name)
	_update_visibility()
	print("[World] %s respawned at %s in %s" % [player_key, spawn_name, start_room])


# Settings → "Skip the tutorial": each PC skips it for the player(s) it plays.
# The Human starts after the Dummy, Sans after the Froggit; the call still waits for both.
func _skip_tutorial() -> void:
	await get_tree().process_frame
	if _plays_here(human_node):
		var intro = get_node_or_null("HumanIntro")
		if intro:
			intro.skip()
	if _plays_here(sans_node):
		var sans_intro = SANS_INTRO.new()
		get_tree().root.add_child(sans_intro)
		sans_intro.skip_to_call(sans_node)


func _plays_here(player: Node) -> bool:
	if player == null:
		return false
	if not GameManager._pvp_online():
		return true                      # one PC plays both
	return "is_controlled" in player and player.is_controlled


# The Dummy is not dust: it stays, torn, and can't be fought again.
func _is_training(monster: Node) -> bool:
	var data = monster.get("enemy_resource")
	return data != null and data.training


func _tear(monster: Node) -> void:
	monster.remove_from_group("enemies")
	if "is_in_battle" in monster:
		monster.is_in_battle = true          # never starts a fight again
	monster.set_deferred("monitoring", false)
	var spr: Sprite2D = monster.get_node_or_null("Sprite2D")
	var data = monster.get("enemy_resource")
	if spr and data and data.torn_sprite:
		spr.texture = data.torn_sprite
		spr.hframes = 1
		spr.frame = 0


# Someone left the Ruins to Snowdin: the round is over (scripts/ui/round_over.gd).
func _on_round_over(key: String) -> void:
	if get_tree().root.get_node_or_null("RoundOver"):
		return
	var screen = preload("res://scripts/ui/round_over.gd").new()
	screen.name = "RoundOver"
	get_tree().root.add_child(screen)
	screen.show_for(key)


# Before a fight with the Human: Sans in his hood (LV 4+, sans.gd HOOD_FROM_LV), higher LV than the Human and with the
# knife on him, draws it — two frames, a moment, then the battle.
const SANS_KNIFE_FRAMES := [
	preload("res://sprites/player/Sans/simple/sans_hood_knife_0.png"),
	preload("res://sprites/player/Sans/simple/sans_hood_knife_1.png"),
]

func _sans_draws_knife_now() -> bool:
	var s: Dictionary = GameManager.world_state["sans"]
	var h: Dictionary = GameManager.world_state["human"]
	return not GameManager.secret_jamal and int(s.get("lv", 1)) >= 4 \
		and int(s.get("lv", 1)) > int(h.get("lv", 1)) and GameManager.carries_knife("sans")


func _sans_draws_knife() -> void:
	if not is_instance_valid(sans_node):
		return
	var anim: AnimatedSprite2D = sans_node.get_node_or_null("AnimatedSprite2D")
	for p in [human_node, sans_node]:
		if is_instance_valid(p):
			p.set_physics_process(false)
	var spr := Sprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if anim:
		spr.position = anim.position
		spr.offset = anim.offset
		spr.centered = anim.centered
		spr.scale = anim.scale
		anim.visible = false
	sans_node.add_child(spr)
	spr.texture = SANS_KNIFE_FRAMES[0]
	await get_tree().create_timer(0.35).timeout
	spr.texture = SANS_KNIFE_FRAMES[1]
	await get_tree().create_timer(0.7).timeout
	spr.queue_free()
	if anim:
		anim.visible = true
