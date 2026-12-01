# item_pickup.gd — an item lying on the floor. Walk up, press Z, it goes to your inventory.
#
# Drop scenes/objects/ItemPickup.tscn into a room and set `item_id`
# (any key of GameManager.ITEMS: knife, ribbon, candy, heal_small, hotdog, ketchup ...).
# Every pickup exists once per game: when one player takes it, it is gone for the other
# too (synced over the network). That makes items something to race for.
extends Area2D

@export var item_id: String = "candy"
## Leave empty: the id becomes "<room scene>/<node name>", unique as long as node names are.
@export var pickup_id: String = ""
## Who may take it.
@export_enum("any", "human", "sans") var allowed: String = "any"
## Optional sprite. Empty: the item's icon from sprites/items/<id>.png, or a small glint.
@export var texture: Texture2D

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const MESSAGE_TIME := 2.2

var player_nearby: Node = null
var player_key := ""
var _taken := false
var _t := 0.0
var _sprite: Sprite2D
var _msg_box: Panel
var _msg_label: Label
var _msg_token := 0


func _ready() -> void:
	if pickup_id == "":
		pickup_id = _room_name() + "/" + name
	if not GameManager.ITEMS.has(item_id):
		push_warning("[ItemPickup] %s: unknown item '%s'" % [pickup_id, item_id])
	set_collision_mask_value(2, true)  # human
	set_collision_mask_value(3, true)  # sans
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if texture == null:
		texture = GameManager.item_icon(item_id)  # sprites/items/<id>.png
	if texture:
		_sprite = Sprite2D.new()
		_sprite.texture = texture
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	_build_message_box()
	GameManager.state_changed.connect(_sync)
	_sync()


func _room_name() -> String:
	if owner and owner.scene_file_path != "":
		return owner.scene_file_path.get_file().get_basename()
	return str(get_parent().name)


func _sync() -> void:
	_taken = GameManager.is_pickup_taken(pickup_id)
	if _sprite:
		_sprite.visible = not _taken
	queue_redraw()


func _process(delta: float) -> void:
	if not _taken:
		_t += delta
		if _sprite:
			_sprite.position.y = roundf(sin(_t * 3.0) * 1.5)  # gentle bob
		queue_redraw()


# A little twinkling star where the item lies.
func _draw() -> void:
	if _taken or _sprite:
		return
	var r := 3.0 + 1.5 * absf(sin(_t * 4.0))
	var col := Color(1.0, 0.95, 0.5, 0.75 + 0.25 * sin(_t * 6.0))
	draw_line(Vector2(-r, 0), Vector2(r, 0), col, 2.0)
	draw_line(Vector2(0, -r), Vector2(0, r), col, 2.0)
	draw_rect(Rect2(-1, -1, 2, 2), Color.WHITE)


# ════════════════════════════════════════
#  PICKING UP
# ════════════════════════════════════════
func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("players"):
		return
	if "is_controlled" in body and not body.is_controlled:
		return
	player_nearby = body
	player_key = "human" if body.is_in_group("human") else "sans"


func _on_body_exited(body: Node) -> void:
	if body == player_nearby:
		player_nearby = null
		player_key = ""


func _unhandled_input(event: InputEvent) -> void:
	if _taken or player_nearby == null or not event.is_action_pressed("interact"):
		return
	if "menu_open" in player_nearby and player_nearby.menu_open:
		return
	get_viewport().set_input_as_handled()
	try_take(player_key)


# Returns true if the item went into `key`'s inventory.
func try_take(key: String) -> bool:
	if _taken:
		return false
	var item_name: String = GameManager.get_item_data(item_id).get("name", item_id)
	if allowed != "any" and allowed != key:
		_say("* %s.\n* Это не для тебя." % item_name)
		return false
	if not GameManager.add_item(key, item_id):
		_say("* %s.\n* Инвентарь полон." % item_name)
		return false
	GameManager.take_pickup(pickup_id, key)
	_say("* Получено: %s." % item_name)
	return true


# ════════════════════════════════════════
#  MESSAGE BOX
# ════════════════════════════════════════
func _build_message_box() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_msg_box = Panel.new()
	_msg_box.position = Vector2(200, 500)
	_msg_box.size = Vector2(752, 110)
	_msg_box.visible = false
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(4)
	_msg_box.add_theme_stylebox_override("panel", style)
	layer.add_child(_msg_box)
	_msg_label = Label.new()
	_msg_label.position = Vector2(24, 16)
	_msg_label.size = Vector2(704, 80)
	_msg_label.add_theme_font_size_override("font_size", 22)
	if ResourceLoader.exists(FONT_PATH):
		_msg_label.add_theme_font_override("font", load(FONT_PATH))
	_msg_box.add_child(_msg_label)


func _say(text: String) -> void:
	_msg_label.text = text
	_msg_box.visible = true
	_msg_token += 1
	var token := _msg_token
	await get_tree().create_timer(MESSAGE_TIME).timeout
	if is_instance_valid(self) and token == _msg_token:
		_msg_box.visible = false
