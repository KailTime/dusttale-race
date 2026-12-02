# breakdown.gd — Sans's breakdown (docs/DIALOGUE_DRAFT.md, section 5).
#
# World makes it; it runs on the PC where Sans is played and waits: when his stress is
# full (GameManager.sans_breakdown_due) and he is free (walking, no battle, no talk),
# the scene plays once:
#   the screen darkens and closes in → "ноги не держат." → the shadows of the monsters
#   HE killed stand up around him, each says something → "я делал это ради них." →
#   "что дальше?" (the text doubles) → the choice, only his words, no names:
#     «Я понесу это сам.»                    → persistence: stress grows slower from now on
#     «Неважно. Главное — остановить его.»   → determination: harder hits, stamina goes faster
#   The player is never told which path it is: it shows in what happens after.
#   → his words for that path, a flash of its colour → "встаём."
# The path is GameManager.sans_path (Sans remembers it through rollbacks).
#
# Sans himself is in the middle of the screen, and his pose follows the scene:
#   "ноги не держат." — holds his head; the shadows — down on his hands;
#   the question and the choice — sitting on the floor; "встаём." — back on his feet.
# Pose pictures: sprites/player/Sans/breakdown/<hold_head|on_hands|sit>.png (one frame,
# feet at the bottom). Until they are drawn, his standing frame is bent to stand in for them.
extends CanvasLayer

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const PURPLE := Color(0.62, 0.3, 1.0)
const RED := Color(1.0, 0.15, 0.15)

const OPEN := ["* ноги не держат."]
const MIDDLE := ["* я делал это ради них.", "* ...правда ведь?"]
const QUESTION := "* что дальше?"
const PERSIST_LINES := ["* это больно. и должно быть больно.", "* я не забуду ни одного. ни одного.", "* но я дойду до конца."]
const DETERMINE_LINES := ["* они всё равно умерли бы.", "* не я, так ;\"!%№... всё равно конец.", "* ...хех. всё просто."]
const CLOSE := ["* . . .", "* встаём."]
const STRESS_AFTER := {"persistence": 35.0, "determination": 50.0}

# The monsters' shadows: overworld picture (frames across) and what each says.
const SHADOWS := {
	"froggit": ["res://sprites/enemies/froggit/overworld/froggit_small.png", 4, "Ква... зачем?"],
	"whimsun": ["res://sprites/enemies/whimsun/overworld/whimsun_world.png", 2, "Ты же обещал, что всё будет хорошо..."],
	"moldsmal": ["res://sprites/enemies/moldsmal/overworld/moldsmal_world.png", 2, "*бульк*... ...?"],
	"loox": ["res://sprites/enemies/loox/overworld/loox_world.png", 2, "Даже ты?.."],
	"vegetoid": ["res://sprites/enemies/vegetoid/overworld/vegetoid_world.png", 2, "Я же предлагал тебе морковку..."],
	"migosp": ["res://sprites/enemies/migosp/overworld/migosp_world.png", 2, "Мы же никому не мешали..."],
	"napstablook": ["res://sprites/enemies/napstablook/overworld/napsta_lying.png", 1, "...я ведь просто лежал."],
}
const ANY_SHADOW := "Мы тебя знали, Санс."
const MAX_SHADOWS := 6

const POSE_DIR := "res://sprites/player/Sans/breakdown/"
const SANS_POS := Vector2(576, 250)      # his feet, on screen
const SANS_SCALE := 3.0

var _running := false
var _font: Font
var _root: Control
var _bars: Array[ColorRect] = []
var _text: Label
var _ghost: Label
var _shake := 0.0
var _confirm := false
var _choice := -1
var _cursor := 0
var _opts: Array[Label] = []
var _soul: Control
var _sans_spr: Sprite2D
var _stand_tex: Texture2D
var _pose := ""
var _pose_tw: Tween


func _init() -> void:
	layer = 97


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)


func _process(_delta: float) -> void:
	if _running:
		if _shake > 0.0 and is_instance_valid(_text):
			_text.position = Vector2(0, 300) + Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
		if is_instance_valid(_sans_spr) and _pose == "hold_head":
			_sans_spr.offset.x = _base_offset_x() + randf_range(-1.0, 1.0) * 0.6   # trembling
		return
	if not GameManager.sans_breakdown_due():
		return
	var sans := _sans()
	if sans == null or not sans.is_physics_processing() or get_tree().get_first_node_in_group("battle_core") != null:
		return
	if GameManager._pvp_online() and not ("is_controlled" in sans and sans.is_controlled):
		return
	_run(sans)


func _sans() -> Node2D:
	var w = get_tree().root.get_node_or_null("World")
	return w.sans_node if w else null


