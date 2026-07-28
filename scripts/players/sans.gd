# sans.gd — Attach to Sans (CharacterBody2D) in World.tscn
extends CharacterBody2D

const PLAYER_KEY = "sans"

@export var walk_speed: float = 100.0
@export var run_speed:  float = 190.0
@export var stamina_run_drain: float = 15.0
@export var rest_restore_rate: float = 25.0

var run_mode:     bool  = false
var is_resting:   bool  = false
var is_controlled:bool  = false
var menu_open:    bool  = false
var last_direction: Vector2 = Vector2.DOWN

# Interaction context menu
var context_open:  bool  = false
var context_cursor:int   = 0
var context_target: Node = null   # the object Sans is near
var context_options: Array = []

# UI for context menu
var context_layer: CanvasLayer = null
var font: FontFile = null
const FONT_PATH = "res://fonts/DeterminationMono.ttf"
const C_BG     = Color(0.04, 0.04, 0.04)
const C_BORDER = Color(1.0,  1.0,  1.0)
const C_WHITE  = Color(1.0,  1.0,  1.0)
const C_YELLOW = Color(1.0,  0.92, 0.016)
const C_DIM    = Color(0.55, 0.55, 0.55)
const C_HEART  = Color(1.0,  0.18, 0.18)

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

# Track nearby interactables
var nearby_objects: Array = []


func _ready() -> void:
	add_to_group("players")
	add_to_group("sans")
	position = GameManager.get_sans()["pos"]
	GameManager.player_switched.connect(_on_player_switched)
	_update_control()

	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)


func _on_player_switched() -> void:
	_update_control()

func _update_control() -> void:
	is_controlled = (GameManager.controlled_player == GameManager.PlayerType.SANS)


# ════════════════════════════════════════
#  PHYSICS
# ════════════════════════════════════════
func _physics_process(delta: float) -> void:
	GameManager.update_player_pos(PLAYER_KEY, position)

	if not is_controlled:
		velocity = Vector2.ZERO
		return

	# Context menu input
	if context_open:
		velocity = Vector2.ZERO
		return

	if Input.is_action_just_pressed("open_menu"):
		_toggle_menu()
		return

	if menu_open:
		velocity = Vector2.ZERO
		return

	# Rest toggle
	if Input.is_action_just_pressed("sans_rest"):
		_toggle_rest()

	if is_resting:
		GameManager.rest_sans(rest_restore_rate * delta)
		velocity = Vector2.ZERO
		anim.stop()
		return

	# Run
	var s = GameManager.get_sans()
	if Input.is_action_just_pressed("run"):
		if s["stamina"] > 0:
			run_mode = !run_mode
	if s["stamina"] <= 0:
		run_mode = false

	var direction = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down")  - Input.get_action_strength("ui_up")
	).normalized()

	var speed = walk_speed
	if run_mode and direction != Vector2.ZERO:
		speed = run_speed
		GameManager.use_stamina(stamina_run_drain * delta)

	velocity = direction * speed
	move_and_slide()
	_update_animation(direction)

	# Interact — opens context menu for nearest object
	if Input.is_action_just_pressed("interact"):
		_try_interact()


# ════════════════════════════════════════
#  REST
# ════════════════════════════════════════
func _toggle_rest() -> void:
	is_resting = !is_resting
	print("[Sans] Resting: ", is_resting)


# ════════════════════════════════════════
#  NEARBY OBJECT TRACKING
#  Objects call register/unregister when Sans enters/exits their Area2D
# ════════════════════════════════════════
func register_nearby(obj: Node) -> void:
	if not nearby_objects.has(obj):
		nearby_objects.append(obj)

func unregister_nearby(obj: Node) -> void:
	nearby_objects.erase(obj)


# ════════════════════════════════════════
#  INTERACT — show context menu
# ════════════════════════════════════════
func _try_interact() -> void:
	if nearby_objects.is_empty():
		return

	# Pick the closest object
	var closest: Node = null
	var closest_dist = INF
	for obj in nearby_objects:
		if not is_instance_valid(obj):
			continue
		var d = global_position.distance_to(obj.global_position)
		if d < closest_dist:
			closest_dist = d
			closest      = obj

	if closest == null:
		return

	context_target = closest
	context_options = _get_options_for(closest)

	if context_options.is_empty():
		return

	context_cursor = 0
	context_open   = true
	_open_context_ui()


