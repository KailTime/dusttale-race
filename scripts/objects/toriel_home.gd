# toriel_home.gd — Toriel in front of her house (Room_42), after the call.
#
# She is there when GameManager.toriel_state is "home" (TORIEL_WALK_HOME seconds after
# the call). Anyone who walks up hears her and chooses: fight her or walk away.
# Fighting her = giving up the Ruins: whatever the end of the fight (she falls / the Human
# spares her), that player may leave — down the basement, through the door, out of the
# last room (Room_51) to Snowdin (exit_snowdin.gd).
# Sans cannot spare her (MERCY → forced overdrive, like with the Froggit).
extends FroggitNPC

# The Human: by how many he killed (TorielMonster.human_tier).
const HUMAN_TEXT := {
	"pacifist": "* Ториэль стоит у двери дома.\n* Ториэль: Дитя... Я же просила тебя подождать.",
	"neutral": "* Ториэль стоит у двери дома.\n* Ториэль: Дитя... Я видела пыль в коридорах.\n* Ториэль: Тебе было страшно. Я знаю. Я не сержусь.",
	"monster": "* Ториэль стоит у двери дома.\n* Ториэль: ...В Руинах так тихо.\n* Ториэль: Я весь день боялась нового монстра. Следила за ним, ждала его звонка...\n* Ториэль: А настоящее чудовище упало сверху. И я привела его домой.",
}
const HUMAN_EXTRA := "\n* (Бой с ней — это уход из Руин. Назад дороги не будет.)"
const SANS_EXTRA := "\n* (Бой с ней — это уход из Руин. Назад дороги не будет.)"
const ASK := "* Начать бой?"


func _ready() -> void:
	super._ready()
	hunts_human = false
	_sprite = null                         # she stands still (no idle steps)
	GameManager.toriel_changed.connect(_refresh)
	_refresh()


# Not one of the Ruins monsters to count (the save point's "monsters left").
func is_story_npc() -> bool:
	return true


func _refresh() -> void:
	var here := GameManager.toriel_state == "home"
	visible = here
	set_deferred("monitoring", here)
	var solid := get_node_or_null("SolidBody/CollisionShape2D")
	if solid:
		solid.set_deferred("disabled", not here)


func _on_body_entered(body: Node) -> void:
	if is_in_battle or interaction_cooldown > 0.0 or GameManager.toriel_state != "home":
		return
	if not body.is_in_group("players") or ("is_controlled" in body and not body.is_controlled):
		return
	player_nearby = body
	_start_sans_dialogue(body)             # (the talk with a choice — for both players here)


func _show_step_0() -> void:
	if is_instance_valid(choice_container):
		choice_container.visible = false
	dialog_label.text = (enemy_resource.sans_meet_text + SANS_EXTRA) if current_interactor_key == "sans" \
			else HUMAN_TEXT[TorielMonster.human_tier()] + HUMAN_EXTRA


func _show_step_1() -> void:
	super._show_step_1()
	dialog_label.text = ASK


func on_battle_started(battle: Node, player: Node) -> void:
	var key := "sans" if player.is_in_group("sans") else "human"
	if key == "sans":
		battle.forced_kill_on_mercy = true
	battle.battle_finished.connect(_after_battle.bind(key), CONNECT_ONE_SHOT)


func _after_battle(outcome: String, key: String) -> void:
	if outcome == "win":
		GameManager.set_toriel_state("dead")
		GameManager.set_left_ruins(key)
	elif outcome == "spare":
		GameManager.set_toriel_state("spared")
		GameManager.set_left_ruins(key)
