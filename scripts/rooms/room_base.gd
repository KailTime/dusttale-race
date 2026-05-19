# room_base.gd — Attach to every Room scene root node
extends Node2D

# Override in each room scene to set the room's ID
@export var room_id: String = "Room_01"

# Override to register initial state for this room in GameManager
# Called only once on first load; subsequent loads read existing state
func _ready() -> void:
	_register_initial_state()
	_apply_world_state()
	GameManager.state_changed.connect(_apply_world_state)

# ──────────────────────────────────────────
#  Register initial state (only if not already in GameManager)
# ──────────────────────────────────────────
func _register_initial_state() -> void:
	# Each room overrides this to add its monsters/chests to GameManager
	# if they don't already exist (first time loading this room)
	pass

# ──────────────────────────────────────────
#  Apply world state to scene visuals
# ──────────────────────────────────────────
func _apply_world_state() -> void:
	_sync_monsters()
	_sync_chests()
	_sync_traps()

func _sync_monsters() -> void:
	var monsters_node = get_node_or_null("MonsterSpawns")
	if monsters_node == null:
		return
	# For each spawn point, show/hide monster based on alive state
	for spawn in monsters_node.get_children():
		var monster_id = spawn.get_meta("monster_id", "")
		if monster_id == "":
			continue
		var monsters = GameManager.get_monsters()
		if monsters.has(monster_id):
			var alive = monsters[monster_id]["alive"]
			# If you have a monster scene instance as child of spawn:
			var monster_node = spawn.get_node_or_null("Monster")
			if monster_node:
				monster_node.visible = alive
				if monster_node.has_method("set_process"):
					monster_node.set_process(alive)
					monster_node.set_physics_process(alive)

func _sync_chests() -> void:
	var objects_node = get_node_or_null("Objects")
	if objects_node == null:
		return
	for obj in objects_node.get_children():
		if obj.has_meta("chest_id"):
			var chest_id = obj.get_meta("chest_id")
			var chests = GameManager.get_chests()
			if chests.has(chest_id) and obj.has_method("set_open"):
				obj.set_open(chests[chest_id]["open"])

func _sync_traps() -> void:
	pass  # will expand when traps are implemented


# ──────────────────────────────────────────
#  Helper: register a monster for this room
# ──────────────────────────────────────────
func _register_monster(monster_id: String, hp: int, exp_reward: int) -> void:
	var monsters = GameManager.get_monsters()
	if not monsters.has(monster_id):
		monsters[monster_id] = {
			"alive": true,
			"room": room_id,
			"hp": hp,
			"exp_reward": exp_reward
		}

func _register_chest(chest_id: String, items: Array) -> void:
	var chests = GameManager.get_chests()
	if not chests.has(chest_id):
		chests[chest_id] = {
			"open": false,
			"room": room_id,
			"items": items
		}
