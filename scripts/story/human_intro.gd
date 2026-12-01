# human_intro.gd — the Human's start: Toriel finds him after Flowey and leads him on.
#
# World makes it (until the call has happened); it runs on the PC where the Human is played.
#   Room_02  Flowey ran away → Toriel comes: who she is, "follow me".
#   Room_03  Z to look at things, X to run.
#   Room_04  C — the menu, M — the map.
#   Room_05  spikes and the switch on the wall: she waits until it is pressed.
#   Room_06  the Dummy. After the fight (talked / destroyed) the Human is ready
#            (GameManager.intro "human_ready"); Toriel stands in the way north and waits.
#   The call (Sans dialled and the Human is ready) → Toriel on the phone → she leaves.
#            From then on the doors out of the start area are open: the race begins.
# Toriel is a figure placed into the Human's room by this script (not a room node).
# All lines are below.
extends Node

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const TEX_DOWN := preload("res://sprites/npc/toriel/toriel_down.png")
const TEX_UP := preload("res://sprites/npc/toriel/toriel_up.png")
const TEX_PHONE := preload("res://sprites/npc/toriel/toriel_phone.png")
const WALK_SPEED := 70.0

const MEET := [
	"* Ториэль: Что это был за шум?..",
	"* Ториэль: Ох! Дитя... Ты не ушибся? Ты упал с самого верха?",
	"* Ториэль: Не бойся. Я Ториэль, хранительница Руин. Я каждый день прихожу сюда проверить, не упал ли кто.",
	"* Ториэль: Пойдём. Я проведу тебя через катакомбы.",
]
const R3 := [
	"* Ториэль: Это Руины. Здесь всё устроено... по-своему.",
	"* Ториэль: Если что-то покажется интересным — подойди и нажми Z, чтобы осмотреть.",
	"* Ториэль: А если торопишься — держи X. Только не беги сломя голову.",
]
const R4 := [
	"* Ториэль: Устал? Нажми C — там твои вещи и то, как ты себя чувствуешь.",
	"* Ториэль: А на M — карта Руин. С ней не заблудишься.",
]
const R5 := [
	"* Ториэль: Шипы. Монстры в Руинах обожают головоломки.",
	"* Ториэль: Видишь рычаг на стене? Подойди к нему и нажми Z.",
]
const R5_DONE := ["* Ториэль: Превосходно! Ты всё схватываешь на лету."]
const R6 := [
	"* Ториэль: Иногда монстры будут нападать на тебя. Тогда начнётся бой.",
	"* Ториэль: Не бойся. Попробуй на этом манекене — подойди к нему.",
]
const DUMMY_SPARED := ["* Ториэль: Чудесно! Ты поговорил с ним, и всё обошлось. Так и надо."]
const DUMMY_KILLED := ["* Ториэль: ...Ох. Что ж. Можно и так."]
const DUMMY_FLED := ["* Ториэль: Убежать — тоже выход. Но попробуй ещё раз, хорошо?"]
const WAIT := ["* Ториэль: Подожди немного, дитя. Отдохни."]
const PHONE := [
	"* (у Ториэль звонит телефон.)",
	"* Ториэль: Алло?",
	"* Ториэль: ...Фроггит? Это ты?",
	"* . . .",
	"* Ториэль: Фроггит, что-то случилось? Я сейчас приду.",
]
const LEAVE := [
	"* Ториэль: Дитя, мне нужно срочно вернуться домой.",
	"* Ториэль: Подожди меня здесь, хорошо? Никуда не уходи.",
]

# Where she stands in each room (room-local), and the room's way on that she walks off through.
const SPOT := {
	"Room_02": Vector2(146, 150), "Room_03": Vector2(143, 330), "Room_04": Vector2(111, 110),
	"Room_05": Vector2(540, 120), "Room_06": Vector2(150, 140),
}
const LEAVE_TO := {
	"Room_02": Vector2(146, 70), "Room_03": Vector2(143, 90), "Room_04": Vector2(111, 20),
	"Room_05": Vector2(690, 152),
}
const ROOM6_BLOCK := Vector2(190, 58)        # in the passage north (behind the Dummy): nobody passes her
const ROOM6_GONE := Vector2(190, 4)

enum Step { FLOWEY, MEET, R3, R4, R5, R6, DUMMY, READY, PHONE, DONE }
var step := Step.FLOWEY
var _busy := false
var _toriel: Node2D
var _sprite: Sprite2D
var _box: Panel
var _label: Label
var _confirm := false
var _dummy_outcome := ""


