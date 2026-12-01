# jamal_monster.gd — Self-contained monster cell for Jamal.
# Encapsulates Jamal's acts, soda attacks, dialogues, and multi-monster combinations.
extends BaseMonster
class_name JamalMonster

# ── ACT Responses ──

func get_act_options(is_human: bool) -> Array:
	return [
		"Check",
		"Поздороваться",
		"Спросить 'Как сам?'",
		"Предложить тост",
		"Спеть 'Happy Birthday'",
		"Поздравить от души!"
	]

func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	match act_name:
		"Check", "Оценка":
			return {
				"text": "* ДЖАМАЛ - ATK 7 DEF 3\n* Главный ценитель газировки и хорошего настроения!\n* Не откажется от доброго тоста.",
				"spareable": is_spareable
			}
		"Поздороваться":
			return {
				"text": "* Вы жмёте руку Джамалу.\n* Он радостно улыбается и протягивает вам стаканчик!",
				"spareable": is_spareable
			}
		"Спросить 'Как сам?'":
			return {
				"text": "* Вы спрашиваете, как дела.\n* Джамал отвечает: 'Жизнь бьёт ключом, как свежая кола!'",
				"spareable": is_spareable
			}
		"Предложить тост", "Спеть 'Happy Birthday'", "Поздравить от души!":
			is_spareable = true
			return {
				"text": "* Вы произносите душевные слова!\n* Джамал растроган до глубины души и чокается баночкой колы!\n* (Джамал готов принять пощаду!)",
				"spareable": true
			}
		_:
			return super.handle_act(act_name, battle, is_human)

func get_speech_quote(battle: Node) -> String:
	if is_spareable:
		return "Ты лучший друг!"
	var quotes = [
		"Освежись!",
		"В стекле вкуснее!",
		"Попробуй на вкус!",
		"Газики пошли!",
		"Я на диете... шучу!"
	]
	return quotes.pick_random()

const COKE_BOTTLE_TEX = preload("res://sprites/enemies/jamal/attacks/coke_bottle.png")
const COKE_BUBBLE_TEX = preload("res://sprites/enemies/jamal/attacks/coke_bubble.png")

# ── Attacks: Soda Bubbles & Rolling Cans ──

func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if pattern_index == 0:
		pattern_soda_bubbles(battle, dodge_pos, dodge_size)
	else:
		pattern_rolling_cans(battle, dodge_pos, dodge_size)

func pattern_soda_bubbles(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	# Bouncing sparkling soda bubbles rising from the bottom
	var floor_y = dodge_pos.y + dodge_size.y - 12
	var min_x = dodge_pos.x + 20
	var max_x = dodge_pos.x + dodge_size.x - 20
	
	for i in range(6):
		if not is_battle_active(battle): return
		var bubble = Area2D.new()
		var start_x = randf_range(min_x, max_x)
		bubble.position = Vector2(start_x, floor_y)
		bubble.z_index = 16
		
		var spr = Sprite2D.new()
		spr.texture = COKE_BUBBLE_TEX
		spr.scale = Vector2(1.2, 1.2)
		bubble.add_child(spr)
		
		var col = CollisionShape2D.new()
		var circ = CircleShape2D.new()
		circ.radius = 8.0
		col.shape = circ
		bubble.add_child(col)
		
		add_bullet(battle, bubble)
		
		bubble.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var tw = battle.create_tween()
		var target_y = dodge_pos.y - 20.0
		var float_dur = randf_range(1.5, 2.0)
		tw.tween_property(bubble, "position:y", target_y, float_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func():
			if is_instance_valid(bubble): bubble.queue_free()
		)
		
		await battle.get_tree().create_timer(0.45).timeout

func pattern_rolling_cans(battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var floor_y = dodge_pos.y + dodge_size.y - 16
	var min_x = dodge_pos.x - 25
	var max_x = dodge_pos.x + dodge_size.x + 25
	
	for i in range(3):
		if not is_battle_active(battle): return
		var bottle = Area2D.new()
		var from_left = (i % 2 == 0)
		bottle.position = Vector2(min_x if from_left else max_x, floor_y)
		bottle.z_index = 16
		
		var spr = Sprite2D.new()
		spr.texture = COKE_BOTTLE_TEX
		spr.scale = Vector2(1.2, 1.2)
		spr.rotation_degrees = 90.0 if from_left else -90.0
		bottle.add_child(spr)
		
		var col = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = Vector2(24, 20)
		col.shape = rect
		bottle.add_child(col)
		
		add_bullet(battle, bottle)
		
		bottle.body_entered.connect(func(body):
			if body == get_soul(battle):
				trigger_hit(battle)
		)
		
		var tw = battle.create_tween()
		var target_x = max_x if from_left else min_x
		tw.tween_property(bottle, "position:x", target_x, 1.3)
		tw.chain().tween_callback(func():
			if is_instance_valid(bottle): bottle.queue_free()
		)
		
		await battle.get_tree().create_timer(1.1).timeout

# ── Multi-Monster Synergies ──

func can_combo_with(other_monster: BaseMonster) -> bool:
	return other_monster is FroggitMonster or other_monster is SansMonster

func trigger_combo_attack(other_monster: BaseMonster, battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	# Synergy: Jamal rolls cans while partner attacks from the top/walls!
	pattern_rolling_cans(battle, dodge_pos, dodge_size)
	other_monster.trigger_attack(battle, 0, dodge_pos, dodge_size)
