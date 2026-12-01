# human_monster.gd — Self-contained monster cell for Human (PvP opponent).
# Encapsulates Human's acts, dialogue, knife blade barrages & cross slashes.
extends BaseMonster
class_name HumanMonster

# ── ACT Responses ──

func get_act_options(is_human: bool) -> Array:
	return ["Check", "Talk"]

func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	match act_name:
		"Check", "Оценка":
			return {
				"text": "* ЧЕЛОВЕК - полон решимости.\n* Ни за что не отступит просто так.",
				"spareable": is_spareable
			}
		"Talk", "Разговор":
			return {
				"text": "* Вы пытаетесь поговорить.\n* Человек лишь крепче сжимает нож.",
				"spareable": is_spareable
			}
		_:
			return super.handle_act(act_name, battle, is_human)

func get_speech_quote(battle: Node) -> String:
	var quotes = ["...", "Не надейся.", "Мой ход!"]
	return quotes.pick_random()

# ── Attacks ──

func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if pattern_index % 2 == 0:
		pattern_falling_knives(battle, dodge_pos, dodge_size)
	else:
		pattern_cross_slashes(battle, dodge_pos, dodge_size)

## Pattern 1: Falling Knife Blades Barrage
func pattern_falling_knives(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var min_x = dodge_pos.x + 18
	var max_x = dodge_pos.x + dodge_size.x - 18
	var floor_y = dodge_pos.y + dodge_size.y + 20
	var spawn_y = dodge_pos.y - 25
	
	# Spawn 7 falling knife blades in rhythm
	for i in range(7):
		if not is_instance_valid(battle) or not is_battle_active(battle):
			return
			
		var knife = Area2D.new()
		var start_x = randf_range(min_x, max_x)
		knife.position = Vector2(start_x, spawn_y)
		knife.z_index = 20
		
		# Visual: Sharp elongated knife blade
		var blade = Line2D.new()
		blade.default_color = Color(1.0, 0.25, 0.25, 0.95)
		blade.width = 8.0
		blade.begin_cap_mode = Line2D.LINE_CAP_ROUND
		blade.end_cap_mode = Line2D.LINE_CAP_ROUND
		blade.add_point(Vector2(0, -16))
		blade.add_point(Vector2(0, 16))
		knife.add_child(blade)
		
		# White sharp edge core
		var core = Line2D.new()
		core.default_color = Color(1.0, 1.0, 1.0, 0.9)
		core.width = 3.0
		core.add_point(Vector2(0, -12))
		core.add_point(Vector2(0, 14))
		knife.add_child(core)
		
		var col = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		shape.size = Vector2(10, 32)
		col.shape = shape
		knife.add_child(col)
		
		add_bullet(battle, knife)
		
		knife.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var tw = battle.create_tween()
		var fall_dur = randf_range(0.7, 0.95)
		tw.tween_property(knife, "position:y", floor_y, fall_dur)
		tw.chain().tween_callback(func():
			if is_instance_valid(knife): knife.queue_free()
		)
		
		await battle.get_tree().create_timer(0.48).timeout

## Pattern 2: Sweeping Cross Slashes
func pattern_cross_slashes(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	for i in range(3):
		if not is_instance_valid(battle) or not is_battle_active(battle):
			return
			
		var is_horizontal = (i % 2 == 0)
		
		# 1. Warning guide line (translucent red)
		var warn = Line2D.new()
		warn.z_index = 18
		warn.default_color = Color(1.0, 0.2, 0.2, 0.35)
		warn.width = 4.0
		
		var start_p: Vector2
		var end_p: Vector2
		
		if is_horizontal:
			var y_pos = dodge_pos.y + (dodge_size.y * (0.35 if i == 0 else 0.65))
			start_p = Vector2(dodge_pos.x - 10, y_pos)
			end_p = Vector2(dodge_pos.x + dodge_size.x + 10, y_pos)
		else:
			var x_pos = dodge_pos.x + dodge_size.x * 0.5
			start_p = Vector2(x_pos, dodge_pos.y - 10)
			end_p = Vector2(x_pos, dodge_pos.y + dodge_size.y + 10)
			
		warn.add_point(start_p)
		warn.add_point(end_p)
		add_bullet(battle, warn)
		
		# Flash warning
		var tw_warn = battle.create_tween()
		tw_warn.tween_property(warn, "modulate:a", 0.9, 0.25)
		await tw_warn.finished
		
		if not is_instance_valid(battle) or not is_battle_active(battle):
			if is_instance_valid(warn): warn.queue_free()
			return
			
		# 2. Slice Strike!
		if is_instance_valid(warn): warn.queue_free()
		
		var slash = Line2D.new()
		slash.z_index = 22
		slash.default_color = Color(1.0, 0.15, 0.15, 0.95)
		slash.width = 24.0
		slash.begin_cap_mode = Line2D.LINE_CAP_ROUND
		slash.end_cap_mode = Line2D.LINE_CAP_ROUND
		slash.add_point(start_p)
		slash.add_point(end_p)
		add_bullet(battle, slash)
		
		var hitbox = Area2D.new()
		var col = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		if is_horizontal:
			shape.size = Vector2(dodge_size.x + 20, 22.0)
			hitbox.position = Vector2(dodge_pos.x + dodge_size.x / 2.0, start_p.y)
		else:
			shape.size = Vector2(22.0, dodge_size.y + 20)
			hitbox.position = Vector2(start_p.x, dodge_pos.y + dodge_size.y / 2.0)
		col.shape = shape
		hitbox.add_child(col)
		add_bullet(battle, hitbox)
		
		hitbox.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var soul = get_soul(battle)
		if is_instance_valid(soul):
			if is_horizontal and absf(soul.position.y - start_p.y) <= 14.0:
				trigger_hit(battle)
			elif not is_horizontal and absf(soul.position.x - start_p.x) <= 14.0:
				trigger_hit(battle)
				
		shake_screen(battle, 0.2, 5.0)
		await battle.get_tree().create_timer(0.25).timeout
		
		var tw_fade = battle.create_tween().set_parallel(true)
		if is_instance_valid(slash):
			tw_fade.tween_property(slash, "width", 0.0, 0.1)
		await tw_fade.finished
		
		if is_instance_valid(slash): slash.queue_free()
		if is_instance_valid(hitbox): hitbox.queue_free()
		
		await battle.get_tree().create_timer(0.55).timeout
