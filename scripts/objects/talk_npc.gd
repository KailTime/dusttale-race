# talk_npc.gd — someone to talk to in a room (Toriel ...). Walk up, press Z.
#
# The Human and Sans hear different lines (lines_human / lines_sans); Z turns the page,
# the last Z closes the box. The player stands still while the box is open.
# A solid body (SolidBody in the scene) keeps players from walking through.
extends Area2D

@export var lines_human: Array[String] = ["* ..."]
@export var lines_sans: Array[String] = ["* ..."]

const FONT_PATH := "res://fonts/DeterminationMono.otf"

var player_nearby: Node = null
var talking: Node = null          # the player who is listening right now
var _lines: Array[String] = []
var _page := 0
var _box: Panel
var _label: Label


func _ready() -> void:
	set_collision_mask_value(2, true)   # human
	set_collision_mask_value(3, true)   # sans
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_box()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("players") and not ("is_controlled" in body and not body.is_controlled):
		player_nearby = body


func _on_body_exited(body: Node) -> void:
	if body == player_nearby:
		player_nearby = null


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if talking:
		get_viewport().set_input_as_handled()
		_next_page()
	elif player_nearby and not ("menu_open" in player_nearby and player_nearby.menu_open):
		get_viewport().set_input_as_handled()
		start(player_nearby)


func start(player: Node) -> void:
	talking = player
	_lines = lines_sans if player.is_in_group("sans") else lines_human
	if _lines.is_empty():
		_lines = ["* ..."]
	_page = 0
	player.set_physics_process(false)
	if "velocity" in player:
		player.velocity = Vector2.ZERO
	_label.text = _lines[0]
	_box.visible = true


func _next_page() -> void:
	_page += 1
	if _page < _lines.size():
		_label.text = _lines[_page]
		return
	_box.visible = false
	if is_instance_valid(talking):
		talking.set_physics_process(true)
	talking = null


func _build_box() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_box = Panel.new()
	_box.position = Vector2(200, 440)
	_box.size = Vector2(752, 170)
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
	_label.size = Vector2(704, 134)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	if ResourceLoader.exists(FONT_PATH):
		_label.add_theme_font_override("font", load(FONT_PATH))
	_box.add_child(_label)
