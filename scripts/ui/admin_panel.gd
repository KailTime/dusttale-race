extends CanvasLayer
# Admin panel (Shift+P): who you play, and test battles.

const MONSTERS := ["froggit", "whimsun", "moldsmal", "loox", "vegetoid", "migosp"]
const BATTLE_SCENE := "res://scenes/battle/BattleCore.tscn"

@onready var panel = $Panel


# A stand-in for a monster in the world, so a test battle has someone to fight.
class TestFoe extends Node2D:
	var enemy_resource: EnemyData
	var is_in_battle := false


func _ready() -> void:
	panel.visible = false

	var btn_human = $Panel/VBoxContainer/HBoxContainer/BtnHuman
	var btn_sans = $Panel/VBoxContainer/HBoxContainer/BtnSans

	btn_human.pressed.connect(_on_btn_human)
	btn_sans.pressed.connect(_on_btn_sans)

	var box: VBoxContainer = $Panel/VBoxContainer
	var title := Label.new()
	title.text = "— тестовые бои —"
	box.add_child(title)
	for row in [["Монстр → Человек", "human", 1], ["Монстр → Санс", "sans", 1],
			["2–3 монстра → Человек", "human", -1], ["2–3 монстра → Санс", "sans", -1]]:
		var b := Button.new()
		b.text = row[0]
		b.pressed.connect(_test_battle.bind(row[1], row[2]))
		box.add_child(b)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P and Input.is_key_pressed(KEY_SHIFT):
			panel.visible = !panel.visible
			get_viewport().set_input_as_handled()


func _on_btn_human() -> void:
	if GameManager.controlled_player != GameManager.PlayerType.HUMAN:
		GameManager.switch_controlled_player()


func _on_btn_sans() -> void:
	if GameManager.controlled_player != GameManager.PlayerType.SANS:
		GameManager.switch_controlled_player()


# count: 1, or -1 = 2 or 3. Random monsters of the Ruins against that player.
func _test_battle(key: String, count: int) -> void:
	var world = get_tree().root.get_node_or_null("World")
	if world == null:
		return
	var player: Node2D = world.human_node if key == "human" else world.sans_node
	if player == null:
		return
	if key == "human":
		_on_btn_human()
	else:
		_on_btn_sans()
	panel.visible = false
	if count < 0:
		count = randi_range(2, 3)
	var pool: Array = MONSTERS.duplicate()
	pool.shuffle()
	var foes: Array = []
	for i in count:
		var f := TestFoe.new()
		f.enemy_resource = load("res://enemies/%s.tres" % pool[i % pool.size()])
		world.add_child(f)
		f.global_position = player.global_position + Vector2(30 * (i + 1), -20)
		foes.append(f)
	BattleTransition.start_encounter(player, foes[0], foes[0].enemy_resource, BATTLE_SCENE, "", foes.slice(1))
