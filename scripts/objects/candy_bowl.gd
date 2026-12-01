# candy_bowl.gd — the bowl of monster candy ("Возьмите одну."). Walk up, press Z.
#
# `candies` lie in it for both players together; each player may take `per_player`.
# Who took what is shared like item pickups (GameManager.take_pickup with ids
# "<bowl id>#1", "#2", ...), so it is synced online and undone by a rollback.
# Empty: the bowl lies on the floor, candy spilled around.
extends Area2D

const TEX_FULL := preload("res://sprites/objects/ruins/candy_bowl_full.png")
const TEX_EMPTY := preload("res://sprites/objects/ruins/candy_bowl_empty.png")
const FONT_PATH := "res://fonts/DeterminationMono.otf"
const MESSAGE_TIME := 2.2

@export var item_id := "candy"
@export var candies := 4
@export var per_player := 1
## Empty: "<room scene>/<node name>".
@export var bowl_id := ""

var player_nearby: Node = null
var _sprite: Sprite2D
var _box: Panel
var _label: Label
var _token := 0


func _ready() -> void:
	set_collision_mask_value(2, true)
	set_collision_mask_value(3, true)
	body_entered.connect(func(b): if b.is_in_group("players") and not ("is_controlled" in b and not b.is_controlled): player_nearby = b)
	body_exited.connect(func(b): if b == player_nearby: player_nearby = null)
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position = Vector2(0, -13)
	add_child(_sprite)
	_build_box()
	GameManager.state_changed.connect(_refresh)
	_refresh.call_deferred()


func _id() -> String:
	return bowl_id if bowl_id != "" else RuinsSwitch.room_of(self) + "/" + name


func _left() -> int:
	var n := 0
	for i in candies:
		if not GameManager.is_pickup_taken("%s#%d" % [_id(), i + 1]):
			n += 1
	return n


func _taken_by(key: String) -> int:
	var n := 0
	var pickups: Dictionary = GameManager.world_state.get("pickups", {})
	for i in candies:
		if pickups.get("%s#%d" % [_id(), i + 1], "") == key:
			n += 1
	return n


func _refresh() -> void:
	_sprite.texture = TEX_FULL if _left() > 0 else TEX_EMPTY


func _unhandled_input(event: InputEvent) -> void:
	if player_nearby == null or not event.is_action_pressed("interact"):
		return
	if "menu_open" in player_nearby and player_nearby.menu_open:
		return
	get_viewport().set_input_as_handled()
	var key := "human" if player_nearby.is_in_group("human") else "sans"
	if _left() == 0:
		_say("* Миска пуста. Конфеты рассыпаны по полу.")
	elif _taken_by(key) >= per_player:
		_say("* На миске написано: «Возьмите одну.»")
	else:
		for i in candies:
			var id := "%s#%d" % [_id(), i + 1]
			if not GameManager.is_pickup_taken(id):
				if not GameManager.add_item(key, item_id):
					_say("* Карманы полны.")
					return
				GameManager.take_pickup(id, key)
				break
		var name_txt: String = GameManager.get_item_data(item_id).get("name", item_id)
		_say("* Ты берёшь одну: %s." % name_txt if key == "human" else "* Санс берёт одну. «всего одну. честно.»")
	_refresh()


func _say(text: String) -> void:
	_label.text = text
	_box.visible = true
	_token += 1
	var mine := _token
	await get_tree().create_timer(MESSAGE_TIME).timeout
	if mine == _token:
		_box.visible = false


func _build_box() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_box = Panel.new()
	_box.position = Vector2(200, 470)
	_box.size = Vector2(752, 100)
	_box.visible = false
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(4)
	_box.add_theme_stylebox_override("panel", style)
	layer.add_child(_box)
	_label = Label.new()
	_label.position = Vector2(24, 18)
	_label.size = Vector2(704, 70)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	if ResourceLoader.exists(FONT_PATH):
		_label.add_theme_font_override("font", load(FONT_PATH))
	_box.add_child(_label)
