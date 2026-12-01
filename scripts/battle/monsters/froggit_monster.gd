# froggit_monster.gd — Self-contained monster cell for Froggit.
# Encapsulates Froggit's acts, dialogue, fly & hopping attacks, and combo synergies.
extends BaseMonster
class_name FroggitMonster

const FLY_ANIM_SPRITES = [
	preload("res://sprites/enemies/froggit/attacks/spr_flybullet_0.png"),
	preload("res://sprites/enemies/froggit/attacks/spr_flybullet_1.png")
]
const FROG_STOP_SPRITE = preload("res://sprites/enemies/froggit/attacks/spr_frogbullet_stop_0.png")
const FROG_GO_SPRITE   = preload("res://sprites/enemies/froggit/attacks/spr_frogbullet_go_0.png")

# ── ACT Responses ──

func get_act_options(is_human: bool) -> Array:
	return ["Check", "Compliment", "Threaten"]

func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	match act_name:
		"Check", "Оценка":
			var desc = "Жизнь трудна для этой жабы." if is_human else "просто обычный монстр... ква."
			return {
				"text": "* ФРОГГИТ - ATK 4 DEF 5\n* %s" % desc,
				"spareable": is_spareable
			}
		"Compliment", "Комплимент":
			is_spareable = true
			return {
				"text": "* Вы сделали Фроггиту комплимент.\n* Он не понял, что вы сказали, но всё равно смутился.\n* (Имя Фроггита стало жёлтым!)",
				"spareable": true
			}
		"Threaten", "Угроза":
			return {
				"text": "* Вы скорчили страшную гримасу.\n* Фроггит задрожал от страха!",
				"spareable": is_spareable
			}
		_:
			return super.handle_act(act_name, battle, is_human)

func get_speech_quote(battle: Node) -> String:
	if is_spareable:
		return "(Смущённо квакает)"
	var quotes = ["Ква.", "Ква-ква.", "Хоп-хоп.", "Ме-е-е?"]
	return quotes.pick_random()

# ── Attacks ──

func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if pattern_index == 0:
		pattern_flies(battle, dodge_pos, dodge_size)
	else:
		pattern_jumping_frog(battle, dodge_pos, dodge_size)