func _get_options_for(obj: Node) -> Array:
	var options = []

	if obj.is_in_group("chest"):
		options = ["Open", "Set Trap", "Break", "Cancel"]
	elif obj.is_in_group("savepoint"):
		options = ["Cancel"]  # Sans can't save
	elif obj.is_in_group("monster"):
		options = ["Attack", "Cancel"]

	return options


# ════════════════════════════════════════
#  CONTEXT MENU INPUT
# ════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not context_open:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if event.is_action("ui_down"):
		context_cursor = (context_cursor + 1) % context_options.size()
		_refresh_context_ui()
	elif event.is_action("ui_up"):
		context_cursor = (context_cursor - 1 + context_options.size()) % context_options.size()
		_refresh_context_ui()
	elif event.is_action("interact"):
		_confirm_context()
	elif event.is_action("run"):
		_close_context_ui()

	get_viewport().set_input_as_handled()


func _confirm_context() -> void:
	var action = context_options[context_cursor]
	_close_context_ui()

	if not is_instance_valid(context_target):
		return

	match action:
		"Open":
			# Open chest normally — same as human
			if context_target.has_method("open_as_sans"):
				context_target.open_as_sans()
			elif context_target.has_method("_open_ui"):
				context_target._open_ui()
		"Set Trap":
			if context_target.has_method("sans_set_trap"):
				context_target.sans_set_trap(30.0)
				GameManager.use_stamina(20.0)
		"Break":
			if context_target.has_method("sans_break"):
				context_target.sans_break()
				GameManager.use_stamina(10.0)
		"Attack":
			print("[Sans] Attack monster — TODO")
		"Cancel":
			pass


# ════════════════════════════════════════
#  CONTEXT MENU UI
# ════════════════════════════════════════
func _open_context_ui() -> void:
	context_layer = CanvasLayer.new()
	context_layer.layer = 7
	get_tree().root.add_child(context_layer)
	_rebuild_context_ui()


func _close_context_ui() -> void:
	context_open = false
	if is_instance_valid(context_layer):
		context_layer.queue_free()
		context_layer = null


func _rebuild_context_ui() -> void:
	if not is_instance_valid(context_layer):
		return
	for c in context_layer.get_children():
		c.queue_free()

	var panel = Panel.new()
	panel.custom_minimum_size = Vector2(160, 0)
	# Position near Sans on screen — convert world pos to screen pos
	var screen_pos = get_viewport().get_camera_2d().global_position
	panel.position = Vector2(300, 200)   # center-ish, TODO: follow Sans
	var style = StyleBoxFlat.new()
	style.bg_color    = C_BG
	style.border_color = C_BORDER
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	context_layer.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.position = Vector2(12, 12)
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	for i in context_options.size():
		var opt    = context_options[i]
		var active = (i == context_cursor)
		var lbl    = _make_label(("❤ " if active else "  ") + opt, 16,
								  C_YELLOW if active else C_WHITE)
		vbox.add_child(lbl)


func _refresh_context_ui() -> void:
	_rebuild_context_ui()


# ════════════════════════════════════════
#  MENU TOGGLE
# ════════════════════════════════════════
func _toggle_menu() -> void:
	menu_open = !menu_open
	get_tree().call_group("hud", "toggle_sans_menu", menu_open)


# ════════════════════════════════════════
#  ANIMATION
# ════════════════════════════════════════
func _update_animation(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		last_direction = direction
	if direction == Vector2.ZERO:
		anim.stop()
		return
	if abs(direction.x) > abs(direction.y):
		anim.play("SansWalk" + ("Right" if direction.x > 0 else "Left"))
	else:
		anim.play("SansWalk" + ("Down" if direction.y > 0 else "Up"))


func _make_label(text: String, size: int = 15, color: Color = C_WHITE) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	return lbl
