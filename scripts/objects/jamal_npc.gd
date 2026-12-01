extends Area2D
class_name JamalNPC

@export var enemy_resource: EnemyData = preload("res://enemies/Jamal.tres")
@export var battle_scene_path: String = "res://scenes/battle/BattleCore.tscn"

var player_nearby: Node = null
var is_dialogue_open: bool = false
var is_in_battle: bool = false
var dialogue_step: int = 0
var selected_choice: int = 0 # 0 = Да, 1 = Нет

var canvas_layer: CanvasLayer
var dialog_box: PanelContainer
var dialog_label: Label
var choice_container: HBoxContainer
var choice_soul: TextureRect
var yes_label: Label
var no_label: Label
var font_res: Font

var center_msg_label: Label
var achievement_panel: PanelContainer
var achievement_label: Label

var prompt_badge: PanelContainer
var prompt_badge_label: Label

func _ready() -> void:
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		font_res = load("res://fonts/DeterminationMono.otf")
		
	add_to_group("enemies")
	set_collision_mask_value(2, true) # human
	set_collision_mask_value(3, true) # sans
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	_create_prompt_badge()
	_create_dialogue_ui()

func _create_prompt_badge() -> void:
	prompt_badge = PanelContainer.new()
	prompt_badge.visible = false
	prompt_badge.z_index = 20
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.06, 0.92)
	style.border_color = Color(1.0, 1.0, 0.3, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	prompt_badge.add_theme_stylebox_override("panel", style)
	
	prompt_badge_label = Label.new()
	prompt_badge_label.text = "Нажми Z"
	prompt_badge_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.3, 1.0))
	if font_res:
		prompt_badge_label.add_theme_font_override("font", font_res)
		prompt_badge_label.add_theme_font_size_override("font_size", 11)
	
	prompt_badge.add_child(prompt_badge_label)
	add_child(prompt_badge)
	prompt_badge.position = Vector2(-23, -50)

func _process(_delta: float) -> void:
	if prompt_badge and prompt_badge.visible:
		var bob = sin(Time.get_ticks_msec() / 180.0) * 1.5
		prompt_badge.position.y = -50.0 + bob

func _show_prompt() -> void:
	if prompt_badge and not is_dialogue_open and not is_in_battle:
		prompt_badge.visible = true

func _hide_prompt() -> void:
	if prompt_badge:
		prompt_badge.visible = false

func _on_body_entered(body: Node) -> void:
	if "is_controlled" in body and not body.is_controlled:
		return
	if body.is_in_group("players") or body.is_in_group("human") or body.is_in_group("sans"):
		player_nearby = body
		_show_prompt()

func _on_body_exited(body: Node) -> void:
	if body == player_nearby:
		if is_dialogue_open:
			_close_dialogue()
		player_nearby = null
		_hide_prompt()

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
		dialog_label.add_theme_font_size_override("font_size", 24)
	vbox.add_child(dialog_label)
	
	choice_container = HBoxContainer.new()
	choice_container.add_theme_constant_override("separation", 14)
	choice_container.visible = false
	vbox.add_child(choice_container)
	
	choice_soul = SoulCursor.make_small("human", 16)
	
	yes_label = Label.new()
	yes_label.text = "Да"
	if font_res:
		yes_label.add_theme_font_override("font", font_res)
		yes_label.add_theme_font_size_override("font_size", 24)
		
	no_label = Label.new()
	no_label.text = "Нет"
	if font_res:
		no_label.add_theme_font_override("font", font_res)
		no_label.add_theme_font_size_override("font_size", 24)
		
	canvas_layer.add_child(dialog_box)
	
	center_msg_label = Label.new()
	center_msg_label.visible = false
	center_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg_label.position = Vector2(100, 260)
	center_msg_label.size = Vector2(952, 60)
	if font_res:
		center_msg_label.add_theme_font_override("font", font_res)
		center_msg_label.add_theme_font_size_override("font_size", 38)
	center_msg_label.add_theme_color_override("font_color", Color(1, 0.2, 0.2, 1))
	canvas_layer.add_child(center_msg_label)
	
	achievement_panel = PanelContainer.new()
	achievement_panel.visible = false
	var ach_style = StyleBoxFlat.new()
	ach_style.bg_color = Color(0.1, 0.1, 0.1, 0.95)
	ach_style.border_color = Color(1, 0.85, 0.2, 1)
	ach_style.set_border_width_all(2)
	ach_style.set_corner_radius_all(6)
	ach_style.content_margin_left = 16
	ach_style.content_margin_right = 16
	ach_style.content_margin_top = 10
	ach_style.content_margin_bottom = 10
	achievement_panel.add_theme_stylebox_override("panel", ach_style)
	achievement_panel.position = Vector2(326, 560)
	achievement_panel.size = Vector2(500, 50)
	
	achievement_label = Label.new()
	achievement_label.text = "* ДОСТИЖЕНИЕ: И нафига зашел сюда?"
	achievement_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3, 1))
	if font_res:
		achievement_label.add_theme_font_override("font", font_res)
		achievement_label.add_theme_font_size_override("font_size", 20)
	achievement_panel.add_child(achievement_label)
	canvas_layer.add_child(achievement_panel)