func _ready() -> void:
	_build_box()


func _world() -> Node:
	return get_tree().root.get_node_or_null("World")


func _human() -> Node2D:
	var w = _world()
	return w.human_node if w else null


func _room() -> String:
	return GameManager.world_state["human"]["room"]


# ── the steps ──
func _process(_delta: float) -> void:
	if _busy:
		return
	var h := _human()
	if h == null or ("is_controlled" in h and not h.is_controlled and GameManager._pvp_online()):
		return
	if not h.is_physics_processing():
		return                        # in a talk / a battle / Flowey's lesson
	match step:
		Step.FLOWEY:
			if GameManager.flowey_choice != "" and _room() == "Room_02":
				_run(_meet)
		Step.R3:
			if _room() == "Room_03":
				_run(_lesson.bind("Room_03", R3, Step.R4))
		Step.R4:
			if _room() == "Room_04":
				_run(_lesson.bind("Room_04", R4, Step.R5))
		Step.R5:
			if _room() == "Room_05":
				_run(_switch_room)
		Step.R6:
			if _room() == "Room_06":
				_run(_dummy_room)
		Step.READY:
			if GameManager.intro["call_done"] and _room() == "Room_06" and not _sans_on_phone():
				_run(_phone)
	if step in [Step.R3, Step.R4, Step.R5, Step.R6, Step.DUMMY, Step.READY]:
		_keep_toriel_in_room()


# "Skip the tutorial": the Human stands in Room_06 after the Dummy (already dust),
# Flowey has gone, Toriel waits in the way north for the call like after the real lesson.
# The Dummy is not counted as a kill.
const DUMMY_ID := "Room_06/Objects/DummyNPC"

func skip() -> void:
	_busy = true
	var w = _world()
	var h := _human()
	if GameManager.flowey_choice == "":
		GameManager.set_flowey_choice("skipped")
	GameManager.kill_monster(DUMMY_ID, "human")
	if w and h:
		w.transition_room(h, "human", "Room_06", "SpawnFromRoom05")
	GameManager.intro_set("human_ready", true)
	step = Step.READY
	await get_tree().create_timer(0.6).timeout
	_place("Room_06", ROOM6_BLOCK)
	_busy = false


# One PC plays both: let Sans's side of the call finish first (online it is not on this PC).
func _sans_on_phone() -> bool:
	for c in get_tree().root.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("sans_intro.gd"):
			return true
	return false


func _run(f: Callable) -> void:
	_busy = true
	await f.call()
	_busy = false


func _meet() -> void:
	_place("Room_02", Vector2(146, 90))
	await _walk_to(SPOT["Room_02"])
	await _lines(MEET)
	await _walk_to(LEAVE_TO["Room_02"], true)
	_remove_toriel()
	step = Step.R3


func _lesson(room: String, lines: Array, next: Step) -> void:
	_place(room, SPOT[room])
	await get_tree().create_timer(0.3).timeout
	await _lines(lines)
	await _walk_to(LEAVE_TO[room], true)
	_remove_toriel()
	step = next


func _switch_room() -> void:
	_place("Room_05", SPOT["Room_05"])
	await get_tree().create_timer(0.3).timeout
	if GameManager.is_trap_raised("Room_05/exit", true):
		await _lines(R5)
		while GameManager.is_trap_raised("Room_05/exit", true):
			await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
		await _lines(R5_DONE)
	await _walk_to(LEAVE_TO["Room_05"], true)
	_remove_toriel()
	step = Step.R6


func _dummy_room() -> void:
	_place("Room_06", SPOT["Room_06"])
	await get_tree().create_timer(0.3).timeout
	await _lines(R6)
	step = Step.DUMMY
	while true:
		_dummy_outcome = ""
		await _wait_dummy_fight()
		while not _human().is_physics_processing():
			await get_tree().process_frame             # back in the room
		await get_tree().create_timer(0.5).timeout
		match _dummy_outcome:
			"win":
				await _lines(DUMMY_KILLED)
				break
			"spare":
				await _lines(DUMMY_SPARED)
				break
			_:
				await _lines(DUMMY_FLED)
	GameManager.intro_set("human_ready", true)
	await _walk_to(ROOM6_BLOCK)
	step = Step.READY
	if not GameManager.intro["call_done"]:
		await _lines(WAIT)


