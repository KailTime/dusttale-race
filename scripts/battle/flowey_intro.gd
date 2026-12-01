# flowey_intro.gd — the Human meets Flowey (Room_02). A scripted scene, not BattleCore.
#
# Flowey starts his lesson: the SOUL, LV, how to move, the "friendship seeds"...
# and right when he throws them, the red SOUL trembles and breaks his script: the box
# tears open to a real battle box and FIGHT / ACT / ITEM / MERCY come up on their own.
#   FIGHT          → 6 damage. Flowey, in shock, burrows away at once.
#   ACT/ITEM/MERCY → Flowey stares at you in shock: "Ч...что за?" — and burrows away.
# Emits finished(choice) with "fight" / "act" / "item" / "mercy" while the screen is
# black; the scene then fades back to the room and frees itself.
#
# Flowey's lines: LESSON below (face, text, event). Optional sounds: res://sounds/sfx/
# flowey_glitch / flowey_hit / flowey_burrow (.ogg/.wav/.mp3), played if they exist.
extends CanvasLayer

signal finished(choice: String)

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const DIR := "res://sprites/npc/flowey/"
const SOUL_TEX := preload("res://sprites/player/Frisk/simple/soul_human.png")   # 8 frames, 0 = red
const BUTTON_TEX := [
	preload("res://sprites/general/ui_buttons_fight.png"),
	preload("res://sprites/general/ui_buttons_act.png"),
	preload("res://sprites/general/ui_buttons_item.png"),
	preload("res://sprites/general/ui_buttons_mercy.png"),
]
const ATTACK_TARGET := preload("res://scripts/battle/attack_target.gd")
const CHOICES := ["fight", "act", "item", "mercy"]

# Faces: texture + frame count (2 frames = the mouth moves while he talks).
const FACES := {
	"nice": ["flowey_nice.png", 2],
	"side": ["flowey_niceside.png", 2],
	"plain": ["flowey_plain.png", 2],
	"wink": ["flowey_wink.png", 1],
	"sideshock": ["flowey_sideshock.png", 1],
	"shock": ["flowey_hurt.png", 1],
}

# The lesson. Events: "move" — the SOUL can move from here, and this line waits until the
# player has really moved it (no Z); "seeds" — the seeds come out.
const LESSON := [
	["nice", "Привет!\nЯ Флауи. Цветочек Флауи!", ""],
	["side", "Хм-м... Ты тут новенький, да?\nСовсем растерялся, наверное.", ""],
	["nice", "Ничего! Кто-то же должен тебе всё объяснить.\nТак и быть, это буду я!", ""],
	["nice", "Видишь сердечко? Это твоя ДУША. Сама суть тебя!", ""],
	["side", "Подвигай её стрелками.\nВлево... вправо... вверх... вниз...", "move"],
	["nice", "Вот так! Правильно, молодец!", ""],
	["nice", "Пока она слабенькая. Но станет сильнее, если набрать побольше LV.", ""],
	["wink", "Что такое LV? Это УРовень... ЛЮБВИ, конечно! LV — это же LOVE, хи-хи!", ""],
	["nice", "А любовью здесь, внизу, делятся вот так...", "seeds"],
	["side", "...маленькими белыми «семечками дружбы»!", ""],
	["nice", "Уворачиваться — это от врагов. От друзей не уворачиваются!\nЛови их. Лови как можно больше!", ""],
]
const NOT_FIGHT_TEXT := {
	"act": "* Ты смотришь на цветок.",
	"item": "* Ты тянешься к карману...",
	"mercy": "* Ты щадишь цветок.",
}

const FIGHT_DAMAGE := 6
const FLOWEY_HP := 20                     # only for the bar under the damage number
const SOUL_SPEED := 150.0
const MOVE_NEEDED := 70.0                  # px the soul must travel before he praises you
const CHAR_TIME := 0.035
const LESSON_BOX := Rect2(496, 300, 160, 160)
const BATTLE_BOX := Rect2(276, 300, 600, 200)     # = BattleCore's box
const FLOWEY_POS := Vector2(576, 222)             # centre of his sprite
const FLOWEY_SCALE := 3.0
const GROUND_Y := 288.0                           # he burrows below this line
const BUTTON_XS := [330, 480, 640, 800]
const BUTTON_Y := 580.0