func _run(sans: Node2D) -> void:
	_running = true
	sans.set_physics_process(false)
	if "velocity" in sans:
		sans.velocity = Vector2.ZERO
	_build()
	_add_sans(sans)
	# darkness, the edges close in
	var tw := create_tween().set_parallel()
	tw.tween_property(_root.get_child(0), "color:a", 0.88, 1.2)
	tw.tween_property(_bars[0], "size:y", 90.0, 1.4)
	tw.tween_property(_bars[1], "position:y", 648.0 - 90.0, 1.4)
	tw.tween_property(_bars[2], "size:x", 140.0, 1.4)
	tw.tween_property(_bars[3], "position:x", 1152.0 - 140.0, 1.4)
	tw.tween_property(_sans_spr, "modulate:a", 1.0, 1.2)
	await tw.finished
	_shake = 1.0
	_set_pose("hold_head")
	await _lines(OPEN)
	_set_pose("on_hands")
	await _shadows()
	await _lines(MIDDLE)
	# the question, doubled
	_set_pose("sit")
	_shake = 2.5
	_ghost.visible = true
	_ghost.text = QUESTION
	await _lines([QUESTION])
	_ghost.visible = false
	_shake = 1.0
	var path := await _choose()
	_text.text = ""
	await _flash(PURPLE if path == "persistence" else RED)
	await _lines(PERSIST_LINES if path == "persistence" else DETERMINE_LINES)
	GameManager.set_sans_path(path)
	var s: Dictionary = GameManager.world_state["sans"]
	s["stress"] = minf(float(s.get("stress", 0.0)), STRESS_AFTER[path])
	GameManager.state_changed.emit()
	_shake = 0.0
	await _lines([CLOSE[0]])
	_set_pose("")                                  # gets up
	await _lines(CLOSE.slice(1))
	var out := create_tween().set_parallel()
	out.tween_property(_root, "modulate:a", 0.0, 1.0)
	await out.finished
	sans.set_physics_process(true)
	_flash_sans(sans, PURPLE if path == "persistence" else RED)
	queue_free()


# The monsters Sans killed (one shadow per kind he killed, up to MAX_SHADOWS).
func _killed_kinds() -> Array:
	var kinds := []
	for id in GameManager.world_state.get("monsters", {}):
		var m: Dictionary = GameManager.world_state["monsters"][id]
		if m.get("killer", "") != "sans":
			continue
		var kind: String = String(id).get_file().to_lower()
		for k in SHADOWS:
			if kind.contains(k) and not kinds.has(k):
				kinds.append(k)
	if kinds.is_empty():
		kinds.append("froggit")                    # the first one is always with him
	return kinds.slice(0, MAX_SHADOWS)


func _shadows() -> void:
	var kinds := _killed_kinds()
	var n := kinds.size()
	for i in n:
		var info: Array = SHADOWS[kinds[i]]
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2
		var pos := Vector2(576.0 + side * (200.0 + row * 110.0), 170.0 - row * 50.0)
		var spr := Sprite2D.new()
		spr.texture = load(info[0])
		spr.hframes = info[1]
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(3.5, 3.5)
		spr.position = pos
		spr.modulate = Color(0, 0, 0, 0)
		_root.add_child(spr)
		var voice := _label(info[2], 16, Color(0.75, 0.75, 0.85))
		voice.position = pos + Vector2(-110, 42)
		voice.size = Vector2(220, 40)
		voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		voice.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(spr, "modulate", Color(0.22, 0.18, 0.3, 0.95), 0.8)
		tw.tween_property(voice, "modulate:a", 1.0, 0.8)
		var sway := spr.create_tween().set_loops()
		sway.tween_property(spr, "position:y", pos.y - 4, 0.9)
		sway.tween_property(spr, "position:y", pos.y + 2, 0.9)
		await get_tree().create_timer(1.1).timeout
	await get_tree().create_timer(0.8).timeout


func _choose() -> String:
	for o in _opts:
		o.visible = true
	_soul.visible = true
	_cursor = 0
	_choice = -1
	_refresh_choice()
	while _choice < 0:
		await get_tree().process_frame
	for o in _opts:
		o.visible = false
	_soul.visible = false
	return "persistence" if _choice == 0 else "determination"


func _refresh_choice() -> void:
	for i in _opts.size():
		_opts[i].modulate = Color(1, 1, 1, 1.0 if i == _cursor else 0.45)
	_soul.position = _opts[_cursor].position + Vector2(-28, 8)


func _flash(c: Color) -> void:
	var f := ColorRect.new()
	f.color = Color(c, 0.0)
	f.size = Vector2(1152, 648)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 0.55, 0.12)
	tw.tween_property(f, "color:a", 0.0, 0.7)
	await tw.finished
	f.queue_free()


