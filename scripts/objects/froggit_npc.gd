# froggit_npc.gd — a monster standing in a room (Froggit, Whimsun, Loox ...).
# The Human walks into it → battle. Sans walks up → he can talk, fight or leave.
# Which monster it is: `enemy_resource`. The look: the Sprite2D in the scene; with
# hframes > 1 it plays its frames as an idle animation.
extends Area2D
class_name FroggitNPC

const IDLE_FRAME_TIME := 0.45

@export var enemy_resource: EnemyData = preload("res://enemies/froggit.tres")
@export var battle_scene_path: String = "res://scenes/battle/BattleCore.tscn"

var player_nearby: Node = null
var is_in_battle: bool = false
var is_dialogue_open: bool = false
var dialogue_step: int = 0
var selected_choice: int = 0 # 0 = Атаковать, 1 = Уйти
var interaction_cooldown: float = 0.0

var canvas_layer: CanvasLayer
var dialog_box: PanelContainer
var dialog_label: Label
var choice_container: HBoxContainer
var choice_soul: TextureRect
var atk_label: Label
var leave_label: Label
var current_interactor_key: String = "sans"
var font_res: Font
var _idle_t := 0.0
@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		font_res = load("res://fonts/DeterminationMono.otf")
	elif ResourceLoader.exists("res://fonts/DeterminationMono.ttf"):
		font_res = load("res://fonts/DeterminationMono.ttf")
		
	add_to_group("enemies")
	set_collision_mask_value(2, true) # human
	set_collision_mask_value(3, true) # sans
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	_create_dialogue_ui()

func _process(delta: float) -> void:
	if interaction_cooldown > 0.0:
		interaction_cooldown -= delta
	if _sprite and _sprite.hframes > 1:
		_idle_t += delta
		# two frames back and forth (frames 0 and 1); the rest are for later
		_sprite.frame = int(_idle_t / IDLE_FRAME_TIME) % mini(2, _sprite.hframes)

func _on_body_entered(body: Node) -> void:
	if is_in_battle or interaction_cooldown > 0.0:
		return
		
	# In multiplayer, only the locally controlled player should trigger encounters on this peer!
	if "is_controlled" in body and not body.is_controlled:
		return
		
	player_nearby = body
	
	if body.is_in_group("human"):
		# Human triggers battle immediately!
		_trigger_battle(body)
	elif body.is_in_group("sans"):
		# Sans understands monsters — opens dialogue with choice!
		_start_sans_dialogue(body)

func _on_body_exited(body: Node) -> void:
	if body == player_nearby:
		if is_dialogue_open:
			_close_dialogue()
		player_nearby = null

func _create_dialogue_ui() -> void:
	canvas_layer = CanvasLayer.new()
	canvas_layer.layer = 50
	add_child(canvas_layer)
	
	dialog_box = PanelContainer.new()
	dialog_box.visible = false
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 1)
	style.border_color = Color(1, 1, 1, 1)
	style.set_border_width_all(4)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	dialog_box.add_theme_stylebox_override("panel", style)
	
	dialog_box.position = Vector2(200, 420)
	dialog_box.size = Vector2(752, 170)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	dialog_box.add_child(vbox)
	
	dialog_label = Label.new()
	dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_res:
		dialog_label.add_theme_font_override("font", font_res)
		dialog_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(dialog_label)
	
	choice_container = HBoxContainer.new()
	choice_container.add_theme_constant_override("separation", 14)
	choice_container.visible = false
	vbox.add_child(choice_container)
	
	choice_soul = SoulCursor.make_small("sans", 16)
	
	atk_label = Label.new()
	atk_label.text = "Атаковать"
	if font_res:
		atk_label.add_theme_font_override("font", font_res)
		atk_label.add_theme_font_size_override("font_size", 22)
		
	leave_label = Label.new()
	leave_label.text = "Уйти"
	if font_res:
		leave_label.add_theme_font_override("font", font_res)
		leave_label.add_theme_font_size_override("font_size", 22)
		
	canvas_layer.add_child(dialog_box)

func _start_sans_dialogue(sans_node: Node) -> void:
	is_dialogue_open = true
	dialogue_step = 0
	selected_choice = 0
	current_interactor_key = "sans" if (sans_node and sans_node.is_in_group("sans")) else "human"
	if sans_node:
		sans_node.set_physics_process(false)
		if "velocity" in sans_node:
			sans_node.velocity = Vector2.ZERO
			
	dialog_box.visible = true
	_show_step_0()

func _show_step_0() -> void:
	if is_instance_valid(choice_container):
		choice_container.visible = false
	var meet := enemy_resource.sans_meet_text if enemy_resource else ""
	dialog_label.text = meet if meet != "" else "* Фроггит: Ква ква? (новый монстр?)\n* Санс: .   .   ."

func _show_step_1() -> void:
	dialog_label.text = "* Фроггит ждёт твоего решения."
	choice_container.visible = true
	
	# Update soul texture based on interactor
	var path = SoulCursor.SOUL_SANS_SMALL if current_interactor_key == "sans" else SoulCursor.SOUL_HUMAN_SMALL
	if ResourceLoader.exists(path):
		choice_soul.texture = load(path)
		
	for c in choice_container.get_children():
		choice_container.remove_child(c)
		
	if selected_choice == 0:
		choice_container.add_child(choice_soul)
		choice_container.add_child(atk_label)
		var sp = Control.new()
		sp.custom_minimum_size = Vector2(40, 0)
		choice_container.add_child(sp)
		choice_container.add_child(leave_label)
		atk_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.1))
		leave_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	else:
		choice_container.add_child(atk_label)
		var sp = Control.new()
		sp.custom_minimum_size = Vector2(40, 0)
		choice_container.add_child(sp)
		choice_container.add_child(choice_soul)
		choice_container.add_child(leave_label)
		atk_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		leave_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.1))

func _unhandled_input(event: InputEvent) -> void:
	if not is_dialogue_open or is_in_battle:
		return
		
	var is_interact = event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z))
	
	if dialogue_step == 0:
		if is_interact:
			dialogue_step = 1
			_show_step_1()
			get_viewport().set_input_as_handled()
	elif dialogue_step == 1:
		if event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
			selected_choice = 1
			_show_step_1()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
			selected_choice = 0
			_show_step_1()
			get_viewport().set_input_as_handled()
		elif is_interact:
			_confirm_sans_choice()
			get_viewport().set_input_as_handled()

func _confirm_sans_choice() -> void:
	_close_dialogue()
	if selected_choice == 0:
		# Атаковать -> старт битвы
		if player_nearby:
			_trigger_battle(player_nearby)
	else:
		# Уйти -> свободное перемещение с кулдауном
		interaction_cooldown = 1.5
		if player_nearby:
			player_nearby.set_physics_process(true)

func _close_dialogue() -> void:
	is_dialogue_open = false
	dialog_box.visible = false

func _trigger_battle(player_node: Node) -> void:
	if is_in_battle: return
	is_in_battle = true
	_close_dialogue()
	
	BattleTransition.start_encounter(player_node, self, enemy_resource, battle_scene_path)

func on_defeated() -> void:
	is_in_battle = false
	interaction_cooldown = 2.0
	modulate.a = 1.0

func on_spared() -> void:
	is_in_battle = false
	interaction_cooldown = 2.0
	modulate.a = 1.0
