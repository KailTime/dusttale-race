extends Resource
class_name EnemyData

@export var name: String = "Enemy"
@export var max_hp: int = 100
@export var attack: int = 10
@export var defense: int = 10
@export var exp_reward: int = 0
@export var gold_reward: int = 0
## Training target (the Dummy): no EXP, no gold, not a kill, no hit series.
## "Killed", it stays where it was, torn (torn_sprite), and can't be fought again.
@export var training := false
@export var torn_sprite: Texture2D
## "Killed", it does not die — it leaves (Napstablook): no EXP, not a kill, no dust.
@export var not_a_kill := false
## ...except by Sans: his magic does kill it (Napstablook is a ghost — bones don't, magic does).
@export var sans_kills := false
## No FLEE in MERCY (bosses).
@export var no_flee := false
## Said when it falls (before the victory text). death_text_sans: when Sans killed it.
@export_multiline var death_text: String = ""
@export_multiline var death_text_sans: String = ""

@export_group("Visuals")
@export var sprite: Texture2D
@export var sprite_frame2: Texture2D
@export var soul_texture: Texture2D # Личная душа для особых врагов; если null, используется enemy_souls.png
## Optional head drawn over `sprite` (the body) that sways by itself (Froggit).
@export var head_sprite: Texture2D
## How many px the head sways left / right.
@export var head_sway := 2.0
## Size in battle (the sprite's pixels × this). Feet stand on the top of the box.
@export var battle_scale := 1.3

@export_group("Battle Actions")
# For example: ["Check", "Compliment", "Threaten"]
@export var act_options: Array = ["Check"]
@export var check_description: String = ""
@export var check_description_sans: String = ""
# The text that appears when you encounter them
@export var encounter_text: String = "Враг приближается!"
# Quotes that appear in speech bubbles next to the enemy
@export var speech_quotes: Array = ["..."]
## What each ACT says (act name → text). Monsters without their own script use these
## (scripts/battle/monsters/ruins_monster.gd). {name} is replaced by the monster's name.
@export var act_texts: Dictionary = {}
## The ACTs after which the monster can be spared (its name turns yellow).
@export var spare_acts: Array = []
## What it says once it can be spared.
@export var spared_quote: String = ""
## What Sans hears when he walks up to it in the Ruins (scripts/objects/froggit_npc.gd).
@export var sans_meet_text: String = ""

@export_group("Attacks")
## Bullets of the monster's attack (the frames of one bullet, they alternate).
@export var bullet_textures: Array[Texture2D] = []
## How the bullets move (ruins_monster.gd): "flutter" "rain" "ring" "sides" "bounce".
@export var attack_style: String = "rain"
## Bullets per attack.
@export var bullet_count: int = 8

@export_group("Audio")
@export var battle_music: AudioStream

func get_soul_texture() -> Texture2D:
	if soul_texture != null:
		return soul_texture
	if ResourceLoader.exists("res://sprites/enemies/enemy_souls.png"):
		return load("res://sprites/enemies/enemy_souls.png")
	return load("res://sprites/general/soul_white.png")


## True when this fall is not a death (it just leaves): see not_a_kill / sans_kills.
func leaves_when_killed_by(killer_key: String) -> bool:
	return not_a_kill and not (sans_kills and killer_key == "sans")
