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
	
	set_collision_layer_value(2, true) # human
	set_collision_mask_value(1, true)  # world
	set_collision_mask_value(2, true)  # other humans
	set_collision_mask_value(3, true)  # sans
	
	if GameManager.is_multiplayer:
		var auth_id = GameManager.human_peer_id
		set_multiplayer_authority(auth_id)
		var sync = MultiplayerSynchronizer.new()
		sync.name = "MultiplayerSynchronizer"
		sync.replication_config = SceneReplicationConfig.new()
		sync.replication_config.add_property(".:position")
		sync.replication_config.add_property("AnimatedSprite2D:animation")
		sync.replication_config.add_property("AnimatedSprite2D:frame")
		add_child(sync)
		sync.set_multiplayer_authority(auth_id)
		
	_update_control()


func _on_player_switched() -> void:
	_update_control()


func _update_control() -> void:
	if GameManager.is_multiplayer:
		is_controlled = (multiplayer.get_unique_id() == get_multiplayer_authority())
	else:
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
		
	# DEBUG: kill key (simulates death / soul break). Debug builds only;
	# F9 because K is one of Sans's combo keys.
	if OS.is_debug_build() and Input.is_physical_key_pressed(KEY_F9):
		die()


func die() -> void:
	print("[Human] Soul broken! Rolling back...")
	GameManager.rollback()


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
		# Standing and facing the camera: the dedicated front-facing frame.
		var facing_down = last_direction.y > 0 and abs(last_direction.y) >= abs(last_direction.x)
		if facing_down and anim.sprite_frames.has_animation("FriskIdleDown"):
			anim.play("FriskIdleDown")
		else:
			anim.stop()
		return

	# Названия анимаций из World.tscn: FriskWalkDown/Up/Left/Right, FriskRunDown/Up/Left/Right
	var prefix = "FriskRun" if run_mode else "FriskWalk"

	if abs(direction.x) > abs(direction.y):
		anim.play(prefix + ("Right" if direction.x > 0 else "Left"))
	else:
		anim.play(prefix + ("Down" if direction.y > 0 else "Up"))
