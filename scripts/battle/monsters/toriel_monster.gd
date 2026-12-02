# toriel_monster.gd — Toriel in front of her house. Whoever fights her leaves the Ruins.
#
# Against the Human (like in the original): fire from above, flaming hands from the sides,
# a ring of fire. She does not want to kill the child: when his HP is low her fire goes
# around his SOUL. To spare her, keep choosing MERCY — every try she says something,
# until she gives in (MERCY_TO_SPARE). No running away from this fight.
# Against Sans: no mercy (the battle forces an overdrive, set by toriel_home.gd), harder fire.
# She hates him for his kills.
# The Human she forgives — unless he killed GENOCIDE_KILLS or more ("monster"): then she
# understands that, afraid of the new monster in the Ruins (Sans), she never watched the
# real one that fell here. Against him she does not hold back her fire.
# All lines are below.
extends RuinsMonster
class_name TorielMonster

const MERCY_TO_SPARE := 5
const LOW_HP := 0.35                     # Human's HP share under which her fire goes around him

const GENOCIDE_KILLS := 8              # the Human's kills from which she sees him as the monster

const HUMAN_TURNS := {
	"pacifist": ["...", "Ты же знаешь, что там тебя ждёт.", "Не заставляй меня делать тебе больно.", "Иди наверх. Пожалуйста.", "..."],
	"neutral": ["...", "Я не сержусь. Правда.", "Там, за дверью, будет хуже.", "Не заставляй меня делать тебе больно.", "Иди наверх. Пожалуйста."],
	"monster": ["...", "Я боялась не того монстра.", "Я впустила тебя в свой дом.", "Сколько их было? Ты хотя бы считал?", "..."],
}
const SANS_TURNS := [
	"Я слышала твой голос по телефону. Такой спокойный.",
	"А потом ты шёл по моим Руинам и оставлял пыль.",
	"Они выходили к каждому, кто проходил мимо. Даже к тебе.",
	"Ребёнка ты не получишь.",
	"Сколько ещё пыли ты принесёшь в мой дом?",
	"...",
]
const MERCY_LINES := {
	"pacifist": ["...Что ты делаешь?", "Нападай или уходи!", "Почему ты не дерёшься со мной?", "Там, за дверью, тебя убьют. Ты понимаешь это?", "...Хорошо. Если ты так хочешь уйти... иди."],
	"neutral": ["...Что ты делаешь?", "Нападай или уходи!", "Почему ты не дерёшься со мной?", "Там, за дверью, тебя убьют. Ты понимаешь это?", "...Хорошо. Если ты так хочешь уйти... иди."],
	"monster": ["...Нет.", "Я видела пыль. Слова тут не помогут.", "Ты думаешь, я тебе поверю?", "...", "...Уходи. Пока я не передумала."],
}
const MONSTER_DEATH := "* Ториэль: Так вот... кого мне надо было бояться...\n* Ториэль: Не его... тебя..."

var _turn := 0
var _mercy := 0


# How Toriel sees the Human: "pacifist" (no kills), "neutral", "monster" (GENOCIDE_KILLS+).
static func human_tier() -> String:
	var kills := int(GameManager.world_state["human"].get("kills", 0))
	if kills <= 0:
		return "pacifist"
	return "monster" if kills >= GENOCIDE_KILLS else "neutral"


func get_death_text(battle: Node) -> String:
	return MONSTER_DEATH if battle.is_human and human_tier() == "monster" else ""


func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	if act_name in ["Check", "Оценка"]:
		return super.handle_act(act_name, battle, is_human)
	if act_name == "Поговорить":
		return {"text": "* Ты пытаешься заговорить.\n* Ториэль смотрит сквозь тебя." if is_human
			else "* санс молчит.\n* она тоже.", "spareable": is_spareable}
	return super.handle_act(act_name, battle, is_human)


