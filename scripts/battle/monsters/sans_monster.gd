# sans_monster.gd — Self-contained monster cell for Sans.
# Encapsulates Sans's acts, dialogue, bones, blasters, and combo synergies.
extends BaseMonster
class_name SansMonster

const BONE_VERT_TEX = preload("res://sprites/player/Sans/battle/bone_vert.png")
const BLASTER_TEXTURES = [
	preload("res://sprites/player/Sans/battle/sans_blaster_0.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_1.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_2.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_3.png")
]

# ── ACT Responses ──

func get_act_options(is_human: bool) -> Array:
	return ["Check", "Joke", "Talk"]

func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	match act_name:
		"Check", "Оценка":
			return {
				"text": "* САНС - ATK 1 DEF 1\n* Самый лёгкий противник. Может наносить только 1 урон.\n* Не может уклоняться вечно.",
				"spareable": is_spareable
			}
		"Joke", "Шутка":
			return {
				"text": "* Вы рассказываете шутку про скелетов.\n* Санс ухмыляется: хе-хе, классика костей.",
				"spareable": is_spareable
			}
		"Talk", "Разговор":
			return {
				"text": "* Вы пытаетесь заговорить с Сансом.\n* Он пожимает плечами: прекрасный денёк снаружи, не находишь?",
				"spareable": is_spareable
			}
		_:
			return super.handle_act(act_name, battle, is_human)

func get_speech_quote(battle: Node) -> String:
	var quotes = [
		"готовься к плохим временам.",
		"быстрее шевели костями.",
		"ты правда думал, что сможешь?",
		"прекрасный денёк снаружи."
	]
	return quotes.pick_random()

# ── Attacks ──

func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if pattern_index == 0:
		pattern_bones(battle, dodge_pos, dodge_size)
	else:
		pattern_blaster_dodge(battle, dodge_pos, dodge_size)

