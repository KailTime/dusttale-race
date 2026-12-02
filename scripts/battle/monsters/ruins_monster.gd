# ruins_monster.gd — a monster of the Ruins that has no script of its own.
#
# Everything comes from its EnemyData (enemies/<name>.tres):
#   ACT texts (act_texts), which ACTs make it spareable (spare_acts), quotes,
#   its bullets (bullet_textures) and how they move (attack_style):
#     "flutter" — drift down from the top, swaying side to side
#     "rain"    — fall straight down, one after another
#     "ring"    — a ring around the soul closes in on it
#     "sides"   — rows run in from the left and the right walls
#     "bounce"  — blobs hop across the box in arcs
# BaseMonster.create_for_enemy() picks this for any EnemyData with bullet_textures.
extends BaseMonster
class_name RuinsMonster

const DODGE_TIME := 5.0          # the battle's dodge phase is a little longer than this
const BULLET_SCALE := 1.6
const HIT_RADIUS := 7.0


func handle_act(act_name: String, battle: Node, is_human: bool) -> Dictionary:
	if act_name in ["Check", "Оценка"]:
		return super.handle_act(act_name, battle, is_human)
	var texts: Dictionary = enemy_data.act_texts if enemy_data else {}
	if not texts.has(act_name):
		return super.handle_act(act_name, battle, is_human)
	if act_name in enemy_data.spare_acts:
		is_spareable = true
	var text: String = str(texts[act_name]).format({"name": enemy_data.name})
	return {"text": text, "spareable": is_spareable}


func get_speech_quote(battle: Node) -> String:
	if is_spareable and enemy_data and enemy_data.spared_quote != "":
		return enemy_data.spared_quote
	return super.get_speech_quote(battle)


# ════════════════════════════════════════
#  ATTACKS
# ════════════════════════════════════════
func trigger_attack(battle: Node, pattern_index: int, dodge_pos: Vector2, dodge_size: Vector2) -> void:
	if enemy_data == null or enemy_data.bullet_textures.is_empty():
		return
	var box := Rect2(dodge_pos, dodge_size)
	var n := maxi(1, enemy_data.bullet_count)
	match enemy_data.attack_style:
		"flutter": _flutter(battle, box, n)
		"ring": _ring(battle, box, n)
		"sides": _sides(battle, box, n)
		"bounce": _bounce(battle, box, n)
		_: _rain(battle, box, n)


func _flutter(battle: Node, box: Rect2, n: int) -> void:
	for i in n:
		if not is_battle_active(battle):
			return
		var x0 := randf_range(box.position.x + 20, box.end.x - 20)
		var phase := randf() * TAU
		_fly(battle, func(t: float) -> Vector2:
			return Vector2(x0 + sin(t * 2.6 + phase) * 34.0, box.position.y - 12.0 + t * 55.0), 6.0)
		await _wait(battle, DODGE_TIME / n)


func _rain(battle: Node, box: Rect2, n: int) -> void:
	for i in n:
		if not is_battle_active(battle):
			return
		var x0 := randf_range(box.position.x + 14, box.end.x - 14)
		var speed := randf_range(140.0, 190.0)
		_fly(battle, func(t: float) -> Vector2:
			return Vector2(x0, box.position.y - 12.0 + t * speed), (box.size.y + 20.0) / speed)
		await _wait(battle, DODGE_TIME * 0.8 / n)


func _ring(battle: Node, box: Rect2, n: int) -> void:
	var waves := 3
	for w in waves:
		if not is_battle_active(battle):
			return
		var soul := get_soul(battle)
		var center: Vector2 = soul.position if is_instance_valid(soul) else box.get_center()
		var start_r := 78.0
		var spin := randf() * TAU
		for i in n:
			var a := spin + TAU * i / n
			_fly(battle, func(t: float) -> Vector2:
				var r := maxf(0.0, start_r - t * 45.0)
				return center + Vector2.RIGHT.rotated(a + t * 0.8) * r, start_r / 45.0)
		await _wait(battle, DODGE_TIME / waves)


func _sides(battle: Node, box: Rect2, n: int) -> void:
	var rows := 4
	for row in rows:
		if not is_battle_active(battle):
			return
		var from_left := row % 2 == 0
		var gap := randi_range(0, n - 1)            # one hole to slip through
		for i in n:
			if i == gap:
				continue
			var y := box.position.y + 12.0 + (box.size.y - 24.0) * i / maxf(1.0, n - 1)
			var x0 := box.position.x - 12.0 if from_left else box.end.x + 12.0
			var dir := 1.0 if from_left else -1.0
			_fly(battle, func(t: float) -> Vector2:
				return Vector2(x0 + dir * t * 150.0, y), (box.size.x + 24.0) / 150.0)
		await _wait(battle, DODGE_TIME / rows)


func _bounce(battle: Node, box: Rect2, n: int) -> void:
	var floor_y := box.end.y - 10.0
	for i in n:
		if not is_battle_active(battle):
			return
		var from_left := randf() < 0.5
		var x0 := box.position.x + 10.0 if from_left else box.end.x - 10.0
		var vx := randf_range(70.0, 110.0) * (1.0 if from_left else -1.0)
		var hop := randf_range(0.7, 1.0)                    # seconds per hop
		var height := randf_range(50.0, box.size.y - 30.0)
		_fly(battle, func(t: float) -> Vector2:
			var k := fmod(t, hop) / hop                       # 0..1 within a hop
			return Vector2(x0 + vx * t, floor_y - 4.0 * height * k * (1.0 - k)), box.size.x / absf(vx))
		await _wait(battle, DODGE_TIME / n)


# One bullet that follows `path(t)` for `life` seconds (t = seconds since it appeared).
# `textures`: other bullet frames than the monster's own (enemy_data.bullet_textures).
func _fly(battle: Node, path: Callable, life: float, textures: Array = []) -> void:
	var frames: Array = textures if not textures.is_empty() else Array(enemy_data.bullet_textures)
	var b := Area2D.new()
	b.z_index = 16
	var spr := Sprite2D.new()
	spr.texture = frames[0]
	spr.scale = Vector2.ONE * BULLET_SCALE
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_child(spr)
	var col := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = HIT_RADIUS
	col.shape = circ
	b.add_child(col)
	b.position = path.call(0.0)
	add_bullet(battle, b)
	b.body_entered.connect(func(body):
		if body == get_soul(battle):
			trigger_hit(battle))
	var t := 0.0
	while is_instance_valid(b) and is_battle_active(battle) and t < life:
		t += battle.get_process_delta_time()
		b.position = path.call(t)
		if frames.size() > 1:
			spr.texture = frames[int(t * 6.0) % frames.size()]
		await battle.get_tree().process_frame
	if is_instance_valid(b):
		b.queue_free()


func _wait(battle: Node, sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while is_battle_active(battle) and Time.get_ticks_msec() < end:
		await battle.get_tree().process_frame