# The glint stays a moment on Sans himself back in the room.
func _flash_sans(sans: Node2D, c: Color) -> void:
	var tw := sans.create_tween()
	tw.tween_property(sans, "modulate", c.lightened(0.3), 0.15)
	tw.tween_property(sans, "modulate", Color.WHITE, 0.9)


func _lines(lines: Array) -> void:
	for line in lines:
		_text.text = line
		_confirm = false
		while not _confirm:
			await get_tree().process_frame


func _input(event: InputEvent) -> void:
	if not _running or not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	if is_instance_valid(_soul) and _soul.visible:
		if event.is_action("ui_left") or event.keycode in [KEY_LEFT, KEY_A]:
			_cursor = 0
			_refresh_choice()
		elif event.is_action("ui_right") or event.keycode in [KEY_RIGHT, KEY_D]:
			_cursor = 1
			_refresh_choice()
		elif event.is_action("interact") or event.keycode == KEY_Z:
			_choice = _cursor
		return
	if event.is_action("interact") or event.keycode == KEY_Z:
		_confirm = true


func _build() -> void:
	_root = Control.new()
	_root.size = Vector2(1152, 648)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0)
	dark.size = Vector2(1152, 648)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dark)
	for r in [Rect2(0, 0, 1152, 0), Rect2(0, 648, 1152, 90), Rect2(0, 0, 0, 648), Rect2(1152, 0, 140, 648)]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = r.position
		bar.size = r.size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(bar)
		_bars.append(bar)
	_ghost = _label("", 28, Color(1, 0.2, 0.2, 0.55))
	_ghost.position = Vector2(5, 297)
	_ghost.visible = false
	_text = _label("", 28, Color.WHITE)
	_text.position = Vector2(0, 300)
	_opts.append(_label("«Я понесу это сам.»", 22, Color.WHITE))
	_opts.append(_label("«Неважно. Главное — остановить его.»", 22, Color.WHITE))
	_opts[0].position = Vector2(190, 430)
	_opts[1].position = Vector2(560, 430)
	for o in _opts:
		o.size = Vector2(400, 60)
		o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		o.visible = false
	_soul = SoulCursor.make("sans", 18)
	_soul.visible = false
	_root.add_child(_soul)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.size = Vector2(1152, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font:
		l.add_theme_font_override("font", _font)
	_root.add_child(l)
	return l


# ── Sans in the middle ──
func _add_sans(sans: Node2D) -> void:
	var anim = sans.get("anim")
	if anim is AnimatedSprite2D and anim.sprite_frames and anim.sprite_frames.has_animation("SansWalkDown"):
		_stand_tex = anim.sprite_frames.get_frame_texture("SansWalkDown", 0)
	_sans_spr = Sprite2D.new()
	_sans_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sans_spr.centered = true
	_sans_spr.scale = Vector2(SANS_SCALE, SANS_SCALE)
	_sans_spr.position = SANS_POS
	_sans_spr.modulate.a = 0.0
	_root.add_child(_sans_spr)
	_set_pose("")


func _base_offset_x() -> float:
	return 0.0


# "" = standing. A picture from POSE_DIR if there is one; if not, the standing frame bent:
#   hold_head — hunched a little, trembling; on_hands — low and leaning forward;
#   sit — squashed down to the floor.
func _set_pose(pose: String) -> void:
	_pose = pose
	if not is_instance_valid(_sans_spr):
		return
	if _pose_tw and _pose_tw.is_valid():
		_pose_tw.kill()
	var path := POSE_DIR + pose + ".png"
	var drawn := pose != "" and ResourceLoader.exists(path)
	var tex: Texture2D = load(path) if drawn else _stand_tex
	_sans_spr.texture = tex
	_sans_spr.offset = Vector2(0, -(tex.get_height() / 2.0) if tex else 0.0)   # feet on SANS_POS
	var sc := Vector2(SANS_SCALE, SANS_SCALE)
	var rot := 0.0
	if not drawn:
		match pose:
			"hold_head":
				sc = Vector2(SANS_SCALE * 1.04, SANS_SCALE * 0.94)
			"on_hands":
				sc = Vector2(SANS_SCALE * 1.12, SANS_SCALE * 0.68)
				rot = 0.12
			"sit":
				sc = Vector2(SANS_SCALE * 1.15, SANS_SCALE * 0.6)
	_pose_tw = create_tween().set_parallel()
	_pose_tw.tween_property(_sans_spr, "scale", sc, 0.35).set_trans(Tween.TRANS_QUAD)
	_pose_tw.tween_property(_sans_spr, "rotation", rot, 0.35)
	if pose == "":
		_sans_spr.offset.x = 0.0