var _font: Font
var _player: Node2D
var _root: Control                 # everything of the scene (faded in / out together)
var _black: ColorRect               # the flash and fades over everything
var _box_bg: ColorRect
var _box_border: ReferenceRect
var _box := LESSON_BOX
var _flowey_clip: Control
var _flowey: Sprite2D
var _face := "nice"
var _bubble: PanelContainer
var _bubble_label: Label
var _flavor: Label
var _soul: Sprite2D
var _soul_pos := Vector2.ZERO       # where the soul is; the drawn one may tremble around it
var _soul_free := false
var _moved := 0.0                   # px the soul travelled while free
var _hud: Control
var _tremble := 0.0                 # px
var _seeds: Array[Sprite2D] = []
var _buttons: Array[Sprite2D] = []
var _cursor := 0
var _in_menu := false
var _attack_line: ColorRect
var _attack_running := false

var _typing := false
var _skip := false
var _confirm := false


func _init() -> void:
	layer = 96


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	_build()


# ════════════════════════════════════════
#  RUN
# ════════════════════════════════════════
func start(player: Node2D, _flowey_npc: Node2D = null) -> void:
	_player = player
	_freeze_player(true)
	await _encounter_flash()
	await _lesson()
	await _break_through()
	var choice: String = await _menu()
	if choice == "fight":
		await _fight()
	else:
		await _not_fight(choice)
	await _end(choice)


func _encounter_flash() -> void:
	var from := _player.get_global_transform_with_canvas().origin
	_soul.position = from
	_soul_pos = from
	for i in 3:
		_black.color.a = 0.85
		_soul.visible = true
		await _sleep(0.08)
		_black.color.a = 0.2
		_soul.visible = false
		await _sleep(0.08)
	_black.color.a = 1.0
	_soul.visible = true
	_soul.z_index = 10                       # over the black while it flies to the box
	var tw := create_tween()
	tw.tween_property(self, "_soul_pos", _box.get_center(), 0.35)
	await tw.finished
	_root.visible = true
	_soul.z_index = 0
	tw = create_tween()
	tw.tween_property(_black, "color:a", 0.0, 0.3)
	await tw.finished


func _lesson() -> void:
	for line in LESSON:
		match line[2]:
			"seeds": _spawn_seeds()
			"move":
				_soul_free = true
				await _say_until_moved(line[0], line[1])
				continue
		await _say(line[0], line[1])
	_set_face("nice")


# The seeds start towards the soul... and the SOUL breaks the script.
func _break_through() -> void:
	_bubble.visible = false
	var t := 0.0
	while t < 0.45:                          # they start to fly
		var d := get_process_delta_time()
		t += d
		for s in _seeds:
			s.position += (_soul_pos - s.position).normalized() * 60.0 * d
		await get_tree().process_frame
	# everything stops; only the soul moves — it shakes
	_soul_free = false
	_set_face("plain")
	_play("flowey_glitch")
	var tw := create_tween()
	tw.tween_property(self, "_tremble", 3.0, 1.0)
	await tw.finished
	await _sleep(0.3)
	# the box tears open in jerks to a real battle box; the seeds drop out
	for s in _seeds:
		var fade := create_tween()
		fade.tween_property(s, "modulate:a", 0.0, 0.25)
		fade.tween_callback(s.queue_free)
	_seeds.clear()
	var steps := 4
	var from := _box
	for i in steps:
		var k := float(i + 1) / steps
		var r := Rect2(from.position.lerp(BATTLE_BOX.position, k), from.size.lerp(BATTLE_BOX.size, k))
		r.position += Vector2(randf_range(-6, 6), randf_range(-4, 4)) if i < steps - 1 else Vector2.ZERO
		_set_box(r)
		_box_border.border_color = Color.RED if i % 2 == 0 else Color.WHITE
		_shake(0.12, 5.0)
		await _sleep(0.09)
	_box_border.border_color = Color.WHITE
	_soul_pos = _soul_pos.clamp(_box.position + Vector2(10, 10), _box.end - Vector2(10, 10))
	# the name / LV / HP and the buttons flicker in one by one
	for blink in 3:
		_hud.visible = blink % 2 == 0
		await _sleep(0.04)
	_hud.visible = true
	await _sleep(0.08)
	for i in 4:
		for blink in 3:
			_buttons[i].visible = blink % 2 == 0
			await _sleep(0.04)
		_buttons[i].visible = true
		await _sleep(0.08)
	_set_face("sideshock")
	_tremble = 1.0
	await _type(_flavor, "* Моя ДУША дрожит.\n* Он кажется забыл кто тут главный.")


