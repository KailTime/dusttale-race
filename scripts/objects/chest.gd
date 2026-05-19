# chest.gd — Interactable chest object
# Attach to Chest Area2D nodes
extends Area2D

@export var chest_id: String = "chest_01"
@export var items: Array[String] = ["heal_small"]   # items inside on first open

var is_open: bool = false
var player_nearby: bool = false
var nearby_player: Node = null

@onready var sprite: Sprite2D = $Sprite2D   # swap for AnimatedSprite2D if animated

func _ready() -> void:
	# Register in GameManager if not already tracked
	var chests = GameManager.get_chests()
	if not chests.has(chest_id):
		chests[chest_id] = {
			"open": false,
			"room": get_parent().get_parent().room_id if get_parent().get_parent().has_method("_register_chest") else "unknown",
			"items": items
		}

	# Sync visual state
	set_meta("chest_id", chest_id)
	_sync_visual()
	GameManager.state_changed.connect(_sync_visual)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("players"):
		player_nearby = true
		nearby_player = body
		# Show "press interact" prompt
		get_tree().call_group("hud", "show_interact_prompt", "Open Chest")

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("players"):
		player_nearby = false
		nearby_player = null
		get_tree().call_group("hud", "hide_interact_prompt")

func _process(_delta: float) -> void:
	if player_nearby and Input.is_action_just_pressed("interact"):
		_try_open()

func _try_open() -> void:
	var chests = GameManager.get_chests()
	if chests[chest_id]["open"]:
		print("[Chest] Already open.")
		return

	# Different behavior per player type
	if nearby_player and nearby_player.is_in_group("human"):
		_open_as_human()
	elif nearby_player and nearby_player.is_in_group("sans"):
		_open_as_sans()

func _open_as_human() -> void:
	# Human opens chest normally — gets items
	GameManager.open_chest(chest_id)
	var items_inside = GameManager.get_chests()[chest_id]["items"]
	# Add to inventory (placeholder — expand when inventory system exists)
	var human = GameManager.get_human()
	human["inventory"] += items_inside
	print("[Chest] Human opened chest. Got: ", items_inside)
	_sync_visual()

func _open_as_sans() -> void:
	# Sans breaks the chest — destroys it (denying Human the items)
	# Could also yield EXP or stamina cost
	GameManager.open_chest(chest_id)  # mark as open = destroyed
	print("[Chest] Sans destroyed chest.")
	_sync_visual()

# ──────────────────────────────────────────
#  Visual sync
# ──────────────────────────────────────────
func set_open(open: bool) -> void:
	is_open = open
	_sync_visual()

func _sync_visual() -> void:
	var chests = GameManager.get_chests()
	if not chests.has(chest_id):
		return
	is_open = chests[chest_id]["open"]
	# TODO: swap sprite frame / play open animation
	# sprite.frame = 1 if is_open else 0
	modulate = Color(0.4, 0.4, 0.4) if is_open else Color(1, 1, 1)