# battle_core asks this on MERCY while she is not ready yet.
func on_mercy_attempt(_battle: Node, is_human: bool) -> Dictionary:
	if not is_human:
		return {}
	_mercy += 1
	var lines: Array = MERCY_LINES[human_tier()]
	var line: String = lines[mini(_mercy, lines.size()) - 1]
	if _mercy >= MERCY_TO_SPARE:
		is_spareable = true
	return {"text": "* Ториэль: " + line, "spareable": is_spareable}


func get_speech_quote(battle: Node) -> String:
	var lines: Array = HUMAN_TURNS[human_tier()] if battle.is_human else SANS_TURNS
	var q: String = lines[mini(_turn, lines.size() - 1)]
	_turn += 1
	return q


# ── fire ──
func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var box := Rect2(dodge_pos, dodge_size)
	var hard: bool = not battle.is_human or human_tier() == "monster"
	match (pattern_index + _turn) % 3:
		0: _fire_rain(battle, box, 14 if hard else 10)
		1: _fire_hands(battle, box, hard)
		_: _fire_ring(battle, box, 10 if hard else 8)


func _spares_soul(battle: Node) -> bool:
	return battle.is_human and human_tier() != "monster" and float(battle.player_hp) / maxf(1.0, battle.player_max_hp) < LOW_HP


func _fire_rain(battle: Node, box: Rect2, n: int) -> void:
	for i in n:
		if not is_battle_active(battle):
			return
		var x0 := randf_range(box.position.x + 12, box.end.x - 12)
		var soul := get_soul(battle)
		if _spares_soul(battle) and is_instance_valid(soul) and absf(x0 - soul.position.x) < 26.0:
			continue                                   # she misses the child on purpose
		var speed := randf_range(130.0, 170.0)
		_fire(battle, func(t: float) -> Vector2:
			return Vector2(x0 + sin(t * 5.0 + x0) * 6.0, box.position.y - 12.0 + t * speed), (box.size.y + 24.0) / speed)
		await _wait(battle, DODGE_TIME * 0.85 / n)


func _fire_hands(battle: Node, box: Rect2, hard: bool) -> void:
	var rows := 5 if hard else 4
	for r in rows:
		if not is_battle_active(battle):
			return
		var from_left := r % 2 == 0
		var y := box.position.y + 18.0 + (box.size.y - 36.0) * randf()
		var soul := get_soul(battle)
		if _spares_soul(battle) and is_instance_valid(soul) and absf(y - soul.position.y) < 24.0:
			y = box.position.y + 18.0 if soul.position.y > box.get_center().y else box.end.y - 18.0
		for k in 3:
			var x0 := box.position.x - 14.0 - k * 22.0 if from_left else box.end.x + 14.0 + k * 22.0
			var dir := 1.0 if from_left else -1.0
			_fire(battle, func(t: float) -> Vector2:
				return Vector2(x0 + dir * t * 170.0, y + sin(t * 8.0 + k) * 5.0), (box.size.x + 90.0) / 170.0)
		await _wait(battle, DODGE_TIME / rows)


func _fire_ring(battle: Node, box: Rect2, n: int) -> void:
	for w in 2:
		if not is_battle_active(battle):
			return
		var soul := get_soul(battle)
		var center: Vector2 = soul.position if is_instance_valid(soul) else box.get_center()
		var gap := randi() % n                          # one way out of the ring
		var spin := randf() * TAU
		for i in n:
			if i == gap or (_spares_soul(battle) and i % 2 == 0):
				continue
			var a := spin + TAU * i / n
			_fire(battle, func(t: float) -> Vector2:
				var r := maxf(0.0, 80.0 - t * 44.0)
				return center + Vector2.RIGHT.rotated(a + t * 0.6) * r, 80.0 / 44.0)
		await _wait(battle, DODGE_TIME / 2.0)


# A fireball: RuinsMonster's bullet (her bullet_textures are fire, enemies/toriel.tres).
func _fire(battle: Node, path: Callable, life: float) -> void:
	_fly(battle, path, life)
