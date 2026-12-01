# phone_froggit.gd — the Froggit outside Toriel's house, keeping her phone. Sans's first fight.
#
# Sans walks up → its lines → the battle starts at once (no "Атаковать / Уйти").
# In that battle MERCY turns into a forced overdrive, and after it the story goes on in
# scripts/story/sans_intro.gd (Sans takes the phone and calls Toriel).
# The Human meets it as an ordinary Froggit.
extends FroggitNPC

const SANS_INTRO := preload("res://scripts/story/sans_intro.gd")

@export_multiline var meet_text := "* Фроггит: Ква! Ты кто?.. Ториэль просила присмотреть за домом.\n* Фроггит: Она дала мне телефон. На всякий случай.\n* Санс: . . ."


func _ready() -> void:
	super._ready()
	hunts_human = false          # it waits by the house for Sans


func _show_step_0() -> void:
	if is_instance_valid(choice_container):
		choice_container.visible = false
	dialog_label.text = meet_text if current_interactor_key == "sans" else enemy_resource.sans_meet_text


# Z after the lines: no choice for Sans — the fight starts.
func _show_step_1() -> void:
	if current_interactor_key == "sans":
		_trigger_battle(player_nearby)
	else:
		super._show_step_1()


func on_battle_started(battle: Node, player: Node) -> void:
	if not player.is_in_group("sans"):
		return
	var intro = SANS_INTRO.new()
	player.get_tree().root.add_child(intro)
	intro.attach(battle, player, self)
