# human.gd — Привязывается к ноде Human (CharacterBody2D) в World.tscn
extends CharacterBody2D

const PLAYER_KEY = "human"

@export var walk_speed: float = 120.0
@export var run_speed:  float = 220.0

var run_mode: bool = false
var is_controlled: bool = false
var menu_open: bool = false
var last_direction: Vector2 = Vector2.DOWN

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("players")
	add_to_group("human")
	position = GameManager.get_human()["pos"]
	GameManager.player_switched.connect(_on_player_switched)
	_update_control()


func _on_player_switched() -> void:
	_update_control()


func _update_control() -> void:
	is_controlled = (GameManager.controlled_player == GameManager.PlayerType.HUMAN)


func _physics_process(_delta: float) -> void:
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

	if Input.is_action_just_pressed("run"):
		run_mode = !run_mode

	var direction = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down")  - Input.get_action_strength("ui_up")
	).normalized()

	velocity = direction * (run_speed if run_mode else walk_speed)
	move_and_slide()
	_update_animation(direction)

	if Input.is_action_just_pressed("interact"):
		_try_interact()


func _try_interact() -> void:
	pass


func _toggle_menu() -> void:
	menu_open = !menu_open
	get_tree().call_group("hud", "toggle_human_menu", menu_open)


func _update_animation(direction: Vector2) -> void:
	# Запоминаем последнее направление для idle
	if direction != Vector2.ZERO:
		last_direction = direction

	if direction == Vector2.ZERO:
		anim.stop()
		return

	# Названия анимаций из World.tscn: FriskWalkDown/Up/Left/Right, FriskRunDown/Up/Left/Right
	var prefix = "FriskRun" if run_mode else "FriskWalk"

	if abs(direction.x) > abs(direction.y):
		anim.play(prefix + ("Right" if direction.x > 0 else "Left"))
	else:
		anim.play(prefix + ("Down" if direction.y > 0 else "Up"))
