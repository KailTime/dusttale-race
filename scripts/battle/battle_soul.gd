extends CharacterBody2D
class_name BattleSoul

const SPEED = 250.0

@onready var sprite = $Sprite2D

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	
	if direction:
		velocity = direction * SPEED
	else:
		velocity = Vector2.ZERO

	move_and_slide()

func set_skin(is_human: bool, soul_frame: int = 0) -> void:
	if is_human:
		sprite.texture = load("res://sprites/player/Frisk/simple/soul_human.png")
		sprite.hframes = 8
		sprite.vframes = 1
		sprite.frame = soul_frame
	else:
		sprite.texture = load("res://sprites/player/Sans/simple/soul_sans.png")
		sprite.hframes = 1
		sprite.vframes = 1
		sprite.frame = 0
