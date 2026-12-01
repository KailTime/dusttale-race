# sans_intro.gd — Sans's start: the fight with the Froggit by Toriel's house, then the call.
#
# Made by phone_froggit.gd when that battle starts; lives in the root, frees itself.
#   1. In the battle: his thoughts at the screen edges (SansThoughts), turn by turn.
#      MERCY → the battle forces an overdrive (battle_core.forced_kill_on_mercy).
#   2. After the win: a sigh (if MERCY was forced), LV 2 at least — Sans has no LV 1 pacifist,
#      his "pacifist" is staying at LV 2. He takes the phone and calls Toriel.
#   3. The call goes through only when the Human is ready too (GameManager.intro):
#      until then — beeps. Then Toriel answers, Sans hangs up: the open game begins.
# All texts are below.
extends Node

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const MAIN_MENU := 0                     # BattleCore.BattlePhase.MAIN_MENU
const FROGGIT_ID := "Room_42/Objects/PhoneFroggit"

# Thoughts on Sans's turns: [turn 1 lines], [turn 2 lines], then one random line per turn.
const TURN_THOUGHTS := [
	["НАДО атаковать.", "надо сделать только первый шаг."],
	["давай.", "это просто фроггит."],
]
const LATER_THOUGHTS := ["бей.", "не думай.", "первый шаг.", "если не я — то он.", "...ну же."]
const MERCY_THOUGHTS := ["нет.", "НЕТ.", "...руки сами."]

const AFTER_FORCED := ["* . . .", "* *вздох*", "* хе-хе... просто надо было..."]
const AFTER_FIGHT := ["* . . .", "* вот. первый шаг."]
const PHONE := [
	"* (в пыли лежит телефон.)",
	"* (санс поднимает его.)",
	"* (в контактах один номер: «Ториэль».)",
	"* (санс нажимает вызов.)",
]
const BEEPS := "* гудки"
const CALL := [
	"* Ториэль: Алло?",
	"* Ториэль: ...Фроггит? Это ты?",
	"* . . .",
	"* Ториэль: Фроггит, что-то случилось? Я сейчас приду.",
	"* (санс сбрасывает.)",
]
const AFTER_CALL_THOUGHTS := ["она идёт сюда.", "хорошо."]

var _battle: Node
var _player: Node2D
var _turn := 0
var _last_phase := -1
var _forced := false
var _box: Panel
var _label: Label
var _confirm := false


func attach(battle: Node, player: Node2D, _froggit: Node) -> void:
	_battle = battle
	_player = player
	battle.forced_kill_on_mercy = true
	battle.mercy_overridden.connect(_on_mercy_overridden)
	battle.battle_finished.connect(_on_battle_finished)


func _ready() -> void:
	_build_box()


# ── in the battle ──
func _process(_delta: float) -> void:
	if not is_instance_valid(_battle):
		return
	var phase: int = _battle.current_phase
	if phase == MAIN_MENU and _last_phase != MAIN_MENU:
		_on_sans_turn()
	_last_phase = phase


func _on_sans_turn() -> void:
	var lines: Array = TURN_THOUGHTS[_turn] if _turn < TURN_THOUGHTS.size() else [LATER_THOUGHTS.pick_random()]
	_turn += 1
	for i in lines.size():
		get_tree().create_timer(0.3 + i * 1.3).timeout.connect(SansThoughts.say.bind(lines[i]))


func _on_mercy_overridden() -> void:
	_forced = true
	for i in MERCY_THOUGHTS.size():
		get_tree().create_timer(i * 0.5).timeout.connect(SansThoughts.say.bind(MERCY_THOUGHTS[i], 2.0))


func _on_battle_finished(outcome: String) -> void:
	_battle = null
	if outcome != "win":
		queue_free()             # Sans fell: the Froggit is still there, it starts over
		return
	await get_tree().create_timer(0.6).timeout    # back in the room
	await _after_battle()
	queue_free()


# ── after the battle ──
func _after_battle() -> void:
	_freeze(true)
	await _lines(AFTER_FORCED if _forced else AFTER_FIGHT)
	_at_least_lv2()
	await _lines(PHONE)
	GameManager.add_item("sans", "toriel_phone")
	await _call()


# "Skip the tutorial": Sans is in the yard, the Froggit is already dust, the phone is in
# his hand — straight to the call (it still waits for the Human).
func skip_to_call(player: Node2D) -> void:
	_player = player
	var world = get_tree().root.get_node_or_null("World")
	GameManager.kill_monster(FROGGIT_ID, "sans")
	GameManager.record_kill("sans")
	_at_least_lv2()
	if not "toriel_phone" in GameManager.world_state["sans"]["inventory"]:
		GameManager.add_item("sans", "toriel_phone")
	if world:
		world.transition_room(player, "sans", "Room_42", "SpawnFromRoom44")
	await get_tree().create_timer(0.8).timeout
	_freeze(true)
	await _call()
	queue_free()


func _call() -> void:
	GameManager.intro_set("sans_ready", true)
	# beeps until the Human is ready too
	_box.visible = true
	var dots := 0
	while not GameManager.intro_call_can_connect():
		_label.text = BEEPS + ".".repeat(dots % 4)
		dots += 1
		await get_tree().create_timer(0.5).timeout
	GameManager.intro_set("call_done", true)
	await _lines(CALL)
	_box.visible = false
	_freeze(false)
	for i in AFTER_CALL_THOUGHTS.size():
		get_tree().create_timer(0.4 + i * 1.4).timeout.connect(SansThoughts.say.bind(AFTER_CALL_THOUGHTS[i]))


# Sans has no LV 1 after this fight: if the Froggit's EXP was not enough, top it up.
func _at_least_lv2() -> void:
	var s: Dictionary = GameManager.world_state["sans"]
	if int(s["lv"]) < 2:
		GameManager.add_exp("sans", GameManager.EXP_THRESHOLDS[1] - int(s["exp"]))


func _lines(lines: Array) -> void:
	_box.visible = true
	for line in lines:
		_label.text = line
		_confirm = false
		while not _confirm:
			await get_tree().process_frame
	_box.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _box.visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_confirm = true


func _freeze(on: bool) -> void:
	if not is_instance_valid(_player):
		return
	if "velocity" in _player:
		_player.velocity = Vector2.ZERO
	_player.set_physics_process(not on)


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
