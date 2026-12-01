# jamal_arena.gd — the secret one-off boss fight: Human vs Jamal.
#
# No Ruins, no overworld, nothing of Sans. GameManager.sync_roles_and_start_match
# sends both players here in the secret mode; the fight starts right away and the
# Human moves first. The fight itself ends in the credits (see battle_core.gd,
# "JAMAL MODE"): Jamal dies, the Human dies, or both choose mercy.
extends Node

const BATTLE_SCENE := "res://scenes/battle/BattleCore.tscn"
const SOUL_HUMAN := "res://sprites/player/Frisk/simple/soul_human.png"
const SOUL_MONSTER := "res://sprites/player/Sans/simple/soul_sans.png"
const HUMAN_SHEET := "res://sprites/player/Frisk/simple/FriskWalkV2.png"

var battle: Node


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	battle = (load(BATTLE_SCENE) as PackedScene).instantiate()
	layer.add_child(battle)
	var i_am_human := GameManager.controlled_player == GameManager.PlayerType.HUMAN
	var me: Dictionary = GameManager.world_state["human" if i_am_human else "sans"]
	var opponent := jamal_enemy() if i_am_human else human_enemy()
	battle.setup_battle(me, opponent, i_am_human, "human")   # the Human starts
	battle.music_player.volume_db = MUSIC_VOLUME_DB
	battle.battle_finished.connect(_on_battle_finished)


# Only reached by outcomes the Jamal mode does not use itself (it goes to the credits).
func _on_battle_finished(_outcome: String) -> void:
	GameManager.end_jamal_battle()
	GameManager.stop_multiplayer()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


# The fight's music: "Кокакольчик" on a loop (the final mix if it's there).
const MUSIC := ["res://music/KokacolshikFinal.mp3", "res://music/Kokacolshik.mp3"]
const MUSIC_VOLUME_DB := -12.0   # quieter than full volume; 0 = as recorded, every −6 ≈ half as loud

static func battle_music() -> AudioStream:
	for path in MUSIC:
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStreamMP3:
				stream = stream.duplicate()   # loop it here without touching other users
				stream.loop = true
			return stream
	return null


# What the Human fights: the boss Jamal (his own acts live in jamal_monster.gd).
static func jamal_enemy() -> EnemyData:
	var j: Dictionary = GameManager.world_state["sans"]
	var ed := EnemyData.new()
	ed.name = "Jamal"
	ed.max_hp = j.get("hp_max", 30)
	ed.attack = j.get("at", 1)
	ed.defense = j.get("df", 1)
	ed.encounter_text = "Джамал преграждает путь."
	var quotes: Array = ["хе.", "кола будешь?", "это мой район."]
	ed.speech_quotes = quotes
	ed.check_description = "Пахнет колой и уверенностью."   # CHECK adds the real HP / AT / DF
	ed.battle_music = battle_music()
	if ResourceLoader.exists(GameManager.JAMAL_BATTLE_TEX):
		ed.sprite = load(GameManager.JAMAL_BATTLE_TEX)
	if ResourceLoader.exists(SOUL_MONSTER):
		ed.soul_texture = load(SOUL_MONSTER)
	return ed


# What Jamal fights: the Human.
static func human_enemy() -> EnemyData:
	var h: Dictionary = GameManager.world_state["human"]
	var ed := EnemyData.new()
	ed.name = "Human"
	ed.max_hp = h.get("hp_max", 20)
	ed.attack = h.get("at", 10)
	ed.defense = h.get("df", 10)
	ed.encounter_text = "Человек пришёл за колой."
	var quotes: Array = ["...", "=)", "..."]
	ed.speech_quotes = quotes
	ed.check_description = "Пришёл без подарка."   # CHECK adds the real HP / AT / DF
	ed.battle_music = battle_music()
	var acts: Array = ["Check", "Threaten", "Pity"]
	ed.act_options = acts
	if ResourceLoader.exists(SOUL_HUMAN):
		ed.soul_texture = load(SOUL_HUMAN)
	if ResourceLoader.exists(HUMAN_SHEET):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(HUMAN_SHEET)
		atlas.region = Rect2(0, 0, 24, 38)
		ed.sprite = atlas
	return ed
