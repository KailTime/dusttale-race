# base_monster.gd — Base class for monster behavior cells.
# Encapsulates acts, dialogues, unique bullet patterns, and multi-monster synergy combos.
extends RefCounted
class_name BaseMonster

var enemy_data: EnemyData
var is_spareable: bool = false
var turn_count: int = 0

func setup(p_data: EnemyData) -> void:
	enemy_data = p_data
	is_spareable = false
	turn_count = 0

# ── ACT & Dialogue System ──

func get_act_options(is_human: bool) -> Array:
	if enemy_data and enemy_data.act_options.size() > 0:
		return enemy_data.act_options
	return ["Check"]

func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	var disp_name = enemy_data.name.to_upper() if enemy_data else "ENEMY"
	var atk_val = enemy_data.attack if enemy_data else 4
	var def_val = enemy_data.defense if enemy_data else 5
	var desc = ""
	if is_human:
		desc = enemy_data.check_description if (enemy_data and enemy_data.check_description != "") else "Кажется, он готов к бою."
	else:
		desc = enemy_data.check_description_sans if (enemy_data and enemy_data.check_description_sans != "") else "..."
		
	match act_name:
		"Check", "Оценка":
			return {
				"text": "* %s - ATK %d DEF %d\n* %s" % [disp_name, atk_val, def_val, desc],
				"spareable": is_spareable
			}
		_:
			return {
				"text": "* Вы взаимодействуете с %s." % (enemy_data.name if enemy_data else "врагом"),
				"spareable": is_spareable
			}

func get_speech_quote(battle: Node) -> String:
	if enemy_data and enemy_data.speech_quotes.size() > 0:
		return enemy_data.speech_quotes.pick_random()
	return "..."

func get_flavor_text(battle: Node) -> String:
	if is_spareable:
		return "* " + (enemy_data.name if enemy_data else "Враг") + " больше не хочет сражаться."
	if enemy_data and enemy_data.encounter_text != "":
		return "* " + enemy_data.encounter_text
	return "* Враг насторожен."

# ── Combat & Attacks ──

func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	pass

# ── Multi-Monster Synergy / Combo Attacks ──

func can_combo_with(other_monster: BaseMonster) -> bool:
	return false

func trigger_combo_attack(other_monster: BaseMonster, battle: Node, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	# Default behavior when 2 monsters attack at once: run both patterns simultaneously
	trigger_attack(battle, 0, dodge_pos, dodge_size)
	other_monster.trigger_attack(battle, 0, dodge_pos, dodge_size)

# ── Bullet & Battle Utilities for Child Classes ──

static func is_battle_active(battle: Node) -> bool:
	if not is_instance_valid(battle):
		return false
	if battle.has_method("is_dodge_phase"):
		return battle.is_dodge_phase()
	return true

static func get_soul(battle: Node) -> Node:
	if is_instance_valid(battle) and "soul_node" in battle:
		return battle.soul_node
	return null

static func add_bullet(battle: Node, bullet: Node2D) -> void:
	if not is_instance_valid(battle) or not is_instance_valid(bullet):
		return
	if battle.has_method("register_bullet"):
		battle.register_bullet(bullet)
	elif "bullets_container" in battle and is_instance_valid(battle.bullets_container):
		battle.bullets_container.add_child(bullet)
		if "bullets_list" in battle:
			battle.bullets_list.append(bullet)

static func trigger_hit(battle: Node) -> void:
	if is_instance_valid(battle) and battle.has_method("_on_soul_hit"):
		battle._on_soul_hit()

static func shake_screen(battle: Node, duration: float = 0.25, intensity: float = 6.0) -> void:
	if is_instance_valid(battle) and battle.has_method("_shake_screen"):
		battle._shake_screen(duration, intensity)

static func point_distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var ab_len_sq = ab.length_squared()
	if ab_len_sq < 0.001:
		return p.distance_to(a)
	var t = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	var projection = a + ab * t
	return p.distance_to(projection)

# ── Monster Cell Factory ──

static func create_for_enemy(p_enemy_data: EnemyData) -> BaseMonster:
	if p_enemy_data == null:
		return FroggitMonster.new()
	var ename = p_enemy_data.name.to_lower()
	if "froggit" in ename or "фроггит" in ename:
		return FroggitMonster.new()
	elif "sans" in ename or "санс" in ename:
		return SansMonster.new()
	elif "jamal" in ename or "джамал" in ename:
		return JamalMonster.new()
	elif "human" in ename or "человек" in ename:
		return HumanMonster.new()
	elif "napstablook" in ename or "напстаблук" in ename:
		return NapstablookMonster.new()
	elif "toriel" in ename or "ториэль" in ename:
		return TorielMonster.new()
	elif "dummy" in ename or "манекен" in ename:
		return RuinsMonster.new()      # ACTs from its data, no bullets: it just stands there
	# Any other monster described fully by its EnemyData (Whimsun, Loox ...).
	if not p_enemy_data.bullet_textures.is_empty():
		return RuinsMonster.new()
	return FroggitMonster.new()
