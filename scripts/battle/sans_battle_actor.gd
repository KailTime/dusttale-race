# sans_battle_actor.gd — Sans battle sprite (Head, Torso, Legs) with sine wave bobbing
extends Node2D
class_name SansBattleActor

var legs_spr: Sprite2D
var torso_spr: Sprite2D
var head_spr: Sprite2D

var anim_timer: float = 0.0
var base_torso_pos: Vector2 = Vector2(0, -20)
var base_head_pos: Vector2 = Vector2(0, -44)
var is_active: bool = true
var is_tired: bool = false

func set_tired(tired: bool) -> void:
	is_tired = tired
	if is_instance_valid(head_spr):
		if is_tired:
			head_spr.texture = load("res://sprites/player/Sans/battle/sans_head_tired.png")
		else:
			head_spr.texture = load("res://sprites/player/Sans/battle/sans_head.png")

func _ready() -> void:
	_setup_sprites()

func _setup_sprites() -> void:
	if legs_spr == null:
		legs_spr = Sprite2D.new()
		legs_spr.texture = load("res://sprites/player/Sans/battle/sans_legs.png")
		legs_spr.position = Vector2(0, 0)
		add_child(legs_spr)
		
	if torso_spr == null:
		torso_spr = Sprite2D.new()
		torso_spr.texture = load("res://sprites/player/Sans/battle/sans_torso.png")
		torso_spr.position = base_torso_pos
		add_child(torso_spr)
		
	if head_spr == null:
		head_spr = Sprite2D.new()
		head_spr.texture = load("res://sprites/player/Sans/battle/sans_head.png")
		head_spr.position = base_head_pos
		add_child(head_spr)

func _process(delta: float) -> void:
	if not is_active:
		return
	anim_timer += delta * 2.8
	
	# Undertale sinusoidal breathing/bobbing
	if is_instance_valid(torso_spr):
		torso_spr.position.y = base_torso_pos.y + sin(anim_timer) * 2.0
		torso_spr.position.x = base_torso_pos.x + cos(anim_timer * 0.5) * 0.5
	if is_instance_valid(head_spr):
		head_spr.position.y = base_head_pos.y + sin(anim_timer + 0.3) * 3.0
		head_spr.position.x = base_head_pos.x + cos(anim_timer * 0.5) * 1.0
