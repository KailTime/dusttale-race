# shop.gd — a shop: walk up, press Z, buy with your own gold (world_state[key]["gold"]).
#
# Any seller: set `goods` (item ids from GameManager.ITEMS) and `prices` (same order),
# a title and the words it greets you with (one text for the Human, one for Sans).
# ↑ ↓ choose, Z buy, X (or "Уйти") leave. Both players shop with their own gold.
# First used by the spider bake sale (Room_21, the two webs).
extends Area2D

const FONT_PATH := "res://fonts/DeterminationMono.otf"

@export var shop_title := "Магазин"
@export var goods: Array[String] = []
@export var prices: Array[int] = []
@export_multiline var greeting := "* Что-нибудь купишь?"
@export_multiline var greeting_sans := ""
@export_multiline var bought_text := "* Спасибо за покупку!"

var player_nearby: Node = null
var _open := false
var _who: Node = null
var _key := "human"
var _cursor := 0
var _layer: CanvasLayer
var _rows: Array[Label] = []
var _info: Label
var _gold: Label
var _soul: Control
var _font: Font


func _ready() -> void:
	set_collision_mask_value(2, true)
	set_collision_mask_value(3, true)
	body_entered.connect(func(b): if b.is_in_group("players") and not ("is_controlled" in b and not b.is_controlled): player_nearby = b)
	body_exited.connect(func(b): if b == player_nearby: player_nearby = null)
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if _open:
		_shop_input(event)
		return
	if player_nearby == null or not event.is_action_pressed("interact"):
		return
	if "menu_open" in player_nearby and player_nearby.menu_open:
		return
	get_viewport().set_input_as_handled()
	_open_shop(player_nearby)


func _open_shop(player: Node) -> void:
	_who = player
	_key = "sans" if player.is_in_group("sans") else "human"
	_open = true
	_cursor = 0
	player.set_physics_process(false)
	if "velocity" in player:
		player.velocity = Vector2.ZERO
	_build()
	_info.text = greeting_sans if (_key == "sans" and greeting_sans != "") else greeting
	_refresh()


func _close() -> void:
	_open = false
	if is_instance_valid(_layer):
		_layer.queue_free()
	if is_instance_valid(_who):
		_who.set_physics_process(true)
	_who = null


func _shop_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	var n := goods.size() + 1                          # + "Уйти"
	if event.is_action("ui_down") or event.keycode in [KEY_DOWN, KEY_S]:
		_cursor = (_cursor + 1) % n
		_info.text = _describe()
	elif event.is_action("ui_up") or event.keycode in [KEY_UP, KEY_W]:
		_cursor = (_cursor - 1 + n) % n
		_info.text = _describe()
	elif event.is_action("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		_close()
		return
	elif event.is_action("interact") or event.keycode == KEY_Z:
		if _cursor >= goods.size():
			_close()
			return
		_buy(_cursor)
	_refresh()


func _buy(i: int) -> void:
	var price: int = prices[i] if i < prices.size() else 0
	var p: Dictionary = GameManager.world_state[_key]
	var name_txt: String = GameManager.get_item_data(goods[i]).get("name", goods[i])
	if int(p.get("gold", 0)) < price:
		_info.text = "* Не хватает золота."
		return
	if not GameManager.add_item(_key, goods[i]):
		_info.text = "* Карманы полны."
		return
	p["gold"] = int(p.get("gold", 0)) - price
	GameManager.state_changed.emit()
	_info.text = "* Куплено: %s.\n%s" % [name_txt, bought_text]


func _describe() -> String:
	if _cursor >= goods.size():
		return "* Уйти."
	return GameManager.item_description(goods[_cursor], _key)


func _refresh() -> void:
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", Color(1, 0.92, 0.016) if i == _cursor else Color.WHITE)
	_gold.text = "%dG" % int(GameManager.world_state[_key].get("gold", 0))
	var sel := _rows[_cursor]
	_soul.position = sel.position + Vector2(-26, 6)


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 55
	add_child(_layer)
	var panel := Panel.new()
	panel.position = Vector2(176, 300)
	panel.size = Vector2(800, 300)
	var st := StyleBoxFlat.new()
	st.bg_color = Color.BLACK
	st.border_color = Color.WHITE
	st.set_border_width_all(4)
	panel.add_theme_stylebox_override("panel", st)
	_layer.add_child(panel)
	_label(panel, shop_title, Vector2(24, 14), 24, Color(1, 0.92, 0.016))
	_gold = _label(panel, "", Vector2(680, 14), 24, Color(1, 0.92, 0.016))
	_rows.clear()
	for i in goods.size():
		var nm: String = GameManager.get_item_data(goods[i]).get("name", goods[i])
		var price: int = prices[i] if i < prices.size() else 0
		_rows.append(_label(panel, "%s — %dG" % [nm, price], Vector2(60, 64 + i * 36), 22, Color.WHITE))
	_rows.append(_label(panel, "Уйти", Vector2(60, 64 + goods.size() * 36), 22, Color.WHITE))
	_info = _label(panel, "", Vector2(420, 64), 20, Color(0.85, 0.85, 0.85))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size = Vector2(356, 200)
	_soul = SoulCursor.make(_key, 16)
	panel.add_child(_soul)
	_label(panel, "↑ ↓  Z — купить   X — уйти", Vector2(24, 262), 14, Color(0.55, 0.55, 0.55))


func _label(parent: Control, text: String, pos: Vector2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font:
		l.add_theme_font_override("font", _font)
	parent.add_child(l)
	return l
