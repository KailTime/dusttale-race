# savepoint.gd — Undertale-style save point
# Only Human can save. Glows when Human is nearby.
extends Area2D

var player_nearby: Node = null
var is_glowing:    bool = false

# Visual pulse
var pulse_time: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D  # optional


func _ready() -> void:
	add_to_group("savepoint")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("human"):
		player_nearby = body
		is_glowing    = true
		get_tree().call_group("hud", "show_interact_prompt", "* Something feels warm.  [Z] Save")
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("glow"):
			sprite.play("glow")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("human"):
		player_nearby = null
		is_glowing    = false
		get_tree().call_group("hud", "hide_interact_prompt")
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")


func _process(delta: float) -> void:
	# Pulse glow effect even without animated sprite
	pulse_time += delta
	if is_glowing:
		var pulse = (sin(pulse_time * 3.0) + 1.0) / 2.0   # 0.0 → 1.0
		modulate = Color(1.0, 1.0, 0.6 + pulse * 0.4)      # warm yellow pulse
	else:
		modulate = Color(1.0, 1.0, 1.0)

	if player_nearby and Input.is_action_just_pressed("interact"):
		_do_save()


func _do_save() -> void:
	GameManager.save_game()
	# Flash the save point
	modulate = Color(2.0, 2.0, 1.0)
	await get_tree().create_timer(0.15).timeout
	modulate = Color(1.0, 1.0, 1.0)
	# Show confirmation
	get_tree().call_group("hud", "show_interact_prompt", "* Progress saved.")
	await get_tree().create_timer(2.0).timeout
	if player_nearby:  # still nearby
		get_tree().call_group("hud", "show_interact_prompt", "* Something feels warm.  [Z] Save")