func _wait_dummy_fight() -> void:
	var w = _world()
	var dummy = w.room_container.get_node_or_null("Room_06/Objects/DummyNPC") if w else null
	if dummy == null or GameManager.is_monster_dead(DUMMY_ID):
		_dummy_outcome = "win"            # already torn
		return
	while is_instance_valid(dummy) and not dummy.is_in_battle:
		await get_tree().process_frame
	var battle: Node = null
	while battle == null:
		battle = get_tree().get_first_node_in_group("battle_core")
		await get_tree().process_frame
	var outcome: Array = [""]
	battle.battle_finished.connect(func(o: String): outcome[0] = o, CONNECT_ONE_SHOT)
	while is_instance_valid(battle):
		await get_tree().process_frame
	_dummy_outcome = outcome[0]


func _phone() -> void:
	_keep_toriel_in_room()
	_sprite.texture = TEX_PHONE
	_sprite.hframes = 5
	for f in 5:
		_sprite.frame = f
		await get_tree().create_timer(0.08).timeout
	await _lines(PHONE)
	_sprite.texture = TEX_DOWN
	_sprite.hframes = 4
	_sprite.frame = 0
	await _lines(LEAVE)
	await _walk_to(ROOM6_GONE, true)
	_remove_toriel()
	step = Step.DONE
	queue_free()


# ── Toriel ──
func _place(room: String, pos: Vector2) -> void:
	_remove_toriel()
	var w = _world()
	var room_node = w.room_container.get_node_or_null(room) if w else null
	if room_node == null:
		return
	_toriel = Node2D.new()
	_toriel.name = "TorielGuide"
	_sprite = Sprite2D.new()
	_sprite.texture = TEX_DOWN
	_sprite.hframes = 4
	_sprite.position = Vector2(0, -29)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toriel.add_child(_sprite)
	var body := StaticBody2D.new()            # she is solid: you walk around her, not through
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(26, 12)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	body.add_child(shape)
	_toriel.add_child(body)
	var parent: Node = room_node.get_node_or_null("Objects")
	(parent if parent else room_node).add_child(_toriel)
	_toriel.position = pos
	_toriel.set_meta("room", room)


# Rooms can be reloaded (going back and forth): put her back where she was.
func _keep_toriel_in_room() -> void:
	if is_instance_valid(_toriel) and _toriel.is_inside_tree():
		return
	var spot: Vector2 = ROOM6_BLOCK if step in [Step.READY, Step.PHONE] else SPOT.get(_room(), Vector2.ZERO)
	if step in [Step.DUMMY, Step.READY] and _room() == "Room_06":
		_place("Room_06", spot)


func _remove_toriel() -> void:
	if is_instance_valid(_toriel):
		_toriel.queue_free()
	_toriel = null


func _walk_to(target: Vector2, fade_out := false) -> void:
	if not is_instance_valid(_toriel):
		return
	var up := target.y < _toriel.position.y - 4
	_sprite.texture = TEX_UP if up else TEX_DOWN
	var dist := _toriel.position.distance_to(target)
	var t := 0.0
	var time := dist / WALK_SPEED
	var from := _toriel.position
	while t < time and is_instance_valid(_toriel):
		t += get_process_delta_time()
		_toriel.position = from.lerp(target, clampf(t / time, 0.0, 1.0))
		_sprite.frame = int(t * 6.0) % 4
		if fade_out:
			_toriel.modulate.a = clampf(1.0 - (t / time - 0.6) / 0.4, 0.0, 1.0)
		await get_tree().process_frame
	if is_instance_valid(_toriel):
		_sprite.texture = TEX_DOWN
		_sprite.frame = 0


# ── the text box ──
func _lines(lines: Array) -> void:
	var h := _human()
	_freeze(h, true)
	_box.visible = true
	for line in lines:
		_label.text = line
		_confirm = false
		while not _confirm:
			await get_tree().process_frame
	_box.visible = false
	_freeze(h, false)


func _unhandled_input(event: InputEvent) -> void:
	if _box.visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_confirm = true


func _freeze(h: Node2D, on: bool) -> void:
	if not is_instance_valid(h):
		return
	if "velocity" in h:
		h.velocity = Vector2.ZERO
	h.set_physics_process(not on)


func _build_box() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_box = Panel.new()
	_box.position = Vector2(200, 440)
	_box.size = Vector2(752, 170)
	_box.visible = false
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(4)
	_box.add_theme_stylebox_override("panel", style)
	layer.add_child(_box)
	_label = Label.new()
	_label.position = Vector2(24, 18)
	_label.size = Vector2(704, 134)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	if ResourceLoader.exists(FONT_PATH):
		_label.add_theme_font_override("font", load(FONT_PATH))
	_box.add_child(_label)
