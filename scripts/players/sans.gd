# sans.gd — Привязывается к ноде Sans (CharacterBody2D) в World.tscn
extends CharacterBody2D

const PLAYER_KEY = "sans"

@export var walk_speed: float = 100.0
@export var run_speed:  float = 190.0
@export var stamina_run_drain: float = 15.0
@export var rest_restore_rate: float = 25.0

var run_mode:    bool = false
var is_resting:  bool = false
var is_controlled: bool = false
var menu_open:   bool = false
var last_direction: Vector2 = Vector2.DOWN

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("players")
	add_to_group("sans")
	position = GameManager.get_sans()["pos"]
	GameManager.player_switched.connect(_on_player_switched)
	_update_control()


func _on_player_switched() -> void:
	_update_control()


func _update_control() -> void:
	is_controlled = (GameManager.controlled_player == GameManager.PlayerType.SANS)


func _physics_process(delta: float) -> void:
	GameManager.update_player_pos(PLAYER_KEY, position)

	if not is_controlled:
		velocity = Vector2.ZERO
		return

	if Input.is_action_just_pressed("open_menu"):
		_toggle_menu()
		return

	if menu_open:
		velocity = Vector2.ZERO
		return

	# Отдых — R
	if Input.is_action_just_pressed("sans_rest"):
		_toggle_rest()

	if is_resting:
		GameManager.rest_sans(rest_restore_rate * delta)
		velocity = Vector2.ZERO
		anim.stop()
		return

	var sans_data = GameManager.get_sans()
	if Input.is_action_just_pressed("run"):
		if sans_data["stamina"] > 0:
			run_mode = !run_mode

	if sans_data["stamina"] <= 0:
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

	if Input.is_action_just_pressed("interact"):
		_try_interact()


func _try_interact() -> void:
	pass


func _toggle_rest() -> void:
	is_resting = !is_resting
	print("[Sans] Resting: ", is_resting)


func _toggle_menu() -> void:
	menu_open = !menu_open
	get_tree().call_group("hud", "toggle_sans_menu", menu_open)


func _update_animation(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		last_direction = direction

	if direction == Vector2.ZERO:
		anim.stop()
		return

	# Названия анимаций из World.tscn: SansWalkDown/Up/Left/Right
	# (у Sans пока нет Run анимаций, используем Walk для обоих)
	if abs(direction.x) > abs(direction.y):
		anim.play("SansWalk" + ("Right" if direction.x > 0 else "Left"))
	else:
		anim.play("SansWalk" + ("Down" if direction.y > 0 else "Up"))
