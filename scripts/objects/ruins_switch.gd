# ruins_switch.gd — a switch in the Ruins.
#   kind "wall"  — walk up to it, press Z (draws the switch sprite).
#   kind "floor" — a pressure plate already drawn on the floor picture: stepping on it
#                  presses it (give it a small CollisionShape2D over the plate).
#
# It lowers every RuinsSpikes in this room with the same `group`.
#   mode "once"   — stays pressed, spikes stay down (like the switches of the Ruins).
#   mode "toggle" — press again to raise them: one player can shut the way for the other.
# Who may press it: `allowed` (any / human / sans).
# Pressed or not is the spikes' shared state, so it is synced and rolled back with them.
class_name RuinsSwitch
extends Area2D

const TEX_OFF := preload("res://sprites/objects/ruins/switch_off.png")
const TEX_ON := preload("res://sprites/objects/ruins/switch_on.png")
const SFX := "res://sounds/sfx/switch"     # optional: switch.ogg / .wav / .mp3

@export var group := "spikes"
@export_enum("wall", "floor") var kind := "wall"
@export_enum("once", "toggle") var mode := "once"
@export_enum("any", "human", "sans") var allowed := "any"
## The spikes this switch drives start up (keep it the same as on the spikes).
@export var start_raised := true

var player_nearby: Node = null
var _sprite: Sprite2D


func _ready() -> void:
	set_collision_mask_value(2, true)   # human
	set_collision_mask_value(3, true)   # sans
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if kind == "wall":
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	GameManager.trap_changed.connect(func(_id, _up): _refresh())
	GameManager.state_changed.connect(_refresh)
	_refresh()


# The room scene this node belongs to (its file name), e.g. "Room_09".
static func room_of(node: Node) -> String:
	var n := node
	while n:
		if n.owner == null and n.scene_file_path != "":
			return n.scene_file_path.get_file().get_basename()
		if n.owner and n.owner.scene_file_path != "":
			return n.owner.scene_file_path.get_file().get_basename()
		n = n.get_parent()
	return "?"


func trap_id() -> String:
	return room_of(self) + "/" + group


func is_pressed() -> bool:
	return not GameManager.is_trap_raised(trap_id(), start_raised)


func _refresh() -> void:
	if _sprite:
		_sprite.texture = TEX_ON if is_pressed() else TEX_OFF
	queue_redraw()


# A pressed floor plate is drawn sunk in (darker) over the plate in the picture.
func _draw() -> void:
	if kind != "floor" or not is_pressed():
		return
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var size: Vector2 = child.shape.size
			draw_rect(Rect2(child.position - size / 2, size), Color(0, 0, 0, 0.35))


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("players") or ("is_controlled" in body and not body.is_controlled):
		return
	var key := "human" if body.is_in_group("human") else "sans"
	# Rooms all sit at (0, 0): ignore a player who is standing in another room.
	var world = get_tree().root.get_node_or_null("World")
	if world and not world.is_player_in_room_of(key, self):
		return
	if kind == "floor":
		press(key)
	else:
		player_nearby = body


func _on_body_exited(body: Node) -> void:
	if body == player_nearby:
		player_nearby = null


func _unhandled_input(event: InputEvent) -> void:
	if player_nearby == null or not event.is_action_pressed("interact"):
		return
	if "menu_open" in player_nearby and player_nearby.menu_open:
		return
	var key := "human" if player_nearby.is_in_group("human") else "sans"
	if press(key):
		get_viewport().set_input_as_handled()


# True if it did something.
func press(key: String) -> bool:
	if allowed != "any" and allowed != key:
		return false
	if is_pressed() and mode == "once":
		return false
	GameManager.set_trap_raised(trap_id(), is_pressed())   # pressed → raise again (toggle)
	_play_click()
	return true


func _play_click() -> void:
	for ext in [".ogg", ".wav", ".mp3"]:
		if ResourceLoader.exists(SFX + ext):
			var p := AudioStreamPlayer.new()
			p.stream = load(SFX + ext)
			add_child(p)
			p.finished.connect(p.queue_free)
			p.play()
			return