func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or is_in_battle: return
	
	var is_interact = event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z))
	
	if not is_dialogue_open:
		if is_interact:
			_start_dialogue()
			get_viewport().set_input_as_handled()
	else:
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
				_confirm_choice()
				get_viewport().set_input_as_handled()

func _start_dialogue() -> void:
	is_dialogue_open = true
	dialogue_step = 0
	selected_choice = 0
	_hide_prompt()
	if is_instance_valid(choice_container):
		choice_container.visible = false
	if player_nearby:
		player_nearby.set_physics_process(false)
		if "velocity" in player_nearby:
			player_nearby.velocity = Vector2.ZERO
	dialog_box.visible = true
	dialog_label.text = "* У меня день рождения! Или был или уже будет..."

func _show_step_1() -> void:
	dialog_label.text = "* Ну да ладно, хочешь прикол?"
	choice_container.visible = true
	
	# Determine if interactor is Sans or Human
	var p_key = "sans" if (player_nearby and (player_nearby.is_in_group("sans") or player_nearby.name.to_lower().contains("sans"))) else "human"
	var path = SoulCursor.SOUL_SANS_SMALL if p_key == "sans" else SoulCursor.SOUL_HUMAN_SMALL
	if ResourceLoader.exists(path):
		choice_soul.texture = load(path)
		
	for c in choice_container.get_children():
		choice_container.remove_child(c)
		
	if selected_choice == 0:
		choice_container.add_child(choice_soul)
		choice_container.add_child(yes_label)
		var sp = Control.new()
		sp.custom_minimum_size = Vector2(40, 0)
		choice_container.add_child(sp)
		choice_container.add_child(no_label)
		yes_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.1))
		no_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	else:
		choice_container.add_child(yes_label)
		var sp = Control.new()
		sp.custom_minimum_size = Vector2(40, 0)
		choice_container.add_child(sp)
		choice_container.add_child(choice_soul)
		choice_container.add_child(no_label)
		yes_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		no_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.1))

func _confirm_choice() -> void:
	_close_dialogue()
	if selected_choice == 0:
		_trigger_battle()
	else:
		_show_refusal_easter_egg()

func _close_dialogue() -> void:
	is_dialogue_open = false
	dialog_box.visible = false
	if not is_in_battle and player_nearby:
		player_nearby.set_physics_process(true)
		_show_prompt()

func _trigger_battle() -> void:
	if is_in_battle: return
	if ResourceLoader.exists(battle_scene_path):
		is_in_battle = true
		_hide_prompt()
		var battle_layer = CanvasLayer.new()
		battle_layer.layer = 100
		var battle_scene = load(battle_scene_path).instantiate()
		battle_layer.add_child(battle_scene)
		get_tree().root.add_child(battle_layer)
		
		battle_layer.tree_exited.connect(func():
			is_in_battle = false
			if player_nearby:
				player_nearby.set_physics_process(true)
				_show_prompt()
		)
		
		if battle_scene.has_method("setup"):
			var p_name = GameManager.world_state["human"].get("name", "Азамат")
			var p_stats = {"name": p_name, "hp": 50, "max_hp": 50, "lv": 5, "atk": 4}
			battle_scene.setup(p_stats, enemy_resource)

func _show_refusal_easter_egg() -> void:
	GameManager.unlock_achievement("why_enter")
	center_msg_label.text = "* Ну и пошел ты."
	center_msg_label.visible = true
	
	achievement_panel.visible = true
	achievement_panel.scale = Vector2(0.5, 0.5)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(achievement_panel, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK)
	
	await get_tree().create_timer(3.0).timeout
	center_msg_label.visible = false
	
	var fade_tween = create_tween()
	fade_tween.tween_property(achievement_panel, "modulate:a", 0.0, 0.5)
	await fade_tween.finished
	achievement_panel.visible = false
	achievement_panel.modulate.a = 1.0