func _menu() -> String:
	_cursor = 0
	_in_menu = true
	_refresh_menu()
	_confirm = false
	while not _confirm:
		await get_tree().process_frame
	_in_menu = false
	for b in _buttons:
		b.frame = 0
	_flavor.text = ""
	return CHOICES[_cursor]


func _fight() -> void:
	# the timing bar — it hits for 6 wherever it stops
	_soul.visible = false
	var board = ATTACK_TARGET.new()
	board.setup(Rect2(_box.position + Vector2(10, 10), _box.size - Vector2(20, 20)), _box.get_center().x)
	_root.add_child(board)
	_attack_line = ColorRect.new()
	_attack_line.color = Color.WHITE
	_attack_line.size = Vector2(12, _box.size.y - 20)
	_attack_line.position = _box.position + Vector2(10, 10)
	_root.add_child(_attack_line)
	_attack_running = true
	_confirm = false
	while _attack_running and not _confirm:
		_attack_line.position.x += 450.0 * get_process_delta_time()
		if _attack_line.position.x > _box.end.x - 22:
			break
		await get_tree().process_frame
	_attack_running = false
	await _sleep(0.15)
	board.queue_free()
	_attack_line.queue_free()
	# the slash
	_play("flowey_hit")
	var strike := Sprite2D.new()
	strike.texture = load(DIR + "strike.png")
	strike.hframes = 6
	strike.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strike.scale = Vector2(2, 2)
	strike.position = FLOWEY_POS
	_root.add_child(strike)
	for f in 6:
		strike.frame = f
		await _sleep(0.06)
	strike.queue_free()
	# hit: shock face, shake, the number and the bar
	_set_face("shock")
	var home := _flowey.position
	var shake := create_tween()
	for i in 6:
		shake.tween_property(_flowey, "position:x", home.x + (8.0 if i % 2 == 0 else -8.0) * (1.0 - i / 6.0), 0.05)
	shake.tween_property(_flowey, "position:x", home.x, 0.05)
	await _damage_number(FIGHT_DAMAGE)
	await _sleep(0.25)
	await _burrow(0.22)


func _not_fight(choice: String) -> void:
	await _type(_flavor, NOT_FIGHT_TEXT.get(choice, "* ..."))
	await _sleep(0.5)
	_set_face("shock")
	await _sleep(0.6)
	await _say("shock", "Ч...что за?", 0.09)
	await _burrow(0.6)


func _end(choice: String) -> void:
	await _sleep(0.6)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.4)
	await tw.finished
	_root.visible = false
	_soul.visible = false
	finished.emit(choice)
	await _sleep(0.2)
	_freeze_player(false)
	tw = create_tween()
	tw.tween_property(_black, "color:a", 0.0, 0.4)
	await tw.finished
	queue_free()


# ════════════════════════════════════════
#  PIECES
# ════════════════════════════════════════
func _say(face: String, text: String, char_time := CHAR_TIME) -> void:
	_set_face(face)
	_bubble.visible = true
	await _type(_bubble_label, text, char_time, true)
	await _wait_confirm()


# Like _say, but Z does nothing: it goes on once the player has moved the soul.
func _say_until_moved(face: String, text: String) -> void:
	_set_face(face)
	_bubble.visible = true
	_moved = 0.0
	await _type(_bubble_label, text, CHAR_TIME, true)
	while _moved < MOVE_NEEDED:
		await get_tree().process_frame
	await _sleep(0.25)


# Types `text` into `label` letter by letter; Z / X shows it all at once.
func _type(label: Label, text: String, char_time := CHAR_TIME, talking := false) -> void:
	label.text = text
	label.visible_characters = 0
	var n := label.get_total_character_count()
	_typing = true
	_skip = false
	var shown := 0
	while shown < n and not _skip:
		shown += 1
		label.visible_characters = shown
		if talking:
			_flowey.frame = int(shown / 3.0) % _flowey.hframes
		await _sleep(char_time)
	label.visible_characters = -1
	_flowey.frame = 0
	_typing = false


func _wait_confirm() -> void:
	_confirm = false
	while not _confirm:
		await get_tree().process_frame


func _set_face(face: String) -> void:
	_face = face
	var f: Array = FACES[face]
	_flowey.texture = load(DIR + f[0])
	_flowey.hframes = f[1]
	_flowey.frame = 0


func _spawn_seeds() -> void:
	var tex: Texture2D = load(DIR + "flowey_pellet.png")
	for i in 5:
		var a := deg_to_rad(lerpf(-160.0, -20.0, i / 4.0))
		var s := Sprite2D.new()
		s.texture = tex
		s.hframes = 2
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(2, 2)
		s.position = FLOWEY_POS + Vector2(cos(a), sin(a)) * 95.0
		s.modulate.a = 0.0
		_root.add_child(s)
		_seeds.append(s)
		var tw := create_tween()
		tw.tween_property(s, "modulate:a", 1.0, 0.3).set_delay(i * 0.08)


