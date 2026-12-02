# napstablook_monster.gd — Napstablook. Pretends to sleep in the long hall (Room_10).
#
# ACT "Подбодрить" three times → his tears make a top hat and he can be spared.
# His attacks are tears: a rain of drops, and waves of tears from the sides.
# "Killed" by the Human, he does not die: he says goodbye and fades away
# (EnemyData.not_a_kill: no EXP, not a kill, no dust).
# Sans's magic does kill a ghost (EnemyData.sans_kills): a real kill, dust and EXP.
# Against Sans, once hurt (FLEE_AT), he tries to float away; bones rise around him and
# pull him back. From then on he does not fight back — he only begs (BEG). Sans can still
# let him go (MERCY), or not.
extends RuinsMonster
class_name NapstablookMonster

const HAT := [
	preload("res://sprites/enemies/napstablook/battle/hat_0.png"), preload("res://sprites/enemies/napstablook/battle/hat_1.png"),
	preload("res://sprites/enemies/napstablook/battle/hat_2.png"), preload("res://sprites/enemies/napstablook/battle/hat_3.png"),
	preload("res://sprites/enemies/napstablook/battle/hat_4.png"), preload("res://sprites/enemies/napstablook/battle/hat_5.png"),
]
const CHEERS_TO_SPARE := 3
const CHEER_TEXTS := [
	"* Ты улыбаешься Напстаблуку.\n* Напстаблук: ...о. спасибо...",
	"* Ты рассказываешь смешную историю.\n* Напстаблук: хех... ну, почти смешно...",
	"* Ты подбадриваешь его ещё раз.\n* Напстаблук: смотри... я называю это \"шикарный блук\"...",
]
const STREAM := [preload("res://sprites/enemies/napstablook/attacks/stream_0.png"), preload("res://sprites/enemies/napstablook/attacks/stream_1.png")]

const FLEE_AT := 0.75                    # HP share under which he tries to flee from Sans
const BEG := [
	"п-пожалуйста...",
	"я ведь никому не мешал...",
	"я просто хотел полежать тут...",
	"...это из-за меня, да? как всегда...",
	"...если тебе от этого станет легче... ладно...",
]
const BONE_V := preload("res://sprites/player/Sans/battle/bone_vert.png")
const BONE_H := preload("res://sprites/player/Sans/battle/bone_horiz.png")

var _cheers := 0
var _caged := false
var _beg := 0


func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	if act_name == "Подбодрить":
		_cheers += 1
		var text: String = CHEER_TEXTS[mini(_cheers, CHEER_TEXTS.size()) - 1]
		if _cheers >= CHEERS_TO_SPARE and not is_spareable:
			is_spareable = true
			_grow_hat(battle)
		if not is_human:
			text = text.replace("* Ты ", "* Санс ").replace("улыбаешься", "улыбается").replace("рассказываешь", "рассказывает").replace("подбадриваешь", "подбадривает")
		return {"text": text, "spareable": is_spareable}
	return super.handle_act(act_name, battle, is_human)


# The tears pile up into a top hat on his head.
func _grow_hat(battle: Node) -> void:
	var body: Sprite2D = battle.enemy_sprite
	if not is_instance_valid(body) or body.texture == null:
		return
	var hat := Sprite2D.new()
	hat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hat.position = Vector2(0, -body.texture.get_height() / 2.0 - 8.0)
	body.add_child(hat)
	for f in HAT.size():
		hat.texture = HAT[f]
		await battle.get_tree().create_timer(0.12).timeout
		if not is_instance_valid(hat):
			return


func get_speech_quote(battle: Node) -> String:
	if _caged:
		var q: String = BEG[mini(_beg, BEG.size() - 1)]
		_beg += 1
		return q
	return super.get_speech_quote(battle)


# battle_core: before his turn. Against Sans, hurt enough → the escape that fails.
func before_turn(battle: Node) -> void:
	if battle.is_human or _caged or battle.enemy_hp <= 0 or battle.enemy_hp > battle.enemy_max_hp * FLEE_AT:
		return
	_caged = true
	is_spareable = true                      # (he is no threat any more: MERCY lets him go)
	var body: Sprite2D = battle.enemy_sprite
	var home := body.position
	battle.flavor_label.visible = true
	battle.flavor_label.text = "* Напстаблук пытается уплыть..."
	var tw := body.create_tween().set_parallel()
	tw.tween_property(body, "position", home + Vector2(170, -20), 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(body, "modulate:a", 0.45, 1.3)
	await battle.get_tree().create_timer(1.1).timeout
	if not is_instance_valid(body):
		return
	_cage(body)
	battle.flavor_label.text = "* Кости поднимаются вокруг него.\n* Уплыть некуда."
	SansThoughts.say("не уйдёшь." if GameManager.sans_path == "determination" else "...прости, блуки.", 2.2)
	await battle.get_tree().create_timer(0.7).timeout
	var back := body.create_tween().set_parallel()
	back.tween_property(body, "position", home, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	back.tween_property(body, "modulate:a", 1.0, 0.8)
	await battle.get_tree().create_timer(1.6).timeout
	battle.flavor_label.text = "* Напстаблук: н-нет... пожалуйста...\n* Напстаблук: я не буду... я просто... лягу обратно..."
	await battle.get_tree().create_timer(2.6).timeout


# Bones spring up around him (children of his sprite: they go where he goes, and fade with him).
func _cage(body: Sprite2D) -> void:
	var r := body.get_rect()
	var bones := []
	for side in [-1, 1]:
		for k in 2:
			var x := (r.position.x - 8.0 - k * 10.0) if side < 0 else (r.end.x + 8.0 + k * 10.0)
			bones.append([BONE_V, Vector2(x, r.get_center().y + 6.0)])
	bones.append([BONE_H, Vector2(r.get_center().x, r.end.y + 8.0)])
	bones.append([BONE_H, Vector2(r.get_center().x, r.position.y - 6.0)])
	for i in bones.size():
		var b := Sprite2D.new()
		b.texture = bones[i][0]
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var to: Vector2 = bones[i][1]
		b.position = to + Vector2(0, 40)
		b.modulate.a = 0.0
		body.add_child(b)
		var tw := b.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_property(b, "position", to, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "modulate:a", 1.0, 0.12)
		tw.tween_callback(_sway.bind(b, to.y, 0.6 + i * 0.05))


func _sway(b: Sprite2D, y: float, t: float) -> void:
	if not is_instance_valid(b):
		return
	var sway := b.create_tween().set_loops()
	sway.tween_property(b, "position:y", y - 1.5, t)
	sway.tween_property(b, "position:y", y + 1.5, t)


func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	var box := Rect2(dodge_pos, dodge_size)
	if is_spareable:
		return                                   # he is happy now: no more tears
	if pattern_index % 2 == 0:
		_rain(battle, box, 14)
	else:
		_tear_waves(battle, box)


# Waves of tears from the left and the right, wobbling.
func _tear_waves(battle: Node, box: Rect2) -> void:
	for w in 4:
		if not is_battle_active(battle):
			return
		var from_left := w % 2 == 0
		var y := box.position.y + 20.0 + randf() * (box.size.y - 40.0)
		for k in 4:
			var x0 := box.position.x - 12.0 - k * 26.0 if from_left else box.end.x + 12.0 + k * 26.0
			var dir := 1.0 if from_left else -1.0
			_fly(battle, func(t: float) -> Vector2:
				return Vector2(x0 + dir * t * 120.0, y + sin(t * 4.0 + k) * 18.0), (box.size.x + 120.0) / 120.0, STREAM)
		await _wait(battle, DODGE_TIME / 4.0)