func pattern_flies(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var min_x = dodge_pos.x + 18
	var max_x = dodge_pos.x + dodge_size.x - 18
	var min_y = dodge_pos.y + 18
	var max_y = dodge_pos.y + dodge_size.y - 18
	
	var spawn_points = [
		Vector2(min_x + 20, min_y + 20),
		Vector2(max_x - 20, min_y + 20),
		Vector2(min_x + 20, max_y - 20),
		Vector2(max_x - 20, max_y - 20),
		Vector2((min_x + max_x) * 0.5, min_y + 15)
	]
	
	for sp in spawn_points:
		if not is_battle_active(battle): return
		_spawn_persistent_fly(battle, sp, min_x, max_x, min_y, max_y)

func _spawn_persistent_fly(battle: Node, sp_pos: Vector2, min_x: float, max_x: float, min_y: float, max_y: float) -> void:
	if not is_battle_active(battle):
		return
	var fly = Area2D.new()
	fly.position = sp_pos
	fly.z_index = 16
	
	var fly_spr = Sprite2D.new()
	fly_spr.texture = FLY_ANIM_SPRITES[0]
	fly_spr.scale = Vector2(2.4, 2.4)
	fly.add_child(fly_spr)
	
	var col = CollisionShape2D.new()
	var circ = CircleShape2D.new()
	circ.radius = 8.0
	col.shape = circ
	fly.add_child(col)
	
	add_bullet(battle, fly)
	
	fly.body_entered.connect(func(body):
		if body == get_soul(battle):
			trigger_hit(battle)
	)
	
	var angle = randf_range(0.0, TAU)
	var speed = randf_range(110.0, 140.0)
	var velocity = Vector2(cos(angle), sin(angle)) * speed
	var anim_timer = randf() * 10.0
	
	while is_instance_valid(fly) and is_battle_active(battle):
		var dt = battle.get_process_delta_time()
		anim_timer += dt
		
		# Wing flapping animation between 2 frames
		fly_spr.texture = FLY_ANIM_SPRITES[0 if fmod(anim_timer * 10.0, 2.0) < 1.0 else 1]
		
		# Gentle steering towards soul + buzzing
		var current_soul = get_soul(battle)
		if is_instance_valid(current_soul):
			var to_soul = (current_soul.position - fly.position).normalized()
			velocity = (velocity + to_soul * 35.0 * dt).normalized() * speed
			
		var perp = Vector2(-velocity.y, velocity.x).normalized()
		var buzz = perp * sin(anim_timer * 14.0) * 22.0
		
		fly.position += (velocity + buzz) * dt
		
		# Bounce off arena walls
		if fly.position.x <= min_x:
			fly.position.x = min_x
			velocity.x = abs(velocity.x)
		elif fly.position.x >= max_x:
			fly.position.x = max_x
			velocity.x = -abs(velocity.x)
			
		if fly.position.y <= min_y:
			fly.position.y = min_y
			velocity.y = abs(velocity.y)
		elif fly.position.y >= max_y:
			fly.position.y = max_y
			velocity.y = -abs(velocity.y)
			
		await battle.get_tree().process_frame

	if is_instance_valid(fly):
		fly.queue_free()

func pattern_jumping_frog(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if not is_battle_active(battle):
		return
	var frog = Area2D.new()
	var min_x = dodge_pos.x + 22
	var floor_y = dodge_pos.y + dodge_size.y - 20
	frog.position = Vector2(min_x + 10, floor_y)
	frog.z_index = 16
	
	var frog_spr = Sprite2D.new()
	frog_spr.texture = FROG_STOP_SPRITE
	frog.add_child(frog_spr)
	var col = CollisionShape2D.new()
	var circ = CircleShape2D.new()
	circ.radius = 9.0
	col.shape = circ
	frog.add_child(col)
	
	add_bullet(battle, frog)
	
	frog.body_entered.connect(func(body):
		if body == get_soul(battle):
			trigger_hit(battle)
	)
	
	_run_frog_wall_hops(battle, frog, dodge_pos, dodge_size, floor_y)

func _run_frog_wall_hops(battle: Node, frog: Area2D, dodge_pos: Vector2, dodge_size: Vector2, floor_y: float) -> void:
	var spr = frog.get_child(0) as Sprite2D
	var min_x = dodge_pos.x + 20
	var max_x = dodge_pos.x + dodge_size.x - 20
	var center = dodge_pos + dodge_size * 0.5
	var surface = "floor"
	
	while is_instance_valid(frog) and is_battle_active(battle):
		spr.texture = FROG_STOP_SPRITE
		await battle.get_tree().create_timer(0.35).timeout
		if not is_instance_valid(frog) or not is_battle_active(battle):
			if is_instance_valid(frog):
				frog.queue_free()
			return
		
		var next_surface = ""
		var target_pos = Vector2.ZERO
		var target_rot = 0.0
		
		match surface:
			"floor":
				var pick = randf()
				if pick < 0.5:
					next_surface = "right_wall"
					target_pos = Vector2(max_x, randf_range(dodge_pos.y + 35, floor_y - 30))
					target_rot = -PI / 2.0
				else:
					next_surface = "left_wall"
					target_pos = Vector2(min_x, randf_range(dodge_pos.y + 35, floor_y - 30))
					target_rot = PI / 2.0
			"right_wall":
				var pick = randf()
				if pick < 0.6:
					next_surface = "left_wall"
					target_pos = Vector2(min_x, randf_range(dodge_pos.y + 35, floor_y - 30))
					target_rot = PI / 2.0
				else:
					next_surface = "floor"
					target_pos = Vector2(randf_range(min_x + 20, max_x - 45), floor_y)
					target_rot = 0.0
			"left_wall":
				var pick = randf()
				if pick < 0.6:
					next_surface = "right_wall"
					target_pos = Vector2(max_x, randf_range(dodge_pos.y + 35, floor_y - 30))
					target_rot = -PI / 2.0
				else:
					next_surface = "floor"
					target_pos = Vector2(randf_range(min_x + 45, max_x - 20), floor_y)
					target_rot = 0.0
					
		spr.texture = FROG_GO_SPRITE
		var start_pos = frog.position
		var start_rot = frog.rotation
		
		var mid = (start_pos + target_pos) * 0.5
		var to_center = (center - mid)
		var arc_p: Vector2
		if to_center.length() > 10.0:
			arc_p = mid + to_center.normalized() * clampf(to_center.length() * 0.8 + 35.0, 45.0, 75.0)
		else:
			arc_p = mid + Vector2(0, -60.0)
			
		var jump_dur = 0.52
		var elapsed = 0.0
		
		while elapsed < jump_dur and is_instance_valid(frog) and is_battle_active(battle):
			var dt = battle.get_process_delta_time()
			elapsed += dt
			var t = clampf(elapsed / jump_dur, 0.0, 1.0)
			frog.position = (1.0 - t) * (1.0 - t) * start_pos + 2.0 * (1.0 - t) * t * arc_p + t * t * target_pos
			frog.rotation = lerp_angle(start_rot, target_rot, t)
			await battle.get_tree().process_frame
			
		if not is_instance_valid(frog) or not is_battle_active(battle):
			if is_instance_valid(frog):
				frog.queue_free()
			return
		
		frog.position = target_pos
		frog.rotation = target_rot
		surface = next_surface

	if is_instance_valid(frog):
		frog.queue_free()

# ── Synergies with other monsters ──

func can_combo_with(other_monster: BaseMonster) -> bool:
	return other_monster is FroggitMonster or other_monster.get_script().get_global_name() == "JamalMonster"

func trigger_combo_attack(other_monster: BaseMonster, battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	# Special synergy: Flies + jumping frog or partner's attack simultaneously
	pattern_flies(battle, dodge_pos, dodge_size)
	other_monster.trigger_attack(battle, 1, dodge_pos, dodge_size)