func _damage_number(dmg: int) -> void:
	var num := Label.new()
	num.text = str(dmg)
	num.add_theme_color_override("font_color", Color(1, 0.15, 0.15))
	num.add_theme_color_override("font_outline_color", Color.BLACK)
	num.add_theme_constant_override("outline_size", 6)
	if _font:
		num.add_theme_font_override("font", _font)
	num.add_theme_font_size_override("font_size", 34)
	num.position = FLOWEY_POS + Vector2(-10, -150)
	_root.add_child(num)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.size = Vector2(120, 14)
	bar.position = FLOWEY_POS + Vector2(-60, -100)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.5, 0.5, 0.5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.1, 0.85, 0.1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.max_value = FLOWEY_HP
	bar.value = FLOWEY_HP
	_root.add_child(bar)
	var tw := create_tween().set_parallel()
	tw.tween_property(num, "position:y", num.position.y - 24, 0.15).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(num, "position:y", num.position.y, 0.2).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bar, "value", FLOWEY_HP - dmg, 0.5)
	await tw.finished
	await _sleep(0.6)
	num.queue_free()
	bar.queue_free()


# Down into the ground (below GROUND_Y the clip hides him), with a little shiver.
func _burrow(time: float) -> void:
	_bubble.visible = false
	_play("flowey_burrow")
	var home := _flowey.position
	var t := 0.0
	while t < time:
		t += get_process_delta_time()
		var k := clampf(t / time, 0.0, 1.0)
		_flowey.position = home + Vector2(randf_range(-2, 2), k * k * 150.0)
		await get_tree().process_frame
	_flowey.visible = false


func _refresh_menu() -> void:
	for i in 4:
		_buttons[i].frame = 1 if i == _cursor else 0
	_soul_pos = _buttons[_cursor].position + Vector2(-42, 0)


func _set_box(r: Rect2) -> void:
	_box = r
	_box_bg.position = r.position
	_box_bg.size = r.size
	_box_border.position = r.position
	_box_border.size = r.size
	_flavor.position = r.position + Vector2(30, 25)
	_flavor.size = Vector2(r.size.x - 60, r.size.y - 50)


func _hud_label(text: String, pos: Vector2, font_size: int) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	if _font:
		l.add_theme_font_override("font", _font)
	_hud.add_child(l)


func _shake(time: float, power: float) -> void:
	var tw := create_tween()
	var steps := int(time / 0.03)
	for i in steps:
		tw.tween_property(_root, "position", Vector2(randf_range(-power, power), randf_range(-power, power)), 0.03)
	tw.tween_property(_root, "position", Vector2.ZERO, 0.03)


func _freeze_player(on: bool) -> void:
	if not is_instance_valid(_player):
		return
	if "velocity" in _player:
		_player.velocity = Vector2.ZERO
	_player.set_physics_process(not on)