func pattern_bones(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var min_x = dodge_pos.x
	var max_x = dodge_pos.x + dodge_size.x
	var floor_y = dodge_pos.y + dodge_size.y - 12
	var ceil_y = dodge_pos.y + 12
	
	for i in range(4):
		if not is_battle_active(battle): return
		var from_right = (i % 2 == 0)
		var start_x = (max_x + 30) if from_right else (min_x - 30)
		var target_x = (min_x - 30) if from_right else (max_x + 30)
		var is_floor = (i < 3)
		var bone_y = floor_y - 18 if is_floor else ceil_y + 18
		
		var bone = Area2D.new()
		bone.position = Vector2(start_x, bone_y)
		bone.z_index = 16
		
		var spr = Sprite2D.new()
		spr.texture = BONE_VERT_TEX
		spr.scale = Vector2(1.5, 1.5)
		bone.add_child(spr)
		
		var col = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = Vector2(10, 36)
		col.shape = rect
		bone.add_child(col)
		
		add_bullet(battle, bone)
		
		bone.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var tw = battle.create_tween()
		tw.tween_property(bone, "position:x", target_x, 1.6)
		tw.chain().tween_callback(func():
			if is_instance_valid(bone): bone.queue_free()
		)
		
		await battle.get_tree().create_timer(1.1).timeout

func pattern_blaster_dodge(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	for wave in range(2):
		if not is_instance_valid(battle) or not is_battle_active(battle): return
		var aim_top = (wave == 0)
		var target_y = dodge_pos.y + (dodge_size.y * 0.3 if aim_top else dodge_size.y * 0.7)
		var blaster_spawn = Vector2(dodge_pos.x - 70, target_y)
		var blaster_target_pos = Vector2(dodge_pos.x - 20, target_y)
		
		var blaster = Sprite2D.new()
		blaster.texture = BLASTER_TEXTURES[0]
		blaster.position = blaster_spawn
		blaster.rotation = -PI / 2.0
		blaster.scale = Vector2(0.6, 0.6)
		blaster.z_index = 28
		add_bullet(battle, blaster)
		
		var tw = battle.create_tween().set_parallel(true)
		tw.tween_property(blaster, "position", blaster_target_pos, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(blaster, "scale", Vector2(1.5, 1.5), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished
		
		if not is_instance_valid(blaster) or not is_instance_valid(battle):
			return
			
		for f in range(1, 4):
			if not is_instance_valid(blaster): return
			blaster.texture = BLASTER_TEXTURES[f]
			await battle.get_tree().create_timer(0.05).timeout
			
		if not is_instance_valid(blaster) or not is_instance_valid(battle):
			return
			
		var mouth_pos = blaster.position + Vector2(30.0, 0.0)
		var beam_len = 1200.0
		
		var laser = Line2D.new()
		laser.z_index = 27
		laser.default_color = Color(1.0, 1.0, 1.0, 0.95)
		laser.width = 40.0
		laser.begin_cap_mode = Line2D.LINE_CAP_ROUND
		laser.end_cap_mode = Line2D.LINE_CAP_ROUND
		laser.add_point(mouth_pos)
		laser.add_point(mouth_pos + Vector2(beam_len, 0.0))
		add_bullet(battle, laser)
		
		var hitbox = Area2D.new()
		var col = CollisionShape2D.new()
		var box = RectangleShape2D.new()
		box.size = Vector2(beam_len, 34.0)
		col.shape = box
		hitbox.position = mouth_pos + Vector2(beam_len / 2.0, 0.0)
		hitbox.add_child(col)
		add_bullet(battle, hitbox)
		
		hitbox.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var soul = get_soul(battle)
		if is_instance_valid(soul):
			if absf(soul.position.y - target_y) <= 20.0 and soul.position.x >= mouth_pos.x:
				trigger_hit(battle)
				
		shake_screen(battle, 0.3, 7.0)
		await battle.get_tree().create_timer(0.35).timeout
		
		var tw_fade = battle.create_tween().set_parallel(true)
		if is_instance_valid(laser):
			tw_fade.tween_property(laser, "width", 0.0, 0.12)
		if is_instance_valid(blaster):
			tw_fade.tween_property(blaster, "modulate:a", 0.0, 0.12)
		await tw_fade.finished
		
		if is_instance_valid(laser): laser.queue_free()
		if is_instance_valid(hitbox): hitbox.queue_free()
		if is_instance_valid(blaster): blaster.queue_free()
		
		await battle.get_tree().create_timer(0.45).timeout

# ── Manual Attack Blaster ──

static func spawn_manual_blaster(battle: Node, spawn_pos: Vector2, target_pos: Vector2) -> void:
	if not is_instance_valid(battle):
		return
		
	var aim_dir = (target_pos - spawn_pos).normalized()
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT
		
	var blaster = Sprite2D.new()
	blaster.texture = BLASTER_TEXTURES[0]
	blaster.position = spawn_pos
	blaster.rotation = aim_dir.angle() - PI / 2.0
	blaster.scale = Vector2(0.6, 0.6)
	blaster.z_index = 28
	add_bullet(battle, blaster)
	
	var tw = battle.create_tween()
	tw.tween_property(blaster, "scale", Vector2(1.6, 1.6), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	
	if not is_instance_valid(blaster):
		return
		
	for f in range(1, 4):
		if not is_instance_valid(blaster): return
		blaster.texture = BLASTER_TEXTURES[f]
		await battle.get_tree().create_timer(0.05).timeout
		
	if not is_instance_valid(blaster):
		return
		
	var mouth_pos = blaster.position + aim_dir * 30.0
	var beam_len = 1300.0
	var laser = Line2D.new()
	laser.z_index = 27
	laser.default_color = Color(1.0, 1.0, 1.0, 0.95)
	laser.width = 40.0
	laser.begin_cap_mode = Line2D.LINE_CAP_ROUND
	laser.end_cap_mode = Line2D.LINE_CAP_ROUND
	laser.add_point(mouth_pos)
	laser.add_point(mouth_pos + aim_dir * beam_len)
	add_bullet(battle, laser)
	
	var hitbox = Area2D.new()
	var col = CollisionShape2D.new()
	var box_shape = RectangleShape2D.new()
	box_shape.size = Vector2(beam_len, 34.0)
	col.shape = box_shape
	hitbox.position = mouth_pos + aim_dir * (beam_len / 2.0)
	hitbox.rotation = aim_dir.angle()
	hitbox.add_child(col)
	add_bullet(battle, hitbox)
	
	hitbox.body_entered.connect(func(body):
		if body == get_soul(battle):
			trigger_hit(battle)
	)
	
	var soul = get_soul(battle)
	if is_instance_valid(soul):
		var dist_to_line = point_distance_to_segment(soul.position, mouth_pos, mouth_pos + aim_dir * beam_len)
		if dist_to_line <= 22.0:
			trigger_hit(battle)
			
	shake_screen(battle, 0.25, 7.0)
	await battle.get_tree().create_timer(0.35).timeout
	
	var tw_fade = battle.create_tween().set_parallel(true)
	if is_instance_valid(laser):
		tw_fade.tween_property(laser, "width", 0.0, 0.12)
	if is_instance_valid(blaster):
		tw_fade.tween_property(blaster, "modulate:a", 0.0, 0.12)
	await tw_fade.finished
	
	if is_instance_valid(laser): laser.queue_free()
	if is_instance_valid(hitbox): hitbox.queue_free()
	if is_instance_valid(blaster): blaster.queue_free()

# ── Multi-Monster Synergies ──

func can_combo_with(other_monster: BaseMonster) -> bool:
	return true # Sans can combo with anyone by tossing bones into their attack

func trigger_combo_attack(other_monster: BaseMonster, battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	pattern_bones(battle, dodge_pos, dodge_size)
	other_monster.trigger_attack(battle, 0, dodge_pos, dodge_size)