func _sleep(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _play(sound: String) -> void:
	for ext in [".ogg", ".wav", ".mp3"]:
		var path: String = "res://sounds/sfx/" + sound + ext
		if ResourceLoader.exists(path):
			var p := AudioStreamPlayer.new()
			p.stream = load(path)
			add_child(p)
			p.finished.connect(p.queue_free)
			p.play()
			return


# ════════════════════════════════════════
#  INPUT + SOUL
# ════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()       # nothing else reacts while he talks
	if not event.is_pressed() or event.is_echo():
		return
	var z := event.is_action("interact") or event.is_action("ui_accept")
	var x := event.is_action("run") or event.is_action("ui_cancel")
	if _typing and (z or x):
		_skip = true
		return
	if _in_menu:
		if event.is_action("ui_left"):
			_cursor = (_cursor + 3) % 4
			_refresh_menu()
		elif event.is_action("ui_right"):
			_cursor = (_cursor + 1) % 4
			_refresh_menu()
	if z:
		_confirm = true


func _process(delta: float) -> void:
	if _soul_free:
		var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		var was := _soul_pos
		_soul_pos += dir * SOUL_SPEED * delta
		_soul_pos = _soul_pos.clamp(_box.position + Vector2(10, 10), _box.end - Vector2(10, 10))
		_moved += was.distance_to(_soul_pos)
	var jitter := Vector2.ZERO
	if _tremble > 0.0:
		jitter = Vector2(randf_range(-_tremble, _tremble), randf_range(-_tremble, _tremble))
		_soul.modulate.a = 0.45 if randf() < 0.08 * _tremble else 1.0
	_soul.position = _soul_pos + jitter
	for s in _seeds:
		if is_instance_valid(s):
			s.frame = int(Time.get_ticks_msec() / 120.0) % 2


# ════════════════════════════════════════
#  BUILD
# ════════════════════════════════════════
func _build() -> void:
	_root = Control.new()
	_root.size = Vector2(1152, 648)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(1920, 1080)
	bg.position = Vector2(-400, -200)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# Flowey, inside a clip that ends at the ground line (so he can burrow)
	_flowey_clip = Control.new()
	_flowey_clip.clip_contents = true
	_flowey_clip.position = Vector2(FLOWEY_POS.x - 120, 0)
	_flowey_clip.size = Vector2(240, GROUND_Y)
	_flowey_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flowey_clip)
	_flowey = Sprite2D.new()
	_flowey.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flowey.scale = Vector2.ONE * FLOWEY_SCALE
	_flowey.position = Vector2(120, FLOWEY_POS.y)
	_flowey_clip.add_child(_flowey)
	_set_face("nice")

	# speech bubble to his right
	_bubble = PanelContainer.new()
	_bubble.position = FLOWEY_POS + Vector2(80, -130)
	_bubble.custom_minimum_size = Vector2(330, 0)
	_bubble.size = Vector2(330, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color.WHITE
	st.set_corner_radius_all(6)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	_bubble.add_theme_stylebox_override("panel", st)
	_bubble.visible = false
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bubble)
	_bubble_label = Label.new()
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.custom_minimum_size = Vector2(302, 0)
	_bubble_label.add_theme_color_override("font_color", Color.BLACK)
	_bubble_label.add_theme_font_size_override("font_size", 19)
	if _font:
		_bubble_label.add_theme_font_override("font", _font)
	_bubble.add_child(_bubble_label)

	# the box
	_box_bg = ColorRect.new()
	_box_bg.color = Color.BLACK
	_box_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_box_bg)
	_box_border = ReferenceRect.new()
	_box_border.border_color = Color.WHITE
	_box_border.border_width = 4.0
	_box_border.editor_only = false
	_box_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_box_border)
	_flavor = Label.new()
	_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flavor.add_theme_font_size_override("font_size", 24)
	if _font:
		_flavor.add_theme_font_override("font", _font)
	_root.add_child(_flavor)
	_set_box(LESSON_BOX)

	# HUD: name, LV, HP — like in a battle
	var hs: Dictionary = GameManager.world_state.get("human", {})
	var hp := int(hs.get("hp", 20))
	var hp_max := int(hs.get("hp_max", 20))
	_hud = Control.new()
	_hud.visible = false                    # comes up with the buttons, when the SOUL breaks in
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_hud_label("%s   LV %d" % [str(hs.get("name", "Chara")).to_upper(), int(hs.get("lv", 1))],
		Vector2(276, 515), 20)
	_hud_label("HP", Vector2(450, 517), 14)
	var w: float = GameManager.hp_bar_width(hp_max)   # as long as MAX HP, like in a battle
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.7, 0, 0)
	bar_bg.position = Vector2(480, 517)
	bar_bg.size = Vector2(w, 18)
	_hud.add_child(bar_bg)
	var bar_fg := ColorRect.new()
	bar_fg.color = Color(1.0, 0.9, 0.1)
	bar_fg.position = bar_bg.position
	bar_fg.size = Vector2(w * clampf(float(hp) / maxi(1, hp_max), 0.0, 1.0), 18)
	_hud.add_child(bar_fg)
	_hud_label("%d / %d" % [hp, hp_max], Vector2(480 + w + 12, 515), 20)

	# the buttons — hidden until the SOUL calls them
	for i in 4:
		var b := Sprite2D.new()
		b.texture = BUTTON_TEX[i]
		b.vframes = 2
		b.position = Vector2(BUTTON_XS[i], BUTTON_Y)
		b.visible = false
		_root.add_child(b)
		_buttons.append(b)

	# the soul (outside _root: it is there during the flash too)
	_soul = Sprite2D.new()
	_soul.texture = SOUL_TEX
	_soul.hframes = 8
	_soul.frame = 0
	_soul.visible = false
	add_child(_soul)

	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.size = Vector2(1920, 1080)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	move_child(_soul, -1)                   # the soul over the black of the flash
