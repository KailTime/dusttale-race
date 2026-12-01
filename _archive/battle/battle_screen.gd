extends Node2D
class_name BattleScreen

# --- UI ELEMENTS ---
@export_group("UI Elements")
@export var bg_box: ColorRect
@export var border_box: ReferenceRect
@export var btn_fight: Sprite2D
@export var btn_act: Sprite2D
@export var btn_item: Sprite2D
@export var btn_mercy: Sprite2D
@export var hp_bar: ProgressBar
@export var hp_label: Label
@export var name_label: Label
@export var lv_label: Label
@export var menu_soul: Sprite2D

# --- PHYSICS WALLS ---
@export_group("Physics Walls")
@export var shape_top: CollisionShape2D
@export var shape_bottom: CollisionShape2D
@export var shape_left: CollisionShape2D
@export var shape_right: CollisionShape2D

# --- AUDIO & DATA ---
@export_group("Battle Settings")
@export var debug_enemy: EnemyData
@export var battle_music: AudioStream

var current_hp: int = 50
var max_hp: int = 50
var player_atk: int = 4
var current_enemy: EnemyData
var enemy_current_hp: int = 80
var enemy_sprite_node: Sprite2D
var jamal_heal_stage: int = 0

# Inventory: 2x Teriyaki Sauce, 1x OKA Burrito
var player_items: Array[String] = ["Терияки соус", "Терияки соус", "Бурито из ОКИ"]

# Pacifist state tracking
var pacifist_step: int = 0
var is_spareable: bool = false

var box_default_size: Vector2
var box_default_pos: Vector2
var current_size: Vector2
var current_pos: Vector2

var soul_offset: Vector2

enum MenuState { HIDDEN, FIGHT, ACT, ITEM, MERCY }
var current_menu_state: MenuState = MenuState.FIGHT

enum BattlePhase {
	MAIN_MENU,
	TARGET_SELECT,
	ACT_SELECT,
	ITEM_SELECT,
	MERCY_SELECT,
	DIALOGUE,
	ATTACK_MINIGAME,
	SPEECH_BUBBLE,
	DODGE_PHASE,
	KFC_HEAL,
	GAME_OVER
}
var current_phase: BattlePhase = BattlePhase.MAIN_MENU

# Sub-menu state
var submenu_options: Array[String] = []
var submenu_index: int = 0
var font_res: Font

# Textures
var coke_bottle_tex: Texture2D
var coke_splash_tex: Texture2D
var coke_bubble_tex: Texture2D
var hk_idle_tex: Texture2D
var hk_cast_tex: Texture2D
var hk_blast_tex: Texture2D
var kfc_bucket_tex: Texture2D
var shafa_drink_tex: Texture2D
var teriyaki_sauce_tex: Texture2D
var bat_tex1: Texture2D
var bat_tex2: Texture2D
var bmw_car_tex: Texture2D
var bmw_drift_tex: Texture2D
var jamal_laugh_tex: Texture2D
var jamal_hurt_tex: Texture2D
var jamal_surrender_tex: Texture2D
var jamal_vomit_tex: Texture2D
var reaper_frames: Array[Texture2D] = []
var reaper_bullet_tex: Texture2D
var bomber_tex: Texture2D

# Minecraft Attack & Green Soul Variables
var jamal_steve_tex: Texture2D
var mc_shield_tex: Texture2D
var mc_skeleton_tex: Texture2D
var mc_arrow_tex: Texture2D
var mc_drowned_tex: Texture2D
var mc_trident_tex: Texture2D
var mc_warden_stand_tex: Texture2D
var mc_warden_blast_tex: Texture2D
var mc_sonic_wave_tex: Texture2D

var is_green_soul_active: bool = false
var shield_dir: Vector2 = Vector2.UP
var shield_node: Sprite2D

# Purple Soul & Typing Attack State
var is_purple_soul_active: bool = false
var current_purple_lane: int = 1 # 0, 1, 2
var purple_lane_x: Array[float] = []
var typing_target_word: String = ""
var typing_current_index: int = 0
var typing_word_list: Array[String] = [
	"КОЛА", "СОК", "ДЖАМАЛ", "БАСКЕТ", "УРАЛЬСК",
	"ЧИКЕН", "ХИЛ", "ГАЗИКИ", "БОМБА", "ВИНОГРАД",
	"ДНЮХА", "ТОРТ", "ДРАЙВ"
]
var typing_ui_panel: PanelContainer
var typing_word_label: RichTextLabel
var typing_hint_label: Label

# Radiance Final Boss Textures & State
var jamal_radiance_tex: Texture2D
var radiance_sword_tex: Texture2D
var radiance_platform_tex: Texture2D

var is_radiance_final_phase: bool = false
var radiance_node: Sprite2D
var radiance_face_area: Vector2
var radiance_hits_received: int = 0
var radiance_current_stage: int = 1 # 1, 2, 3

# Blue Soul Gravity Physics State
var is_blue_soul_active: bool = false
var blue_soul_velocity_y: float = 0.0
var blue_soul_is_grounded: bool = false
var blue_platforms: Array[Sprite2D] = []

# Yellow Soul Shooting State
var is_yellow_soul_active: bool = false
var yellow_soul_bullets: Array[Sprite2D] = []
var yellow_soul_bullet_speeds: Array[float] = []
var yellow_shoot_cooldown: float = 0.0
var yellow_auto_shoot_timer: float = 0.0

# Final Phase Checkpoint & Loh Mode Console
var final_phase_checkpoint_saved: bool = false
var loh_badge_label: Label
var cheat_console_panel: PanelContainer
var cheat_console_input: LineEdit
var cheat_console_output: Label

# Dynamic Soul Mode Banner / Hint UI
var mode_hint_panel: PanelContainer
var mode_hint_label: Label

# UI Nodes created dynamically inside the box
var flavor_label: Label
var option_labels: Array[Label] = []
var damage_label: Label

# Game Over UI & Death Quotes
var game_over_container: Node2D
var game_over_label: Label
var game_over_choice: int = 0 # 0 = Заново, 1 = Сдаться
var last_hit_source: String = ""
var game_over_death_quote: String = "* Не теряйте решимости!"

# Speech Bubble Nodes
var speech_bubble_panel: PanelContainer
var speech_bubble_label: Label
var hit_quotes: Array[String] = [
	"Ахахах!",
	"Как на вкус гранатовый сок?",
	"Ты мне должен комбо за 700 тенге!",
	"Больно? Запей колой!",
	"Освежился?!"
]

# Attack Minigame Nodes
var minigame_container: Node2D
var attack_bar: ColorRect
var attack_target_line: ColorRect
var attack_bar_moving: bool = false
var attack_bar_speed: float = 600.0
var attack_bar_pos_x: float = 0.0

# Dodge Phase Bullets & Player State
var bullet_container: Node2D
var active_bullets: Array[Node2D] = []
var bullet_velocities: Array[Vector2] = []
var bullet_rot_speeds: Array[float] = []
var bullet_types: Array[String] = []
var is_invulnerable: bool = false
var invuln_timer: float = 0.0
var current_attack_pattern: int = 0
var music_player: AudioStreamPlayer
var active_sfx_players: Array[AudioStreamPlayer] = []
var attack_timer_total: float = 0.0

func _ready() -> void:
	if not menu_soul: menu_soul = get_node_or_null("MenuSoul")
	if menu_soul:
		if ResourceLoader.exists("res://sprites/general/soul_white.png"):
			menu_soul.texture = load("res://sprites/general/soul_white.png")
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)
	if not btn_fight: btn_fight = get_node_or_null("UiButtonsFight")
	if not btn_act: btn_act = get_node_or_null("UiButtonsAct")
	if not btn_item: btn_item = get_node_or_null("UiButtonsItem")
	if not btn_mercy: btn_mercy = get_node_or_null("UiButtonsMercy")
	
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		font_res = load("res://fonts/DeterminationMono.otf")
		
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/coke_bottle.png"):
		coke_bottle_tex = load("res://sprites/enemies/jamal/attacks/coke_bottle.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/coke_splash.png"):
		coke_splash_tex = load("res://sprites/enemies/jamal/attacks/coke_splash.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/coke_bubble.png"):
		coke_bubble_tex = load("res://sprites/enemies/jamal/attacks/coke_bubble.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/hk_idle.png"):
		hk_idle_tex = load("res://sprites/enemies/jamal/attacks/hk_idle.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/hk_cast.png"):
		hk_cast_tex = load("res://sprites/enemies/jamal/attacks/hk_cast.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/hk_blast.png"):
		hk_blast_tex = load("res://sprites/enemies/jamal/attacks/hk_blast.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/kfc_bucket.png"):
		kfc_bucket_tex = load("res://sprites/enemies/jamal/kfc_bucket.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/shafa_drink.png"):
		shafa_drink_tex = load("res://sprites/enemies/jamal/attacks/shafa_drink.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/teriyaki_sauce.png"):
		teriyaki_sauce_tex = load("res://sprites/enemies/jamal/attacks/teriyaki_sauce.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_vomit.png"):
		jamal_vomit_tex = load("res://sprites/enemies/jamal/battle/jamal_vomit.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/bat_1.png"):
		bat_tex1 = load("res://sprites/enemies/jamal/attacks/bat_1.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/bat_2.png"):
		bat_tex2 = load("res://sprites/enemies/jamal/attacks/bat_2.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/bmw_car.png"):
		bmw_car_tex = load("res://sprites/enemies/jamal/attacks/bmw_car.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/bmw_drift.png"):
		bmw_drift_tex = load("res://sprites/enemies/jamal/attacks/bmw_drift.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_laugh.png"):
		jamal_laugh_tex = load("res://sprites/enemies/jamal/battle/jamal_laugh.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_hurt.png"):
		jamal_hurt_tex = load("res://sprites/enemies/jamal/battle/jamal_hurt.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_surrender.png"):
		jamal_surrender_tex = load("res://sprites/enemies/jamal/battle/jamal_surrender.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_steve.png"):
		jamal_steve_tex = load("res://sprites/enemies/jamal/battle/jamal_steve.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_shield.png"):
		mc_shield_tex = load("res://sprites/enemies/jamal/attacks/mc_shield.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_skeleton.png"):
		mc_skeleton_tex = load("res://sprites/enemies/jamal/attacks/mc_skeleton.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_arrow.png"):
		mc_arrow_tex = load("res://sprites/enemies/jamal/attacks/mc_arrow.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_drowned.png"):
		mc_drowned_tex = load("res://sprites/enemies/jamal/attacks/mc_drowned.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_trident.png"):
		mc_trident_tex = load("res://sprites/enemies/jamal/attacks/mc_trident.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_warden_stand.png"):
		mc_warden_stand_tex = load("res://sprites/enemies/jamal/attacks/mc_warden_stand.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_warden_blast.png"):
		mc_warden_blast_tex = load("res://sprites/enemies/jamal/attacks/mc_warden_blast.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/mc_sonic_wave.png"):
		mc_sonic_wave_tex = load("res://sprites/enemies/jamal/attacks/mc_sonic_wave.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/bomber.png"):
		bomber_tex = load("res://sprites/enemies/jamal/attacks/bomber.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/reaper_bullet.png"):
		reaper_bullet_tex = load("res://sprites/enemies/jamal/attacks/reaper_bullet.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_radiance.png"):
		jamal_radiance_tex = load("res://sprites/enemies/jamal/battle/jamal_radiance.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/radiance_sword.png"):
		radiance_sword_tex = load("res://sprites/enemies/jamal/attacks/radiance_sword.png")
	if ResourceLoader.exists("res://sprites/enemies/jamal/attacks/radiance_platform.png"):
		radiance_platform_tex = load("res://sprites/enemies/jamal/attacks/radiance_platform.png")
		
	# Load all 6 individual Reaper frame poses
	for i in range(1, 7):
		var p = "res://sprites/enemies/jamal/attacks/reaper_f" + str(i) + ".png"
		if ResourceLoader.exists(p):
			reaper_frames.append(load(p))
		
	if bg_box:
		box_default_size = bg_box.size
		box_default_pos = bg_box.position
	else:
		box_default_size = Vector2(600, 200)
		box_default_pos = Vector2(276, 300)
		
	if menu_soul and btn_fight:
		soul_offset = menu_soul.position - btn_fight.position
		
	current_size = box_default_size
	current_pos = box_default_pos
	_apply_transform(current_size, current_pos)
	
	_create_box_ui()
	_create_attack_minigame_ui()
	_create_speech_bubble_ui()
	_create_typing_ui()
	_create_mode_hint_ui()
	_create_cheat_console_ui()
	_create_game_over_ui()
	
	var full_bg = ColorRect.new()
	full_bg.size = Vector2(1152, 648)
	full_bg.position = Vector2.ZERO
	full_bg.color = Color(0, 0, 0, 1)
	full_bg.z_index = -50
	add_child(full_bg)
	
	bullet_container = Node2D.new()
	bullet_container.z_index = 5
	add_child(bullet_container)
	
	music_player = AudioStreamPlayer.new()
	music_player.finished.connect(func():
		if current_phase != BattlePhase.GAME_OVER and music_player.stream:
			music_player.play()
	)
	add_child(music_player)
	
	update_ui_selection(MenuState.FIGHT)
	
	if debug_enemy:
		var dummy_player = {"name": "АЗАМАТ", "hp": 50, "max_hp": 50, "lv": 5, "atk": 4}
		setup(dummy_player, debug_enemy)

var player_name: String = "АЗАМАТ"

# Sets up the battle screen for the specific player and enemy
func setup(player_stats: Dictionary, enemy_data: EnemyData) -> void:
	player_name = player_stats.get("name", "АЗАМАТ")
	current_hp = player_stats.get("hp", 50)
	max_hp = player_stats.get("max_hp", 50)
	player_atk = player_stats.get("atk", 4)
	jamal_heal_stage = 0
	pacifist_step = 0
	is_spareable = false
	player_items = ["Терияки соус", "Терияки соус", "Бурито из ОКИ"]
	if name_label: name_label.text = player_name.to_upper()
	if lv_label: lv_label.text = "LV " + str(player_stats.get("lv", 5))
	_update_hp_visuals()
	
	current_enemy = enemy_data
	if current_enemy:
		enemy_current_hp = current_enemy.max_hp
		if flavor_label:
			flavor_label.text = "* " + current_enemy.encounter_text
			
		if current_enemy.battle_music:
			music_player.stream = current_enemy.battle_music
			music_player.play()
		elif battle_music:
			music_player.stream = battle_music
			music_player.play()
			
		if current_enemy.sprite:
			if enemy_sprite_node:
				enemy_sprite_node.queue_free()
			enemy_sprite_node = Sprite2D.new()
			enemy_sprite_node.texture = current_enemy.sprite
			
			var sprite_h = current_enemy.sprite.get_height()
			var target_h = 180.0
			var scale_factor = target_h / float(sprite_h) if sprite_h > 0 else 1.0
			if sprite_h < 80: scale_factor = 2.0
			
			enemy_sprite_node.scale = Vector2(scale_factor, scale_factor)
			enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)
			add_child(enemy_sprite_node)

func _create_box_ui() -> void:
	flavor_label = Label.new()
	flavor_label.position = box_default_pos + Vector2(30, 25)
	flavor_label.size = Vector2(box_default_size.x - 60, box_default_size.y - 50)
	flavor_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor_label.text = "* Враг преграждает путь!"
	if font_res:
		flavor_label.add_theme_font_override("font", font_res)
		flavor_label.add_theme_font_size_override("font_size", 24)
	add_child(flavor_label)
	
	for i in range(4):
		var lbl = Label.new()
		if font_res:
			lbl.add_theme_font_override("font", font_res)
			lbl.add_theme_font_size_override("font_size", 24)
		lbl.visible = false
		add_child(lbl)
		option_labels.append(lbl)
		
	damage_label = Label.new()
	damage_label.z_index = 25
	damage_label.visible = false
	if font_res:
		damage_label.add_theme_font_override("font", font_res)
		damage_label.add_theme_font_size_override("font_size", 34)
	damage_label.add_theme_color_override("font_color", Color(1, 0.1, 0.1, 1))
	add_child(damage_label)

func _create_game_over_ui() -> void:
	game_over_container = Node2D.new()
	game_over_container.z_index = 60
	game_over_container.visible = false
	add_child(game_over_container)
	
	game_over_label = Label.new()
	game_over_label.position = Vector2(200, 360)
	game_over_label.size = Vector2(752, 160)
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font_res:
		game_over_label.add_theme_font_override("font", font_res)
		game_over_label.add_theme_font_size_override("font_size", 24)
	game_over_container.add_child(game_over_label)

func _create_attack_minigame_ui() -> void:
	minigame_container = Node2D.new()
	minigame_container.visible = false
	add_child(minigame_container)
	
	attack_target_line = ColorRect.new()
	attack_target_line.size = Vector2(8, box_default_size.y - 20)
	attack_target_line.position = box_default_pos + Vector2(box_default_size.x / 2.0 - 4, 10)
	attack_target_line.color = Color(1, 1, 1, 0.4)
	minigame_container.add_child(attack_target_line)
	
	attack_bar = ColorRect.new()
	attack_bar.size = Vector2(14, box_default_size.y - 20)
	attack_bar.color = Color(1, 1, 1, 1)
	minigame_container.add_child(attack_bar)

func _create_speech_bubble_ui() -> void:
	speech_bubble_panel = PanelContainer.new()
	speech_bubble_panel.z_index = 20
	speech_bubble_panel.visible = false
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 1)
	style.border_color = Color(0, 0, 0, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	speech_bubble_panel.add_theme_stylebox_override("panel", style)
	
	speech_bubble_label = Label.new()
	speech_bubble_label.add_theme_color_override("font_color", Color(0, 0, 0, 1))
	if font_res:
		speech_bubble_label.add_theme_font_override("font", font_res)
		speech_bubble_label.add_theme_font_size_override("font_size", 18)
	speech_bubble_panel.add_child(speech_bubble_label)
	add_child(speech_bubble_panel)

const RU_TO_EN_MAP: Dictionary = {
	"Й":"Q", "Ц":"W", "У":"E", "К":"R", "Е":"T", "Н":"Y", "Г":"U", "Ш":"I", "Щ":"O", "З":"P", "Х":"[", "Ъ":"]",
	"Ф":"A", "Ы":"S", "В":"D", "А":"F", "П":"G", "Р":"H", "О":"J", "Л":"K", "Д":"L", "Ж":";", "Э":"'",
	"Я":"Z", "Ч":"X", "С":"C", "М":"V", "И":"B", "Т":"N", "Ь":"M", "Б":",", "Ю":"."
}

func _create_typing_ui() -> void:
	typing_ui_panel = PanelContainer.new()
	typing_ui_panel.z_index = 30
	typing_ui_panel.visible = false
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.04, 0.16, 0.95)
	style.border_color = Color(0.85, 0.3, 0.95, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	typing_ui_panel.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	
	typing_word_label = RichTextLabel.new()
	typing_word_label.bbcode_enabled = true
	typing_word_label.fit_content = true
	typing_word_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	typing_word_label.custom_minimum_size = Vector2(280, 32)
	if font_res:
		typing_word_label.add_theme_font_override("normal_font", font_res)
		typing_word_label.add_theme_font_size_override("normal_font_size", 24)
	vbox.add_child(typing_word_label)
	
	typing_hint_label = Label.new()
	typing_hint_label.text = "Двигайся на стрелочки влево/вправо, печатай чтобы не взорваться!"
	typing_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	typing_hint_label.add_theme_color_override("font_color", Color(0.9, 0.8, 1.0, 1))
	if font_res:
		typing_hint_label.add_theme_font_override("font", font_res)
		typing_hint_label.add_theme_font_size_override("font_size", 11)
	vbox.add_child(typing_hint_label)
	
	typing_ui_panel.add_child(vbox)
	add_child(typing_ui_panel)

func _create_cheat_console_ui() -> void:
	# Persistent "лох" badge in bottom right
	loh_badge_label = Label.new()
	loh_badge_label.text = "[ ЛОХ ]"
	loh_badge_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 0.85))
	loh_badge_label.position = Vector2(1060, 615)
	loh_badge_label.z_index = 80
	if font_res:
		loh_badge_label.add_theme_font_override("font", font_res)
		loh_badge_label.add_theme_font_size_override("font_size", 14)
	loh_badge_label.visible = GameManager.is_loh_mode
	add_child(loh_badge_label)
	
	# Cheat Console Panel (ALT + L)
	cheat_console_panel = PanelContainer.new()
	cheat_console_panel.z_index = 100
	cheat_console_panel.position = Vector2(326, 200)
	cheat_console_panel.custom_minimum_size = Vector2(500, 160)
	cheat_console_panel.visible = false
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.96)
	style.border_color = Color(0.2, 0.8, 1.0, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	cheat_console_panel.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	
	var title = Label.new()
	title.text = "=== КОНСОЛЬ РАЗРАБОТЧИКА (ALT+L) ==="
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.2, 0.9, 1.0, 1))
	if font_res:
		title.add_theme_font_override("font", font_res)
		title.add_theme_font_size_override("font_size", 14)
	vbox.add_child(title)
	
	cheat_console_output = Label.new()
	cheat_console_output.text = "Введите команду (например: Я лох):"
	cheat_console_output.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1))
	if font_res:
		cheat_console_output.add_theme_font_override("font", font_res)
		cheat_console_output.add_theme_font_size_override("font_size", 12)
	vbox.add_child(cheat_console_output)
	
	cheat_console_input = LineEdit.new()
	cheat_console_input.placeholder_text = "Команда..."
	cheat_console_input.custom_minimum_size = Vector2(460, 32)
	if font_res:
		cheat_console_input.add_theme_font_override("font", font_res)
		cheat_console_input.add_theme_font_size_override("font_size", 14)
	cheat_console_input.text_submitted.connect(_on_cheat_console_submitted)
	vbox.add_child(cheat_console_input)
	
	cheat_console_panel.add_child(vbox)
	add_child(cheat_console_panel)

func _on_cheat_console_submitted(cmd: String) -> void:
	var clean_cmd = cmd.strip_edges().to_lower()
	if clean_cmd == "я лох" or clean_cmd == "лох" or clean_cmd == "loh":
		GameManager.is_loh_mode = true
		if loh_badge_label: loh_badge_label.visible = true
		cheat_console_output.text = "Активирован режим лоха! Автовыстрелы включены (каждые 0.4 сек)."
		cheat_console_output.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
		play_sfx("bottle_smash")
	elif clean_cmd == "я пусси" or clean_cmd == "пусси" or clean_cmd == "pussy":
		GameManager.is_pussy_mode = true
		cheat_console_output.text = "Активирован режим пусси! Весь входящий урон равен 1."
		cheat_console_output.add_theme_color_override("font_color", Color(1.0, 0.5, 0.8, 1.0))
		play_sfx("bubble")
	elif clean_cmd == "выкл" or clean_cmd == "off":
		GameManager.is_loh_mode = false
		GameManager.is_pussy_mode = false
		if loh_badge_label: loh_badge_label.visible = false
		cheat_console_output.text = "Все чит-режимы отключены."
		cheat_console_output.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1.0))
	elif clean_cmd == "reset" or clean_cmd == "сброс" or clean_cmd == "reset_achievements":
		GameManager.reset_achievements()
		cheat_console_output.text = "Все достижения сброшены!"
		cheat_console_output.add_theme_color_override("font_color", Color(0.3, 1.0, 0.3, 1.0))
		play_sfx("bottle_fall")
	elif clean_cmd == "jamal" or clean_cmd == "джамал" or clean_cmd == "final":
		# Instant teleport to Radiance Final Phase
		enemy_current_hp = 7
		jamal_heal_stage = 3 # All heals consumed
		final_phase_checkpoint_saved = true
		cheat_console_output.text = "Финальная битва с Джамалом (Лучезарность) запущена!"
		cheat_console_output.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2, 1.0))
		play_sfx("bottle_smash")
		
		# Close cheat console and cleanly hide any menu UI, labels, and text
		_toggle_cheat_console()
		_close_submenu()
		_hide_buttons()
		if flavor_label: flavor_label.visible = false
		if speech_bubble_panel: speech_bubble_panel.visible = false
		if damage_label: damage_label.visible = false
		for opt in option_labels:
			if opt: opt.visible = false
			
		current_phase = BattlePhase.DODGE_PHASE
		_start_radiance_final_battle()
	else:
		cheat_console_output.text = "Неизвестная команда: '" + cmd + "'"
		cheat_console_output.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3, 1.0))
	
	cheat_console_input.text = ""

func _toggle_cheat_console() -> void:
	if not cheat_console_panel or not cheat_console_input: return
	cheat_console_panel.visible = !cheat_console_panel.visible
	if cheat_console_panel.visible:
		cheat_console_input.grab_focus()
	else:
		cheat_console_input.release_focus()

func _create_mode_hint_ui() -> void:
	mode_hint_panel = PanelContainer.new()
	mode_hint_panel.z_index = 45
	mode_hint_panel.visible = false
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.06, 0.95)
	style.border_color = Color(1, 1, 1, 1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	mode_hint_panel.add_theme_stylebox_override("panel", style)
	
	mode_hint_label = Label.new()
	mode_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font_res:
		mode_hint_label.add_theme_font_override("font", font_res)
		mode_hint_label.add_theme_font_size_override("font_size", 14)
	mode_hint_panel.add_child(mode_hint_label)
	add_child(mode_hint_panel)

# Shows a prominent animated hint banner before / during soul mode transitions
func _show_soul_mode_hint(text: String, color: Color, d_pos: Vector2, d_size: Vector2, duration: float = 2.4) -> void:
	if not mode_hint_panel or not mode_hint_label: return
	
	mode_hint_label.text = text
	mode_hint_label.add_theme_color_override("font_color", color)
	
	var style = mode_hint_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style.border_color = color
		
	mode_hint_panel.size = Vector2(0, 0)
	mode_hint_panel.position = Vector2(d_pos.x + (d_size.x - 380) / 2.0, d_pos.y - 48)
	mode_hint_panel.scale = Vector2(0.7, 0.7)
	mode_hint_panel.modulate.a = 0.0
	mode_hint_panel.visible = true
	
	var tw = create_tween()
	tw.tween_property(mode_hint_panel, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(mode_hint_panel, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK)
	tw.chain().tween_interval(duration)
	tw.chain().tween_property(mode_hint_panel, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func():
		mode_hint_panel.visible = false
	)

func _set_next_typing_word() -> void:
	typing_target_word = typing_word_list.pick_random()
	typing_current_index = 0
	_update_typing_ui_text()

func _update_typing_ui_text() -> void:
	if not typing_word_label or typing_target_word.is_empty(): return
	var typed_part = typing_target_word.substr(0, typing_current_index)
	var remaining_part = typing_target_word.substr(typing_current_index)
	typing_word_label.text = "[center][color=#55ff55]" + typed_part + "[/color][color=#ffffff]" + remaining_part + "[/color][/center]"

func _handle_typing_key(event: InputEventKey) -> void:
	if not is_purple_soul_active or typing_target_word.is_empty(): return
	if typing_current_index >= typing_target_word.length(): return
	
	var expected_ru = typing_target_word[typing_current_index].to_upper()
	var expected_en = RU_TO_EN_MAP.get(expected_ru, expected_ru)
	
	var is_match = false
	
	# 1. Check unicode character (Russian layout input)
	if event.unicode != 0:
		var u_char = String.chr(event.unicode).to_upper()
		if u_char == expected_ru or u_char == expected_en:
			is_match = true
			
	# 2. Check key_label if available in Godot 4
	if not is_match and "key_label" in event and event.key_label != 0:
		var kl_str = OS.get_keycode_string(event.key_label).to_upper()
		if kl_str == expected_ru or kl_str == expected_en:
			is_match = true
			
	# 3. Check keycode string
	if not is_match and event.keycode != 0:
		var key_str = OS.get_keycode_string(event.keycode).to_upper()
		if key_str == expected_en or key_str == expected_ru:
			is_match = true
			
	# 4. Check physical_keycode string
	if not is_match and event.physical_keycode != 0:
		var phys_str = OS.get_keycode_string(event.physical_keycode).to_upper()
		if phys_str == expected_en or phys_str == expected_ru:
			is_match = true
		
	if is_match:
		typing_current_index += 1
		play_sfx("bubble")
		
		# Move soul downwards!
		if menu_soul:
			menu_soul.position.y += 28.0
			
		_update_typing_ui_text()
		
		if typing_current_index >= typing_target_word.length():
			# Word finished! Extra boost downwards
			if menu_soul:
				menu_soul.position.y += 45.0
			_set_next_typing_word()

func _cleanup_purple_soul() -> void:
	is_purple_soul_active = false
	if typing_ui_panel:
		typing_ui_panel.visible = false
	if menu_soul:
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0) # Restored to red soul!

func _update_shield_position() -> void:
	if not shield_node or not is_instance_valid(shield_node) or not menu_soul: return
	var radius = 28.0
	shield_node.position = menu_soul.position + shield_dir * radius
	
	if shield_dir == Vector2.UP:
		shield_node.rotation = PI / 2.0
	elif shield_dir == Vector2.DOWN:
		shield_node.rotation = -PI / 2.0
	elif shield_dir == Vector2.LEFT:
		shield_node.rotation = 0.0
		shield_node.flip_h = false
	elif shield_dir == Vector2.RIGHT:
		shield_node.rotation = 0.0
		shield_node.flip_h = true

func _cleanup_green_soul() -> void:
	is_green_soul_active = false
	if shield_node and is_instance_valid(shield_node):
		shield_node.queue_free()
		shield_node = null
	if menu_soul:
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0) # Restored to red soul!
	_update_enemy_sprite() # Revert Steve Jamal back to normal/hurt Jamal

func _shoot_yellow_bullet() -> void:
	if not is_yellow_soul_active or not menu_soul or not menu_soul.visible: return
	if yellow_shoot_cooldown > 0.0: return
	yellow_shoot_cooldown = 0.25 # 0.25s cooldown between shots
	
	play_sfx("bottle_fall") # Sharp click / shoot sound
	
	var bullet = Sprite2D.new()
	bullet.texture = menu_soul.texture if menu_soul and menu_soul.texture else (coke_bubble_tex if coke_bubble_tex else null)
	bullet.scale = Vector2(0.35, 0.45) # Large bright golden energy shot!
	bullet.rotation = PI # Upside down yellow projectile
	bullet.modulate = Color(1.3, 1.2, 0.2, 1.0)
	bullet.position = menu_soul.position + Vector2(0, -22)
	bullet_container.add_child(bullet)
	yellow_soul_bullets.append(bullet)
	yellow_soul_bullet_speeds.append(-700.0) # Shoots rapidly upwards

func _cleanup_yellow_soul() -> void:
	is_yellow_soul_active = false
	for b in yellow_soul_bullets:
		if is_instance_valid(b):
			b.queue_free()
	yellow_soul_bullets.clear()
	yellow_soul_bullet_speeds.clear()
	if menu_soul:
		menu_soul.rotation = 0.0
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)

func _cleanup_blue_soul() -> void:
	is_blue_soul_active = false
	blue_soul_velocity_y = 0.0
	blue_soul_is_grounded = false
	for p in blue_platforms:
		if is_instance_valid(p):
			p.queue_free()
	blue_platforms.clear()
	if menu_soul:
		menu_soul.rotation = 0.0
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)

# --- SUBMENU LOGIC ---

func _open_submenu(phase: BattlePhase, options: Array[String]) -> void:
	current_phase = phase
	submenu_options = options
	submenu_index = 0
	
	if flavor_label: flavor_label.visible = false
	
	for i in range(option_labels.size()):
		if i < submenu_options.size():
			var opt_text = submenu_options[i]
			option_labels[i].text = "* " + opt_text
			
			if (opt_text == "Джамал" or opt_text == "Пощада") and is_spareable:
				option_labels[i].add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1))
			else:
				option_labels[i].add_theme_color_override("font_color", Color(1, 1, 1, 1))
				
			option_labels[i].visible = true
			
			var col = i % 2
			var row = i / 2
			var x = box_default_pos.x + 60 + col * 260
			var y = box_default_pos.y + 30 + row * 60
			option_labels[i].position = Vector2(x, y)
		else:
			option_labels[i].visible = false
			
	_update_submenu_soul_pos()

func _update_submenu_soul_pos() -> void:
	if not menu_soul or submenu_options.is_empty(): return
	menu_soul.visible = true
	var col = submenu_index % 2
	var row = submenu_index / 2
	var x = box_default_pos.x + 30 + col * 260
	var y = box_default_pos.y + 35 + row * 60
	menu_soul.position = Vector2(x, y)

func _close_submenu() -> void:
	current_phase = BattlePhase.MAIN_MENU
	_set_enemy_laughing(false)
	for lbl in option_labels:
		lbl.visible = false
	if flavor_label:
		flavor_label.visible = true
		if enemy_current_hp <= 15:
			flavor_label.text = "* Джамал сидит на полу и машет белым флагом!\n* (Он готов сдаться - Пощада доступна!)"
		elif is_spareable:
			flavor_label.text = "* Джамал готов отпраздновать мирно!\n* (Имя стало жёлтым)"
	update_ui_selection(current_menu_state)

func _show_dialogue(text: String) -> void:
	current_phase = BattlePhase.DIALOGUE
	for lbl in option_labels: lbl.visible = false
	if menu_soul: menu_soul.visible = false
	if flavor_label:
		flavor_label.visible = true
		flavor_label.text = text

# --- ATTACK MINIGAME ---

func _start_attack_minigame() -> void:
	current_phase = BattlePhase.ATTACK_MINIGAME
	for lbl in option_labels: lbl.visible = false
	if menu_soul: menu_soul.visible = false
	if flavor_label: flavor_label.visible = false
	
	minigame_container.visible = true
	attack_bar.modulate.a = 1.0
	attack_bar_pos_x = box_default_pos.x + 10
	attack_bar.position = Vector2(attack_bar_pos_x, box_default_pos.y + 10)
	attack_bar_moving = true

func _hit_attack() -> void:
	attack_bar_moving = false
	
	var center_x = box_default_pos.x + box_default_size.x / 2.0
	var hit_x = attack_bar.position.x + attack_bar.size.x / 2.0
	var max_dist = box_default_size.x / 2.0
	var dist = abs(hit_x - center_x)
	var accuracy = clampf(1.0 - (dist / max_dist), 0.0, 1.0)
	
	var damage = int(player_atk * (accuracy * 1.5 + 0.5))
	if accuracy < 0.1: damage = 0
	
	var tween = create_tween().set_loops(3)
	tween.tween_property(attack_bar, "modulate:a", 0.0, 0.05)
	tween.tween_property(attack_bar, "modulate:a", 1.0, 0.05)
	await tween.finished
	minigame_container.visible = false
	
	_apply_damage_to_enemy(damage)

func _miss_attack() -> void:
	attack_bar_moving = false
	minigame_container.visible = false
	_apply_damage_to_enemy(0)

func _apply_damage_to_enemy(damage: int) -> void:
	current_phase = BattlePhase.DIALOGUE
	enemy_current_hp = maxi(enemy_current_hp - damage, 0)
	_update_enemy_sprite()
	
	damage_label.text = str(damage) if damage > 0 else "ПРОМАХ"
	var top_y = (enemy_sprite_node.position.y - 120) if enemy_sprite_node else (box_default_pos.y - 120)
	damage_label.position = Vector2(box_default_pos.x + box_default_size.x / 2.0 - 40, top_y)
	damage_label.visible = true
	
	if enemy_sprite_node and damage > 0:
		var dmg_sfx_name = "sound_to_dmg_Jamal_" + str(randi_range(1, 3))
		play_sfx(dmg_sfx_name)
		var orig_pos = enemy_sprite_node.position
		var tween = create_tween()
		for i in range(4):
			tween.tween_property(enemy_sprite_node, "position:x", orig_pos.x + (6 if i%2==0 else -6), 0.05)
		tween.tween_property(enemy_sprite_node, "position:x", orig_pos.x, 0.05)
		
	await get_tree().create_timer(1.2).timeout
	damage_label.visible = false
	
	if enemy_current_hp <= 0:
		_enemy_defeated()
	else:
		_show_speech_and_dodge()

func _enemy_defeated() -> void:
	GameManager.unlock_achievement("genocide")
	if enemy_sprite_node:
		var tween = create_tween()
		tween.tween_property(enemy_sprite_node, "modulate:a", 0.0, 0.5)
	_show_dialogue("* ПОБЕДА!\n* Вы получили " + str(current_enemy.exp_reward if current_enemy else 50) + " ОП и " + str(current_enemy.gold_reward if current_enemy else 25) + " ЗОЛОТА.")
	await get_tree().create_timer(2.2).timeout
	_transition_to_ending("genocide")

func _transition_to_ending(end_type: String) -> void:
	if music_player: music_player.stop()
	_stop_all_sfx()
	
	var credits_scene = load("res://scenes/ui/EndingCredits.tscn")
	if credits_scene:
		var credits_layer = CanvasLayer.new()
		credits_layer.layer = 200 # Above everything
		var inst = credits_scene.instantiate()
		inst.ending_type = end_type
		credits_layer.add_child(inst)
		get_tree().root.add_child(credits_layer)
		
		# Free battle arena and its layer
		if get_parent() is CanvasLayer:
			get_parent().queue_free()
		else:
			queue_free()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")

# --- SPEECH BUBBLE & DODGE PHASE ---

func _update_enemy_sprite(state_override: String = "") -> void:
	if not enemy_sprite_node: return
	
	var is_low_hp = (enemy_current_hp <= 40) # <= 50% max HP
	var is_surrendering = (enemy_current_hp <= 15)
	
	var current_mode = state_override
	if current_mode == "":
		if is_surrendering: current_mode = "surrender"
		elif is_low_hp: current_mode = "hurt"
		else: current_mode = "normal"
		
	match current_mode:
		"surrender":
			if jamal_surrender_tex:
				enemy_sprite_node.texture = jamal_surrender_tex
				enemy_sprite_node.scale = Vector2(0.55, 0.55)
				enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -85)
				return
		"laugh":
			if jamal_laugh_tex:
				enemy_sprite_node.texture = jamal_laugh_tex
				var h = jamal_laugh_tex.get_height()
				var scale_f = 180.0 / float(h) if h > 0 else 0.18
				enemy_sprite_node.scale = Vector2(scale_f, scale_f)
				enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)
				return
		"hurt":
			if jamal_hurt_tex:
				enemy_sprite_node.texture = jamal_hurt_tex
				var h = jamal_hurt_tex.get_height()
				var scale_f = 180.0 / float(h) if h > 0 else 0.18
				enemy_sprite_node.scale = Vector2(scale_f, scale_f)
				enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)
				return
		"steve":
			if jamal_steve_tex:
				enemy_sprite_node.texture = jamal_steve_tex
				var h = jamal_steve_tex.get_height()
				var scale_f = 180.0 / float(h) if h > 0 else 0.18
				enemy_sprite_node.scale = Vector2(scale_f, scale_f)
				enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)
				return
		"vomit":
			if jamal_vomit_tex:
				enemy_sprite_node.texture = jamal_vomit_tex
				var h = jamal_vomit_tex.get_height()
				var scale_f = 180.0 / float(h) if h > 0 else 0.18
				enemy_sprite_node.scale = Vector2(scale_f, scale_f)
				enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)
				return
				
	# Default normal state
	if current_enemy and current_enemy.sprite:
		enemy_sprite_node.texture = current_enemy.sprite
		var h = current_enemy.sprite.get_height()
		var scale_f = 180.0 / float(h) if h > 0 else 0.18
		enemy_sprite_node.scale = Vector2(scale_f, scale_f)
		enemy_sprite_node.position = box_default_pos + Vector2(box_default_size.x / 2.0, -110)

func _set_enemy_laughing(laugh: bool) -> void:
	if laugh:
		_update_enemy_sprite("laugh")
	else:
		_update_enemy_sprite()

func _show_speech_and_dodge() -> void:
	# Enemy Healing Condition: triggers when HP is <= 40 (up to 3 distinct heal stages)
	if enemy_current_hp <= 40 and jamal_heal_stage < 3:
		_trigger_enemy_heal()
		return
		
	current_phase = BattlePhase.SPEECH_BUBBLE
	if flavor_label: flavor_label.visible = false
	
	if current_enemy and not current_enemy.speech_quotes.is_empty():
		var quote = current_enemy.speech_quotes.pick_random()
		speech_bubble_label.text = quote
		_set_enemy_laughing(true)
		var enemy_pos = enemy_sprite_node.position if enemy_sprite_node else box_default_pos + Vector2(box_default_size.x / 2.0, -110)
		speech_bubble_panel.position = enemy_pos + Vector2(80, -60)
		speech_bubble_panel.visible = true
		
		speech_bubble_panel.scale = Vector2(0.5, 0.5)
		var tween = create_tween()
		tween.tween_property(speech_bubble_panel, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK)
		
		await get_tree().create_timer(1.4).timeout
		speech_bubble_panel.visible = false
		_set_enemy_laughing(false)
		
	_start_dodge_turn()

# Enemy Heal Sequence (3 Stages: 1. KFC Basket +40 HP, 2. Shafa Drink +15 HP, 3. Teriyaki Sauce +35 HP -> -15 HP Vomit)
func _trigger_enemy_heal() -> void:
	current_phase = BattlePhase.KFC_HEAL
	var stage = jamal_heal_stage
	jamal_heal_stage += 1
	
	if flavor_label: flavor_label.visible = false
	var e_pos = enemy_sprite_node.position if enemy_sprite_node else box_default_pos + Vector2(box_default_size.x / 2.0, -110)
	var max_enemy_hp = current_enemy.max_hp if current_enemy else 80
	
	match stage:
		0:
			# 1. KFC Chicken Basket: +40 HP
			var heal_amt = 40
			enemy_current_hp = mini(enemy_current_hp + heal_amt, max_enemy_hp)
			_update_enemy_sprite()
			
			var kfc = Sprite2D.new()
			kfc.texture = kfc_bucket_tex if kfc_bucket_tex else null
			kfc.scale = Vector2(0.24, 0.24)
			kfc.position = Vector2(e_pos.x, -50)
			add_child(kfc)
			
			var drop_tw = create_tween()
			drop_tw.tween_property(kfc, "position:y", e_pos.y + 10, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			await drop_tw.finished
			
			damage_label.text = "+" + str(heal_amt)
			damage_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.2, 1))
			damage_label.position = e_pos + Vector2(-30, -80)
			damage_label.visible = true
			
			var kfc_quotes = ["Как в старые добрые!", "По сравнению с Уральском тут готовят быстро!"]
			speech_bubble_label.text = kfc_quotes.pick_random()
			speech_bubble_panel.position = e_pos + Vector2(80, -60)
			speech_bubble_panel.visible = true
			
			await get_tree().create_timer(1.8).timeout
			damage_label.visible = false
			damage_label.add_theme_color_override("font_color", Color(1, 0.1, 0.1, 1))
			speech_bubble_panel.visible = false
			
			var fade_kfc = create_tween()
			fade_kfc.tween_property(kfc, "modulate:a", 0.0, 0.4)
			fade_kfc.chain().tween_callback(kfc.queue_free)
			await fade_kfc.finished
			
			for lbl in option_labels: lbl.visible = false
			if menu_soul: menu_soul.visible = false
			if flavor_label:
				flavor_label.visible = true
				flavor_label.text = "* Джамал заточил баскет курочки из KFC (+40 ОЗ)!\n* Он сыт и пропускает ход."
				
			await get_tree().create_timer(2.2).timeout
			_close_submenu()
			
		1:
			# 2. Shafa Drink: +15 HP
			var heal_amt = 15
			enemy_current_hp = mini(enemy_current_hp + heal_amt, max_enemy_hp)
			_update_enemy_sprite()
			
			var drink = Sprite2D.new()
			drink.texture = shafa_drink_tex if shafa_drink_tex else null
			drink.scale = Vector2(0.20, 0.20)
			drink.position = Vector2(e_pos.x, -50)
			add_child(drink)
			
			var drop_tw = create_tween()
			drop_tw.tween_property(drink, "position:y", e_pos.y + 10, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			await drop_tw.finished
			
			damage_label.text = "+" + str(heal_amt)
			damage_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.2, 1))
			damage_label.position = e_pos + Vector2(-30, -80)
			damage_label.visible = true
			
			var shafa_quotes = ["Газированный гранатовый напиток Shafa!", "Освежает перед боем!"]
			speech_bubble_label.text = shafa_quotes.pick_random()
			speech_bubble_panel.position = e_pos + Vector2(80, -60)
			speech_bubble_panel.visible = true
			
			await get_tree().create_timer(1.8).timeout
			damage_label.visible = false
			damage_label.add_theme_color_override("font_color", Color(1, 0.1, 0.1, 1))
			speech_bubble_panel.visible = false
			
			var fade_drink = create_tween()
			fade_drink.tween_property(drink, "modulate:a", 0.0, 0.4)
			fade_drink.chain().tween_callback(drink.queue_free)
			await fade_drink.finished
			
			for lbl in option_labels: lbl.visible = false
			if menu_soul: menu_soul.visible = false
			if flavor_label:
				flavor_label.visible = true
				flavor_label.text = "* Джамал выпил баночку гранатовой газировки Shafa (+15 ОЗ)!\n* Он освежился и пропускает ход."
				
			await get_tree().create_timer(2.2).timeout
			_close_submenu()
			
		2:
			# 3. Heinz Teriyaki Sauce: +35 HP then Vomit -15 HP!
			var heal_amt = 35
			enemy_current_hp = mini(enemy_current_hp + heal_amt, max_enemy_hp)
			_update_enemy_sprite()
			
			var sauce = Sprite2D.new()
			sauce.texture = teriyaki_sauce_tex if teriyaki_sauce_tex else null
			sauce.scale = Vector2(0.14, 0.14)
			sauce.position = Vector2(e_pos.x, -50)
			add_child(sauce)
			
			var drop_tw = create_tween()
			drop_tw.tween_property(sauce, "position:y", e_pos.y + 10, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			await drop_tw.finished
			
			# Step 1: Green +35 heal
			damage_label.text = "+" + str(heal_amt)
			damage_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.2, 1))
			damage_label.position = e_pos + Vector2(-30, -80)
			damage_label.visible = true
			
			speech_bubble_label.text = "О, соус терияки Heinz! За свои деньги неплохо..."
			speech_bubble_panel.position = e_pos + Vector2(80, -60)
			speech_bubble_panel.visible = true
			
			await get_tree().create_timer(1.4).timeout
			
			var fade_sauce = create_tween()
			fade_sauce.tween_property(sauce, "modulate:a", 0.0, 0.3)
			fade_sauce.chain().tween_callback(sauce.queue_free)
			
			# Step 2: Nausea & Vomit -15 HP
			_update_enemy_sprite("vomit")
			if enemy_sprite_node:
				var tw_shk = create_tween().set_loops(3)
				tw_shk.tween_property(enemy_sprite_node, "position:x", e_pos.x - 4, 0.06)
				tw_shk.tween_property(enemy_sprite_node, "position:x", e_pos.x + 4, 0.06)
			
			enemy_current_hp = maxi(enemy_current_hp - 15, 1)
			damage_label.text = "-15"
			damage_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2, 1))
			
			speech_bubble_label.text = "Оу... бэээ... что-то мне нехорошо..."
			
			await get_tree().create_timer(2.0).timeout
			damage_label.visible = false
			speech_bubble_panel.visible = false
			_update_enemy_sprite() # Return to normal/hurt
			
			for lbl in option_labels: lbl.visible = false
			if menu_soul: menu_soul.visible = false
			if flavor_label:
				flavor_label.visible = true
				flavor_label.text = "* Джамал выпил соус Терияки: +35 ОЗ...\n* ...но соус оказался ядрёным! Джамала стошнило: -15 ОЗ!\n* (Итог: +20 ОЗ). Он вытирает рот и пропускает ход."
				
			await get_tree().create_timer(2.4).timeout
			_close_submenu()

func _start_dodge_turn() -> void:
	current_phase = BattlePhase.DODGE_PHASE
	if flavor_label: flavor_label.visible = false
	attack_timer_total = 0.0
	
	# GRAND FINAL BATTLE TRIGGER: HP <= 7 (Radiance Jamal)
	if enemy_current_hp <= 7:
		_start_radiance_final_battle()
		return
		
	var pattern = current_attack_pattern % 9 # Patterns 0..8 (Reaper, Purple, Green, etc.)
	current_attack_pattern += 1
	
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	
	var dodge_size = Vector2(box_default_size.y, box_default_size.y)
	var center_offset = (box_default_size.x - dodge_size.x) / 2.0
	var dodge_pos = box_default_pos + Vector2(center_offset, 0)
	
	# Reaper pattern expands the dodge arena in 2x size!
	if pattern == 6:
		dodge_size = Vector2(420, 260)
		dodge_pos = box_default_pos + Vector2((box_default_size.x - dodge_size.x) / 2.0, (box_default_size.y - dodge_size.y) / 2.0)
	# Purple Grape Typing pattern expands arena width
	elif pattern == 7:
		dodge_size = Vector2(360, 250)
		dodge_pos = box_default_pos + Vector2((box_default_size.x - dodge_size.x) / 2.0, (box_default_size.y - dodge_size.y) / 2.0)
	# Minecraft Green Soul Shield pattern
	elif pattern == 8:
		dodge_size = Vector2(250, 250)
		dodge_pos = box_default_pos + Vector2((box_default_size.x - dodge_size.x) / 2.0, (box_default_size.y - dodge_size.y) / 2.0)
	# Yellow Soul Target Shooting pattern
	elif pattern == 9:
		dodge_size = Vector2(320, 240)
		dodge_pos = box_default_pos + Vector2((box_default_size.x - dodge_size.x) / 2.0, (box_default_size.y - dodge_size.y) / 2.0)
		
	start_dodge_phase(dodge_size, dodge_pos)
	
	if menu_soul:
		menu_soul.visible = true
		menu_soul.position = dodge_pos + dodge_size / 2.0
		menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)
		
	_clear_bullets()
	
	match pattern:
		0: _pattern_falling_bottles(dodge_pos, dodge_size)
		1: _pattern_bottle_smash_shards(dodge_pos, dodge_size)
		2: _pattern_rising_cola_bubbles(dodge_pos, dodge_size)
		3: _pattern_hollow_knight_blast(dodge_pos, dodge_size)
		4: _pattern_bats_swarm(dodge_pos, dodge_size)
		5: _pattern_bmw_drift(dodge_pos, dodge_size)
		6: _pattern_reaper_blossom(dodge_pos, dodge_size)
		7: _pattern_purple_grape_typing(dodge_pos, dodge_size)
		8: _pattern_green_shield_minecraft(dodge_pos, dodge_size)
		
	var attack_dur = 6.0
	if pattern == 6: attack_dur = 7.0
	elif pattern == 7: attack_dur = 9.0
	elif pattern == 8: attack_dur = 20.0
	elif pattern == 5: attack_dur = 2.5 + (1 + int(enrage * 4.0)) * 1.5
	
	await get_tree().create_timer(attack_dur).timeout
	if current_phase != BattlePhase.DODGE_PHASE: return
	
	_clear_bullets()
	_stop_all_sfx()
	end_dodge_phase()
	await get_tree().create_timer(0.5).timeout
	if current_phase != BattlePhase.GAME_OVER:
		_close_submenu()

# Pattern 1: Falling and Spinning Coke Bottles (Scales with HP)
func _pattern_falling_bottles(d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("bottle_fall")
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var bottle_count = 12 + int(enrage * 12)
	var interval = lerpf(0.35, 0.18, enrage)
	
	for i in range(bottle_count):
		if current_phase != BattlePhase.DODGE_PHASE: return
		await get_tree().create_timer(interval).timeout
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		var bullet = Sprite2D.new()
		bullet.texture = coke_bottle_tex if coke_bottle_tex else null
		bullet.scale = Vector2(0.28, 0.28)
		
		var spawn_x = d_pos.x + randf_range(15, d_size.x - 15)
		var b_pos = Vector2(spawn_x, d_pos.y - 10)
		var v_spd = randf_range(140.0 + enrage * 50.0, 190.0 + enrage * 80.0)
		var b_vel = Vector2(randf_range(-45.0, 45.0), v_spd)
		var rot_spd = randf_range(-5.0, 5.0)
		
		bullet.position = b_pos
		bullet_container.add_child(bullet)
		active_bullets.append(bullet)
		bullet_velocities.append(b_vel)
		bullet_rot_speeds.append(rot_spd)
		bullet_types.append("bottle")

# Pattern 2: Rapid Bottle Smash & Shard Explosions (Scales with HP)
func _pattern_bottle_smash_shards(d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("bottle_smash")
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var total_drops = 7 + int(enrage * 5)
	var smash_shards = 5 + int(enrage * 3)
	
	for drop_count in range(total_drops):
		if current_phase != BattlePhase.DODGE_PHASE: return
		await get_tree().create_timer(lerpf(0.15, 0.08, enrage)).timeout
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		var smash_bottle = Sprite2D.new()
		smash_bottle.texture = coke_bottle_tex if coke_bottle_tex else null
		smash_bottle.scale = Vector2(0.30, 0.30)
		var drop_x = d_pos.x + randf_range(25, d_size.x - 25)
		smash_bottle.position = Vector2(drop_x, d_pos.y - 15)
		bullet_container.add_child(smash_bottle)
		
		active_bullets.append(smash_bottle)
		bullet_velocities.append(Vector2.ZERO)
		bullet_rot_speeds.append(0.0)
		bullet_types.append("bottle")
		
		var target_y = d_pos.y + d_size.y - 15
		var tween = create_tween()
		var fall_dur = lerpf(0.5, 0.32, enrage)
		tween.tween_property(smash_bottle, "position:y", target_y, fall_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tween.finished
		
		var b_idx = active_bullets.find(smash_bottle)
		if b_idx != -1:
			active_bullets.remove_at(b_idx)
			bullet_velocities.remove_at(b_idx)
			bullet_rot_speeds.remove_at(b_idx)
			bullet_types.remove_at(b_idx)
		if is_instance_valid(smash_bottle):
			smash_bottle.queue_free()
		
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		if coke_splash_tex:
			var splash = Sprite2D.new()
			splash.texture = coke_splash_tex
			splash.scale = Vector2(0.28, 0.28)
			splash.position = Vector2(drop_x, target_y)
			bullet_container.add_child(splash)
			var s_tween = create_tween()
			s_tween.tween_property(splash, "modulate:a", 0.0, 0.35)
			s_tween.chain().tween_callback(splash.queue_free)
			
		for s in range(smash_shards):
			var shard = ColorRect.new()
			shard.size = Vector2(7, 7)
			shard.color = Color(0.9, 0.95, 1.0, 1)
			shard.position = Vector2(drop_x, target_y - 8)
			bullet_container.add_child(shard)
			active_bullets.append(shard)
			
			var h_speed = randf_range(-170.0, 170.0)
			var v_speed = -randf_range(180.0, 300.0)
			bullet_velocities.append(Vector2(h_speed, v_speed))
			bullet_rot_speeds.append(randf_range(-8.0, 8.0))
			bullet_types.append("shard")
			
		await get_tree().create_timer(lerpf(0.45, 0.25, enrage)).timeout

# Pattern 3: Rising Soda Liquid & Floating Bubbles (Scales with HP)
func _pattern_rising_cola_bubbles(d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("bubble")
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var liquid_h = 35.0 + enrage * 25.0
	
	var liquid = ColorRect.new()
	liquid.color = Color(0.25, 0.1, 0.05, 0.85)
	liquid.position = Vector2(d_pos.x + 4, d_pos.y + d_size.y - 4)
	liquid.size = Vector2(d_size.x - 8, 4)
	bullet_container.add_child(liquid)
	active_bullets.append(liquid)
	bullet_velocities.append(Vector2.ZERO)
	bullet_rot_speeds.append(0.0)
	bullet_types.append("liquid")
	
	var tween = create_tween()
	tween.tween_property(liquid, "position:y", d_pos.y + d_size.y - liquid_h, 1.0)
	tween.parallel().tween_property(liquid, "size:y", liquid_h - 4, 1.0)
	
	var bubble_count = 12 + int(enrage * 14)
	var interval = lerpf(0.25, 0.12, enrage)
	
	for b in range(bubble_count):
		if current_phase != BattlePhase.DODGE_PHASE: return
		await get_tree().create_timer(interval).timeout
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		var bubble = Sprite2D.new()
		bubble.texture = coke_bubble_tex if coke_bubble_tex else null
		bubble.scale = Vector2(0.25, 0.25)
		var b_x = d_pos.x + randf_range(15, d_size.x - 15)
		bubble.position = Vector2(b_x, d_pos.y + d_size.y - (liquid_h - 5.0))
		bullet_container.add_child(bubble)
		active_bullets.append(bubble)
		bullet_velocities.append(Vector2(0, -randf_range(70.0 + enrage * 30.0, 120.0 + enrage * 40.0)))
		bullet_rot_speeds.append(0.0)
		bullet_types.append("bubble")

# Pattern 4: Hollow Knight Spirit Blast (Scales with HP - Up to 10 shots)
func _pattern_hollow_knight_blast(d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("hollow_knight")
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var blast_count = 5 + int(enrage * 5)
	
	for count in range(blast_count):
		if current_phase != BattlePhase.DODGE_PHASE: return
		await get_tree().create_timer(lerpf(0.15, 0.06, enrage)).timeout
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		var is_left = (randi() % 2 == 0)
		var soul_y = menu_soul.position.y if menu_soul else (d_pos.y + d_size.y / 2.0)
		var spawn_y = clampf(soul_y, d_pos.y + 25, d_pos.y + d_size.y - 25)
		var knight_x = (d_pos.x - 30) if is_left else (d_pos.x + d_size.x + 30)
		
		var knight = Sprite2D.new()
		knight.texture = hk_idle_tex if hk_idle_tex else null
		knight.scale = Vector2(0.24, 0.24)
		knight.flip_h = not is_left
		knight.position = Vector2(knight_x, spawn_y)
		bullet_container.add_child(knight)
		
		var tween = create_tween().set_loops(2)
		var flash_dur = lerpf(0.08, 0.04, enrage)
		tween.tween_property(knight, "modulate", Color(2, 2, 2, 1), flash_dur)
		tween.tween_property(knight, "modulate", Color(1, 1, 1, 1), flash_dur)
		await tween.finished
		
		if not is_instance_valid(knight) or current_phase != BattlePhase.DODGE_PHASE: return
		
		if hk_cast_tex: knight.texture = hk_cast_tex
		
		var blast = Sprite2D.new()
		blast.texture = hk_blast_tex if hk_blast_tex else null
		blast.scale = Vector2(0.24, 0.24)
		blast.flip_h = not is_left
		blast.position = Vector2(knight_x + (30 if is_left else -30), spawn_y)
		bullet_container.add_child(blast)
		active_bullets.append(blast)
		
		var blast_spd = (400.0 + enrage * 150.0) if is_left else -(400.0 + enrage * 150.0)
		bullet_velocities.append(Vector2(blast_spd, 0))
		bullet_rot_speeds.append(0.0)
		bullet_types.append("hk_blast")
		
		var fade = create_tween()
		fade.tween_property(knight, "modulate:a", 0.0, 0.25)
		fade.chain().tween_callback(knight.queue_free)
		
		await get_tree().create_timer(lerpf(0.85, 0.35, enrage)).timeout

# Pattern 5: White Bats Swarm
func _pattern_bats_swarm(d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("bats")
	for b in range(5):
		if current_phase != BattlePhase.DODGE_PHASE: return
		await get_tree().create_timer(0.6).timeout
		if current_phase != BattlePhase.DODGE_PHASE: return
		
		var bat = Sprite2D.new()
		bat.texture = bat_tex1 if bat_tex1 else null
		bat.scale = Vector2(0.18, 0.18)
		
		var side = randi() % 4
		var spawn_pos = Vector2.ZERO
		var spawn_dist = 50.0
		match side:
			0: spawn_pos = Vector2(d_pos.x + randf_range(10, d_size.x - 10), d_pos.y - spawn_dist)
			1: spawn_pos = Vector2(d_pos.x + randf_range(10, d_size.x - 10), d_pos.y + d_size.y + spawn_dist)
			2: spawn_pos = Vector2(d_pos.x - spawn_dist, d_pos.y + randf_range(10, d_size.y - 10))
			3: spawn_pos = Vector2(d_pos.x + d_size.x + spawn_dist, d_pos.y + randf_range(10, d_size.y - 10))
			
		bat.position = spawn_pos
		bullet_container.add_child(bat)
		active_bullets.append(bat)
		bullet_velocities.append(Vector2.ZERO)
		bullet_rot_speeds.append(0.0)
		bullet_types.append("bat")

# Pattern 6: BMW M3 GTR Drifting Attack (Scales up to 5 laps)
func _pattern_bmw_drift(d_pos: Vector2, d_size: Vector2) -> void:
	if current_phase != BattlePhase.DODGE_PHASE: return
	play_sfx("bmw_drift")
	
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var max_laps = 1 + int(enrage * 4.0)
	
	var car = Sprite2D.new()
	car.texture = bmw_car_tex if bmw_car_tex else null
	car.scale = Vector2(0.24, 0.24)
	car.position = Vector2(d_pos.x - 35, d_pos.y + d_size.y / 2.0)
	bullet_container.add_child(car)
	active_bullets.append(car)
	bullet_velocities.append(Vector2.ZERO)
	bullet_rot_speeds.append(0.0)
	bullet_types.append("car")
	
	for lap in range(max_laps):
		if not is_instance_valid(car) or current_phase != BattlePhase.DODGE_PHASE: break
		
		var target1 = menu_soul.position if menu_soul else (d_pos + d_size / 2.0)
		car.look_at(target1)
		var charge_dur = lerpf(1.1, 0.65, enrage)
		var tw1 = create_tween()
		tw1.tween_property(car, "position", target1 + Vector2(40, 0), charge_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw1.finished
		
		if not is_instance_valid(car) or current_phase != BattlePhase.DODGE_PHASE: break
		
		# Skid marks decal
		if bmw_drift_tex:
			var skid = Sprite2D.new()
			skid.texture = bmw_drift_tex
			skid.scale = Vector2(0.22, 0.22)
			skid.position = car.position
			skid.rotation = car.rotation
			bullet_container.add_child(skid)
			var s_tw = create_tween()
			s_tw.tween_property(skid, "modulate:a", 0.0, 1.5)
			s_tw.chain().tween_callback(skid.queue_free)
			
		await get_tree().create_timer(lerpf(0.25, 0.12, enrage)).timeout
		if not is_instance_valid(car) or current_phase != BattlePhase.DODGE_PHASE: break
		
		var target2 = menu_soul.position if menu_soul else (d_pos + d_size / 2.0)
		car.look_at(target2)
		var exit_pos = target2 + (target2 - car.position).normalized() * 320.0
		var tw2 = create_tween()
		var drift_dur = lerpf(1.2, 0.7, enrage)
		tw2.tween_property(car, "position", exit_pos, drift_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw2.finished
		
		# Reposition from outside if more laps remain
		if lap < max_laps - 1:
			var side = randi() % 4
			match side:
				0: car.position = Vector2(d_pos.x + randf_range(20, d_size.x - 20), d_pos.y - 40)
				1: car.position = Vector2(d_pos.x + randf_range(20, d_size.x - 20), d_pos.y + d_size.y + 40)
				2: car.position = Vector2(d_pos.x - 40, d_pos.y + randf_range(20, d_size.y - 20))
				3: car.position = Vector2(d_pos.x + d_size.x + 40, d_pos.y + randf_range(20, d_size.y - 20))
			await get_tree().create_timer(0.15).timeout
			
	var c_idx = active_bullets.find(car)
	if c_idx != -1:
		active_bullets.remove_at(c_idx)
		bullet_velocities.remove_at(c_idx)
		bullet_rot_speeds.remove_at(c_idx)
		bullet_types.remove_at(c_idx)
	if is_instance_valid(car): car.queue_free()

# Pattern 7: Reaper Death Blossom Attack ("Die! Die! Die!") with rapid sprite animation
func _pattern_reaper_blossom(d_pos: Vector2, d_size: Vector2) -> void:
	if current_phase != BattlePhase.DODGE_PHASE: return
	play_sfx("reaper_ult")
	
	var center_arena = d_pos + d_size / 2.0
	
	var reaper = Sprite2D.new()
	if not reaper_frames.is_empty():
		reaper.texture = reaper_frames[1] # Front facing (reaper_f2)
	reaper.scale = Vector2(0.24, 0.24)
	reaper.position = center_arena
	bullet_container.add_child(reaper)
	
	# Telegraph: Flashes white 3 times
	var tw_flash = create_tween().set_loops(3)
	tw_flash.tween_property(reaper, "modulate", Color(2.5, 2.5, 2.5, 1), 0.1)
	tw_flash.tween_property(reaper, "modulate", Color(1, 1, 1, 1), 0.1)
	await tw_flash.finished
	
	if not is_instance_valid(reaper) or current_phase != BattlePhase.DODGE_PHASE: return
	
	var reaper_text = Label.new()
	reaper_text.text = "DIE! DIE! DIE!"
	reaper_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reaper_text.position = center_arena + Vector2(-80, -70)
	reaper_text.size = Vector2(160, 30)
	reaper_text.add_theme_color_override("font_color", Color(1, 0.1, 0.1, 1))
	if font_res:
		reaper_text.add_theme_font_override("font", font_res)
		reaper_text.add_theme_font_size_override("font_size", 20)
	bullet_container.add_child(reaper_text)
	
	# Extra 0.5s pause before firing
	await get_tree().create_timer(0.5).timeout
	if not is_instance_valid(reaper) or current_phase != BattlePhase.DODGE_PHASE: return
	
	# Sequence of frame indices to cycle through 360-degree rotation (0: f1, 1: f2, 2: f3, 3: f4, 4: f5, 5: f6)
	var anim_sequence = [1, 5, 2, 4, 3, 0, 4]
	var base_angle = 0.0
	
	for volley in range(24):
		if not is_instance_valid(reaper) or current_phase != BattlePhase.DODGE_PHASE: break
		await get_tree().create_timer(0.12).timeout
		if not is_instance_valid(reaper) or current_phase != BattlePhase.DODGE_PHASE: break
		
		# Rapidly cycle sprite poses to animate spinning!
		if not reaper_frames.is_empty():
			var frame_idx = anim_sequence[volley % anim_sequence.size()]
			if frame_idx < reaper_frames.size():
				reaper.texture = reaper_frames[frame_idx]
				
		base_angle += 0.35
		
		# Shoot 4 bullets in a cross that spirals with each volley
		for k in range(4):
			var angle = base_angle + k * (TAU / 4.0)
			var bullet = Sprite2D.new()
			bullet.texture = reaper_bullet_tex if reaper_bullet_tex else null
			bullet.scale = Vector2(0.16, 0.16)
			bullet.position = center_arena + Vector2(cos(angle), sin(angle)) * 24.0
			bullet.rotation = angle
			bullet_container.add_child(bullet)
			active_bullets.append(bullet)
			
			var spd = 190.0
			bullet_velocities.append(Vector2(cos(angle), sin(angle)) * spd)
			bullet_rot_speeds.append(0.0)
			bullet_types.append("reaper_bullet")
			
	if is_instance_valid(reaper):
		var fade = create_tween()
		fade.tween_property(reaper, "modulate:a", 0.0, 0.4)
		fade.chain().tween_callback(reaper.queue_free)

# Pattern 8: Purple Soul Grape Typing Rush (Bomber on top, typing to pull soul downwards)
func _pattern_purple_grape_typing(d_pos: Vector2, d_size: Vector2) -> void:
	if current_phase != BattlePhase.DODGE_PHASE: return
	is_purple_soul_active = true
	current_purple_lane = 1
	
	play_sfx("bubble")
	
	# Grape juice flood transition
	var juice_overlay = ColorRect.new()
	juice_overlay.color = Color(0.55, 0.12, 0.75, 0.0)
	juice_overlay.size = d_size - Vector2(8, 8)
	juice_overlay.position = d_pos + Vector2(4, 4)
	bullet_container.add_child(juice_overlay)
	
	var tw_juice = create_tween()
	tw_juice.tween_property(juice_overlay, "color:a", 0.85, 0.35)
	await tw_juice.finished
	
	if current_phase != BattlePhase.DODGE_PHASE: return
	
	# Soul turns PURPLE!
	if menu_soul:
		menu_soul.modulate = Color(0.85, 0.3, 0.95, 1)
		
	_show_soul_mode_hint("Двигайся на стрелочки влево/вправо, печатай чтобы не взорваться!", Color(0.9, 0.4, 1.0, 1.0), d_pos, d_size, 2.6)
		
	# Draw 3 vertical purple glowing strings
	purple_lane_x = [
		d_pos.x + d_size.x * 0.22,
		d_pos.x + d_size.x * 0.50,
		d_pos.x + d_size.x * 0.78
	]
	
	for lx in purple_lane_x:
		var string_line = ColorRect.new()
		string_line.color = Color(0.75, 0.25, 0.9, 0.6)
		string_line.size = Vector2(3, d_size.y - 8)
		string_line.position = Vector2(lx - 1.5, d_pos.y + 4)
		bullet_container.add_child(string_line)
		
	var tw_fade_juice = create_tween()
	tw_fade_juice.tween_property(juice_overlay, "color:a", 0.0, 0.3)
	tw_fade_juice.chain().tween_callback(juice_overlay.queue_free)
	
	# Spawn Bomber Character at top
	var bomber = Sprite2D.new()
	bomber.texture = bomber_tex if bomber_tex else null
	bomber.scale = Vector2(0.20, 0.20)
	bomber.position = Vector2(d_pos.x + d_size.x / 2.0, d_pos.y + 24)
	bullet_container.add_child(bomber)
	active_bullets.append(bomber)
	bullet_velocities.append(Vector2.ZERO)
	bullet_rot_speeds.append(0.0)
	bullet_types.append("bomber")
	
	# Telegraph bounce for bomber
	var tw_bomber = create_tween().set_loops(4)
	tw_bomber.tween_property(bomber, "scale", Vector2(0.22, 0.22), 0.12)
	tw_bomber.tween_property(bomber, "scale", Vector2(0.20, 0.20), 0.12)
	
	# Position soul in center lane near bottom
	if menu_soul:
		menu_soul.position = Vector2(purple_lane_x[1], d_pos.y + d_size.y - 35)
		
	# Show Typing UI above arena
	if typing_ui_panel:
		typing_ui_panel.position = Vector2(d_pos.x + (d_size.x - 300) / 2.0, d_pos.y - 75)
		typing_ui_panel.visible = true
		_set_next_typing_word()
		
	# Spawn falling grape obstacles along the strings
	var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
	var drop_count = 12 + int(enrage * 6)
	var interval = lerpf(0.75, 0.45, enrage)
	
	for drop_i in range(drop_count):
		if current_phase != BattlePhase.DODGE_PHASE: break
		await get_tree().create_timer(interval).timeout
		if current_phase != BattlePhase.DODGE_PHASE: break
		
		# Pick 1 random lane to drop grape bullets
		var chosen_lane = randi() % 3
		var bullet = Sprite2D.new()
		bullet.texture = coke_bubble_tex if coke_bubble_tex else null
		bullet.scale = Vector2(0.24, 0.24)
		bullet.modulate = Color(0.85, 0.2, 0.9, 1) # Purple grape bubble
		bullet.position = Vector2(purple_lane_x[chosen_lane], d_pos.y + 45)
		bullet_container.add_child(bullet)
		active_bullets.append(bullet)
		
		var spd = randf_range(80.0 + enrage * 25.0, 115.0 + enrage * 30.0)
		bullet_velocities.append(Vector2(0, spd))
		bullet_rot_speeds.append(0.0)
		bullet_types.append("grape")

# Pattern 9: Green Soul Minecraft Shield Defense (Drowned with tridents, Skeletons with bows, and Warden with Sonic Boom!)
func _pattern_green_shield_minecraft(d_pos: Vector2, d_size: Vector2) -> void:
	if current_phase != BattlePhase.DODGE_PHASE: return
	is_green_soul_active = true
	shield_dir = Vector2.UP
	
	# Jamal turns into Minecraft Steve!
	_update_enemy_sprite("steve")
	
	# Speech bubble
	if speech_bubble_panel and speech_bubble_label:
		speech_bubble_label.text = "Защищайся!"
		var enemy_pos = enemy_sprite_node.position if enemy_sprite_node else box_default_pos + Vector2(box_default_size.x / 2.0, -110)
		speech_bubble_panel.position = enemy_pos + Vector2(80, -60)
		speech_bubble_panel.visible = true
		speech_bubble_panel.scale = Vector2(0.6, 0.6)
		speech_bubble_panel.modulate.a = 1.0
		var tw_speech = create_tween()
		tw_speech.tween_property(speech_bubble_panel, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK)
		tw_speech.chain().tween_interval(1.0)
		tw_speech.chain().tween_property(speech_bubble_panel, "modulate:a", 0.0, 0.2)
		tw_speech.chain().tween_callback(func():
			speech_bubble_panel.visible = false
			speech_bubble_panel.modulate.a = 1.0
		)
		
	# Soul flashes and becomes PURE BRIGHT GREEN
	if menu_soul:
		menu_soul.position = d_pos + d_size / 2.0
		var tw_soul = create_tween().set_loops(3)
		tw_soul.tween_property(menu_soul, "modulate", Color(0.0, 1.0, 0.0, 1.0), 0.08)
		tw_soul.tween_property(menu_soul, "modulate", Color(1.0, 0.0, 0.0, 1.0), 0.08)
		await tw_soul.finished
		if menu_soul:
			menu_soul.modulate = Color(0.0, 1.0, 0.0, 1.0) # Solid bright green!
			
	_show_soul_mode_hint("Ты двигаться не можешь, зато есть щит!", Color(0.2, 1.0, 0.3, 1.0), d_pos, d_size, 2.6)
			
	if current_phase != BattlePhase.DODGE_PHASE: return
	
	# Create Wooden Shield sprite anchored to Soul
	shield_node = Sprite2D.new()
	shield_node.texture = mc_shield_tex if mc_shield_tex else null
	shield_node.scale = Vector2(0.12, 0.12)
	shield_node.z_index = 10
	bullet_container.add_child(shield_node)
	_update_shield_position()
	
	var soul_center = d_pos + d_size / 2.0
	
	# Sequence of 18 rapid, sequential attacks from 4 directions:
	# 0: UP (Drowned top), 1: RIGHT (Skeleton right), 2: DOWN (Drowned bottom), 3: LEFT (Skeleton left)
	var attack_sequence = [
		0, 1, 3, 2, 0, 1, 1, 3, 2, 0, 3, 1, 2, 0, 3, 2, 1, 0
	]
	
	for step in attack_sequence:
		if current_phase != BattlePhase.DODGE_PHASE: break
		
		var spawn_pos = Vector2.ZERO
		var vel = Vector2.ZERO
		var b_tex: Texture2D = null
		var b_scale = Vector2(0.18, 0.18)
		var b_rot = 0.0
		var b_type_name = "arrow"
		
		match step:
			0: # TOP -> Drowned throwing Trident downwards
				spawn_pos = Vector2(soul_center.x, d_pos.y - 10)
				vel = Vector2(0, 240.0)
				b_tex = mc_trident_tex
				b_rot = PI
				b_type_name = "trident"
				b_scale = Vector2(0.12, 0.12)
				
				# Flash Drowned mob at top
				var mob = Sprite2D.new()
				mob.texture = mc_drowned_tex
				mob.scale = Vector2(0.12, 0.12)
				mob.position = Vector2(soul_center.x, d_pos.y - 30)
				bullet_container.add_child(mob)
				var tw_m = create_tween()
				tw_m.tween_property(mob, "modulate:a", 0.0, 0.45)
				tw_m.chain().tween_callback(mob.queue_free)
				
			1: # RIGHT -> Skeleton shooting Arrow left
				spawn_pos = Vector2(d_pos.x + d_size.x + 10, soul_center.y)
				vel = Vector2(-240.0, 0)
				b_tex = mc_arrow_tex
				b_rot = PI
				b_type_name = "arrow"
				b_scale = Vector2(0.20, 0.20)
				
				# Flash Skeleton mob on right (facing left)
				var mob = Sprite2D.new()
				mob.texture = mc_skeleton_tex
				mob.scale = Vector2(0.16, 0.16)
				mob.flip_h = true
				mob.position = Vector2(d_pos.x + d_size.x + 30, soul_center.y)
				bullet_container.add_child(mob)
				var tw_m = create_tween()
				tw_m.tween_property(mob, "modulate:a", 0.0, 0.45)
				tw_m.chain().tween_callback(mob.queue_free)
				
			2: # DOWN -> Drowned throwing Trident upwards
				spawn_pos = Vector2(soul_center.x, d_pos.y + d_size.y + 10)
				vel = Vector2(0, -240.0)
				b_tex = mc_trident_tex
				b_rot = 0.0
				b_type_name = "trident"
				b_scale = Vector2(0.12, 0.12)
				
				# Flash Drowned mob at bottom
				var mob = Sprite2D.new()
				mob.texture = mc_drowned_tex
				mob.scale = Vector2(0.12, 0.12)
				mob.position = Vector2(soul_center.x, d_pos.y + d_size.y + 30)
				bullet_container.add_child(mob)
				var tw_m = create_tween()
				tw_m.tween_property(mob, "modulate:a", 0.0, 0.45)
				tw_m.chain().tween_callback(mob.queue_free)
				
			3: # LEFT -> Skeleton shooting Arrow right
				spawn_pos = Vector2(d_pos.x - 10, soul_center.y)
				vel = Vector2(240.0, 0)
				b_tex = mc_arrow_tex
				b_rot = 0.0
				b_type_name = "arrow"
				b_scale = Vector2(0.20, 0.20)
				
				# Flash Skeleton mob on left (facing right)
				var mob = Sprite2D.new()
				mob.texture = mc_skeleton_tex
				mob.scale = Vector2(0.16, 0.16)
				mob.position = Vector2(d_pos.x - 30, soul_center.y)
				bullet_container.add_child(mob)
				var tw_m = create_tween()
				tw_m.tween_property(mob, "modulate:a", 0.0, 0.45)
				tw_m.chain().tween_callback(mob.queue_free)
				
		var projectile = Sprite2D.new()
		projectile.texture = b_tex
		projectile.scale = b_scale
		projectile.position = spawn_pos
		projectile.rotation = b_rot
		bullet_container.add_child(projectile)
		active_bullets.append(projectile)
		bullet_velocities.append(vel)
		bullet_rot_speeds.append(0.0)
		bullet_types.append(b_type_name)
		
		# Rhythm interval between incoming shots (0.65s down to 0.48s)
		var gap = 0.65 - minf(float(attack_sequence.find(step)) * 0.012, 0.18)
		await get_tree().create_timer(gap).timeout
		if current_phase != BattlePhase.DODGE_PHASE: break
		
	# --- CLIMAX: THE WARDEN (SONIC BOOM) ---
	if current_phase != BattlePhase.DODGE_PHASE: return
	await get_tree().create_timer(0.35).timeout
	if current_phase != BattlePhase.DODGE_PHASE: return
	
	# Spawn Enormous Warden standing on Right (facing LEFT towards soul)
	var warden = Sprite2D.new()
	warden.texture = mc_warden_stand_tex if mc_warden_stand_tex else null
	warden.scale = Vector2(0.55, 0.55) # 2.5x larger!
	warden.flip_h = true
	warden.position = Vector2(d_pos.x + d_size.x + 85, soul_center.y)
	bullet_container.add_child(warden)
	
	# Screen rumble / shake
	var tw_w = create_tween().set_loops(2)
	tw_w.tween_property(warden, "position:x", d_pos.x + d_size.x + 80, 0.06)
	tw_w.tween_property(warden, "position:x", d_pos.x + d_size.x + 90, 0.06)
	
	await get_tree().create_timer(0.35).timeout
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(warden): return
	
	# Warden switches to BLAST charging pose
	if mc_warden_blast_tex:
		warden.texture = mc_warden_blast_tex
		
	await get_tree().create_timer(0.25).timeout
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(warden): return
	
	# Warden fires fast, massive Sonic Wave! (facing LEFT)
	var wave = Sprite2D.new()
	wave.texture = mc_sonic_wave_tex if mc_sonic_wave_tex else null
	wave.scale = Vector2(0.65, 0.65) # Enormous shockwave!
	wave.flip_h = true
	wave.position = Vector2(d_pos.x + d_size.x + 20, soul_center.y)
	bullet_container.add_child(wave)
	active_bullets.append(wave)
	bullet_velocities.append(Vector2(-360.0, 0)) # Fast flying left towards soul
	bullet_rot_speeds.append(0.0)
	bullet_types.append("sonic_wave")
	
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(warden):
		var tw_wf = create_tween()
		tw_wf.tween_property(warden, "modulate:a", 0.0, 0.4)
		tw_wf.chain().tween_callback(warden.queue_free)

# ══════════════════════════════════════════════════════════════════
#  GRAND FINAL BOSS: RADIANCE JAMAL (HP <= 7)
# ══════════════════════════════════════════════════════════════════

func _start_radiance_final_battle() -> void:
	if current_phase != BattlePhase.DODGE_PHASE: return
	is_radiance_final_phase = true
	final_phase_checkpoint_saved = true # Checkpoint unlocked for respawns!
	radiance_hits_received = 0
	radiance_current_stage = 1
	
	# Fullscreen arena expansion (covers almost the whole game window)
	var full_arena_size = Vector2(980, 500)
	var full_arena_pos = Vector2(86, 70)
	start_dodge_phase(full_arena_size, full_arena_pos, 0.8)
	
	_clear_bullets()
	_hide_buttons()
	if flavor_label: flavor_label.visible = false
	if damage_label: damage_label.visible = false
	for opt in option_labels:
		if opt: opt.visible = false
	if enemy_sprite_node: enemy_sprite_node.visible = false
	
	# Switch battle music to KokacolshikFinal (if file exists in music/ or audio/)
	var final_music_paths = [
		"res://music/KokacolshikFinal.mp3", "res://music/KokacolshikFinal.ogg", "res://music/KokacolshikFinal.wav",
		"res://audio/KokacolshikFinal.mp3", "res://audio/KokacolshikFinal.ogg", "res://audio/KokacolshikFinal.wav",
		"res://sounds/KokacolshikFinal.mp3", "res://sounds/KokacolshikFinal.ogg", "res://sounds/KokacolshikFinal.wav"
	]
	for m_path in final_music_paths:
		if ResourceLoader.exists(m_path):
			var final_stream = load(m_path)
			if music_player and final_stream:
				music_player.stream = final_stream
				music_player.play()
			break
			
	# Transition Screen Flash
	var flash_rect = ColorRect.new()
	flash_rect.size = Vector2(1152, 648)
	flash_rect.position = Vector2.ZERO
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.z_index = 60
	add_child(flash_rect)
	
	var tw_f = create_tween()
	tw_f.tween_property(flash_rect, "color:a", 0.9, 0.4)
	tw_f.tween_property(flash_rect, "color:a", 0.0, 0.5)
	tw_f.chain().tween_callback(flash_rect.queue_free)
	
	# Clean up any previously existing Radiance node
	if radiance_node and is_instance_valid(radiance_node):
		radiance_node.queue_free()
		radiance_node = null
		
	# Spawn Radiance Jamal Boss
	radiance_node = Sprite2D.new()
	radiance_node.texture = jamal_radiance_tex if jamal_radiance_tex else (current_enemy.sprite if current_enemy else null)
	radiance_node.scale = Vector2(0.38, 0.38) # Majestic huge boss
	radiance_node.position = Vector2(full_arena_pos.x + full_arena_size.x / 2.0, full_arena_pos.y + 115)
	radiance_node.z_index = 10
	bullet_container.add_child(radiance_node)
	radiance_face_area = radiance_node.position + Vector2(0, -45)
	
	# Yellow Soul Mode Setup
	is_yellow_soul_active = true
	if menu_soul:
		menu_soul.visible = true
		menu_soul.z_index = 50
		menu_soul.scale = Vector2(1.5, 1.5)
		if ResourceLoader.exists("res://sprites/general/soul_white.png"):
			menu_soul.texture = load("res://sprites/general/soul_white.png")
		menu_soul.position = Vector2(full_arena_pos.x + full_arena_size.x / 2.0, full_arena_pos.y + full_arena_size.y - 45)
		menu_soul.rotation = PI
		menu_soul.modulate = Color(1.0, 0.95, 0.2, 1.0)
		
	_show_soul_mode_hint("СТРЕЛЯЙ В ЛИЦО ЛУЧЕЗАРНОСТИ НА Z!", Color(1.0, 0.9, 0.2, 1.0), full_arena_pos, full_arena_size, 3.2)
	
	# Radiance Dialogue speech
	if speech_bubble_panel and speech_bubble_label:
		speech_bubble_label.text = "ТЫ ДУМАЛ ЭТО ВСЁ?! ВОССИЯЙ!"
		speech_bubble_panel.position = radiance_node.position + Vector2(100, -70)
		speech_bubble_panel.visible = true
		speech_bubble_panel.scale = Vector2(0.7, 0.7)
		var tw_sp = create_tween()
		tw_sp.tween_property(speech_bubble_panel, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK)
		tw_sp.chain().tween_interval(1.5)
		tw_sp.chain().tween_property(speech_bubble_panel, "modulate:a", 0.0, 0.3)
		tw_sp.chain().tween_callback(func():
			speech_bubble_panel.visible = false
			speech_bubble_panel.modulate.a = 1.0
		)
		
	# Start Stage 1 (Hits 0 -> 40)
	await _run_radiance_stage_attacks(1, full_arena_pos, full_arena_size)
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(radiance_node): return
	
	# Phase 2: Climb Phase 1 (Blue Soul Platforms to chase fleeing Radiance)
	current_hp = max_hp # Heal to 50 HP!
	_update_hp_visuals()
	play_sfx("heal")
	await _run_radiance_climb_phase(1, full_arena_pos, full_arena_size)
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(radiance_node): return
	
	# Phase 3: Start Stage 2 (Hits 40 -> 65)
	current_hp = max_hp # Heal to 50 HP!
	_update_hp_visuals()
	play_sfx("heal")
	radiance_current_stage = 2
	await _run_radiance_stage_attacks(2, full_arena_pos, full_arena_size)
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(radiance_node): return
	
	# Phase 4: Climb Phase 2 (Harder Blue Soul Platforms)
	current_hp = max_hp # Heal to 50 HP!
	_update_hp_visuals()
	play_sfx("heal")
	await _run_radiance_climb_phase(2, full_arena_pos, full_arena_size)
	if current_phase != BattlePhase.DODGE_PHASE or not is_instance_valid(radiance_node): return
	
	# Phase 5: Start Stage 3 (Hits 65 -> 80 Climax)
	current_hp = max_hp # Heal to 50 HP!
	_update_hp_visuals()
	play_sfx("heal")
	radiance_current_stage = 3
	await _run_radiance_stage_attacks(3, full_arena_pos, full_arena_size)
	if current_phase != BattlePhase.DODGE_PHASE: return
	
	# --- RADIANCE FINAL DEFEAT SHATTER ---
	_clear_bullets()
	_stop_all_sfx()
	play_sfx("bottle_smash")
	
	# Dramatic blinding white explosion
	var defeat_flash = ColorRect.new()
	defeat_flash.size = Vector2(1152, 648)
	defeat_flash.color = Color(1, 1, 1, 0)
	defeat_flash.z_index = 90
	add_child(defeat_flash)
	
	var tw_df = create_tween()
	tw_df.tween_property(defeat_flash, "color:a", 1.0, 0.6)
	tw_df.chain().tween_interval(0.4)
	tw_df.chain().tween_property(defeat_flash, "color:a", 0.0, 0.8)
	tw_df.chain().tween_callback(defeat_flash.queue_free)
	
	is_radiance_final_phase = false
	enemy_current_hp = 1
	is_spareable = true
	
	# Return to standard box and reveal surrender Jamal
	end_dodge_phase()
	if enemy_sprite_node:
		enemy_sprite_node.visible = true
		_update_enemy_sprite("surrender")
		
	if flavor_label:
		flavor_label.visible = true
		flavor_label.text = "* Лучезарность повержена!\n* Джамал полностью выдохся (1 ОЗ).\n* Вы можете пощадить его или нанести последний удар."
		
	await get_tree().create_timer(1.2).timeout
	if current_phase != BattlePhase.GAME_OVER:
		_close_submenu()

func _on_radiance_face_hit() -> void:
	if not is_instance_valid(radiance_node): return
	radiance_hits_received += 1
	play_sfx("sound_to_dmg_Jamal_1")
	
	# Flash Radiance Face Red
	var tw_h = create_tween()
	tw_h.tween_property(radiance_node, "modulate", Color(2.5, 0.4, 0.4, 1.0), 0.05)
	tw_h.tween_property(radiance_node, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.05)
	
	# Display floating hit count indicator
	var hit_lbl = Label.new()
	hit_lbl.text = str(radiance_hits_received) + "/80"
	hit_lbl.position = radiance_face_area + Vector2(-30, -50)
	hit_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.3, 1.0))
	if font_res:
		hit_lbl.add_theme_font_override("font", font_res)
		hit_lbl.add_theme_font_size_override("font_size", 14)
	bullet_container.add_child(hit_lbl)
	
	var tw_l = create_tween()
	tw_l.tween_property(hit_lbl, "position:y", hit_lbl.position.y - 20.0, 0.35)
	tw_l.parallel().tween_property(hit_lbl, "modulate:a", 0.0, 0.35)
	tw_l.chain().tween_callback(hit_lbl.queue_free)

func _run_radiance_stage_attacks(stage_num: int, d_pos: Vector2, d_size: Vector2) -> void:
	# Stage 1: 40 hits, Stage 2: 25 hits (total 65), Stage 3: 15 hits (total 80)
	var target_hits = 40 if stage_num == 1 else (65 if stage_num == 2 else 80)
	
	# Yellow Soul Mode
	_cleanup_blue_soul()
	is_yellow_soul_active = true
	if menu_soul:
		menu_soul.visible = true
		menu_soul.z_index = 50
		menu_soul.rotation = PI
		menu_soul.modulate = Color(1.0, 0.95, 0.2, 1.0)
		
	var attack_clock: float = 0.0
	var sword_timer: float = 0.0
	var laser_timer: float = 0.0
	var sword_interval = 0.85 if stage_num == 1 else (0.55 if stage_num == 2 else 0.40)
	var laser_interval = 2.4 if stage_num == 1 else (1.8 if stage_num == 2 else 1.2)
	
	while radiance_hits_received < target_hits and current_phase == BattlePhase.DODGE_PHASE and is_instance_valid(radiance_node):
		await get_tree().create_timer(0.05).timeout
		attack_clock += 0.05
		sword_timer += 0.05
		laser_timer += 0.05
		
		# Boss Movement
		if stage_num == 1:
			# Floats gently in center-top
			radiance_node.position.x = d_pos.x + d_size.x / 2.0 + sin(attack_clock * 2.0) * 45.0
			radiance_node.position.y = d_pos.y + 115.0 + cos(attack_clock * 1.5) * 12.0
		elif stage_num == 2:
			# Circles around upper sky
			radiance_node.position.x = d_pos.x + d_size.x / 2.0 + sin(attack_clock * 1.8) * 180.0
			radiance_node.position.y = d_pos.y + 115.0 + cos(attack_clock * 2.4) * 28.0
		elif stage_num == 3:
			# Faster erratic figure-eight sweeps
			radiance_node.position.x = d_pos.x + d_size.x / 2.0 + sin(attack_clock * 2.8) * 240.0
			radiance_node.position.y = d_pos.y + 115.0 + sin(attack_clock * 5.6) * 35.0
			
		radiance_face_area = radiance_node.position + Vector2(0, -45)
		
		# Spawn Radiance Swords
		if sword_timer >= sword_interval:
			sword_timer = 0.0
			_spawn_radiance_swords_wave(stage_num, d_pos, d_size)
			
		# Spawn Radiance Telegraph Lasers
		if laser_timer >= laser_interval:
			laser_timer = 0.0
			_spawn_radiance_laser(stage_num, d_pos, d_size)

func _spawn_radiance_swords_wave(stage_num: int, d_pos: Vector2, d_size: Vector2) -> void:
	play_sfx("bottle_fall")
	var count = 2 if stage_num == 1 else (3 if stage_num == 2 else 4)
	for i in range(count):
		var side = randi() % 3 # 0: from top, 1: from left, 2: from right
		var sword = Sprite2D.new()
		sword.texture = radiance_sword_tex if radiance_sword_tex else (mc_arrow_tex if mc_arrow_tex else null)
		sword.scale = Vector2(0.35, 0.35)
		sword.modulate = Color(1.0, 1.0, 1.0, 1.0)
		
		var s_pos = Vector2.ZERO
		var s_vel = Vector2.ZERO
		var s_rot = 0.0
		var spd = 240.0 + stage_num * 40.0
		
		if side == 0:
			# Downwards from top
			s_pos = Vector2(d_pos.x + randf_range(30, d_size.x - 30), d_pos.y - 20)
			s_vel = Vector2(0, spd)
			s_rot = PI
		elif side == 1:
			# Rightwards from left
			s_pos = Vector2(d_pos.x - 20, d_pos.y + randf_range(120, d_size.y - 30))
			s_vel = Vector2(spd, 0)
			s_rot = PI / 2.0
		else:
			# Leftwards from right
			s_pos = Vector2(d_pos.x + d_size.x + 20, d_pos.y + randf_range(120, d_size.y - 30))
			s_vel = Vector2(-spd, 0)
			s_rot = -PI / 2.0
			
		sword.position = s_pos
		sword.rotation = s_rot
		bullet_container.add_child(sword)
		active_bullets.append(sword)
		bullet_velocities.append(s_vel)
		bullet_rot_speeds.append(0.0)
		bullet_types.append("radiance_sword")

func _spawn_radiance_laser(stage_num: int, d_pos: Vector2, d_size: Vector2) -> void:
	var target_x = menu_soul.position.x if menu_soul else (d_pos.x + d_size.x / 2.0)
	
	# Telegraph warning line
	var telegraph = ColorRect.new()
	telegraph.color = Color(1.0, 0.9, 0.3, 0.35)
	telegraph.size = Vector2(18, d_size.y - 10)
	telegraph.position = Vector2(target_x - 9, d_pos.y + 5)
	bullet_container.add_child(telegraph)
	
	var tw = create_tween()
	tw.tween_property(telegraph, "color:a", 0.7, 0.45)
	await tw.finished
	if not is_instance_valid(telegraph) or current_phase != BattlePhase.DODGE_PHASE: return
	
	# Blinding death laser beam!
	play_sfx("hk_fire")
	telegraph.color = Color(1.0, 1.0, 1.0, 1.0)
	telegraph.size.x = 32
	telegraph.position.x = target_x - 16
	
	# Laser Hit Check
	if menu_soul and menu_soul.visible and not is_invulnerable:
		if abs(menu_soul.position.x - target_x) < 22.0:
			_on_player_hit(6, "radiance_laser")
			
	var tw_fade = create_tween()
	tw_fade.tween_property(telegraph, "color:a", 0.0, 0.25)
	tw_fade.chain().tween_callback(telegraph.queue_free)

func _run_radiance_climb_phase(climb_idx: int, d_pos: Vector2, d_size: Vector2) -> void:
	_clear_bullets()
	_cleanup_yellow_soul()
	
	# Radiance flees up off-screen
	if is_instance_valid(radiance_node):
		var tw_flee = create_tween()
		tw_flee.tween_property(radiance_node, "position:y", d_pos.y - 120, 0.6)
		
	# Switch to Blue Soul with Gravity & High Jumping!
	is_blue_soul_active = true
	blue_soul_velocity_y = 0.0
	blue_soul_is_grounded = false
	if menu_soul:
		menu_soul.visible = true
		menu_soul.z_index = 50
		menu_soul.rotation = 0.0
		menu_soul.modulate = Color(0.15, 0.45, 1.0, 1.0) # Bright Undertale Blue Soul!
		menu_soul.position = Vector2(d_pos.x + d_size.x / 2.0, d_pos.y + d_size.y - 35)
		
	_show_soul_mode_hint("СИНЯЯ ДУША! ПРЫГАЙ ВВЕРХ ПО 15 ПЛАТФОРМАМ!", Color(0.25, 0.65, 1.0, 1.0), d_pos, d_size, 3.2)
	
	# Total 15 platforms scroll downwards smoothly!
	var total_platforms_to_spawn = 15
	var spawned_count = 0
	var scroll_speed = 95.0 # Platforms scroll down creating upward ascent illusion
	var spawn_timer = 0.0
	var spawn_interval = 1.15 # New platform appears from top every 1.15s
	
	var x_pattern = [0.50, 0.32, 0.68, 0.25, 0.75, 0.45, 0.22, 0.78, 0.55, 0.35, 0.65, 0.28, 0.72, 0.48, 0.50]
	
	blue_platforms.clear()
	
	# Spawn initial 3 ground-level starter platforms
	for initial_i in range(3):
		var p_start = Sprite2D.new()
		p_start.texture = radiance_platform_tex if radiance_platform_tex else (coke_bottle_tex if coke_bottle_tex else null)
		p_start.scale = Vector2(0.14, 0.14)
		p_start.modulate = Color(1.0, 1.0, 1.0, 0.95)
		var px = d_pos.x + d_size.x * x_pattern[spawned_count % x_pattern.size()]
		var py = d_pos.y + d_size.y - 60.0 - float(initial_i) * 110.0
		p_start.position = Vector2(px, py)
		bullet_container.add_child(p_start)
		blue_platforms.append(p_start)
		spawned_count += 1
		
	var climb_clock: float = 0.0
	var apex_reached: bool = false
	
	while current_phase == BattlePhase.DODGE_PHASE and not apex_reached:
		await get_tree().create_timer(0.04).timeout
		var dt = 0.04
		climb_clock += dt
		spawn_timer += dt
		
		# Move all platforms downwards (scroll effect)
		for p_idx in range(blue_platforms.size() - 1, -1, -1):
			var plat = blue_platforms[p_idx]
			if is_instance_valid(plat):
				plat.position.y += scroll_speed * dt
				
				# Remove platforms that fall past bottom
				if plat.position.y > d_pos.y + d_size.y + 50.0:
					plat.queue_free()
					blue_platforms.remove_at(p_idx)
					
		# Spawn next ascending platform from above until 15 total platforms
		if spawned_count < total_platforms_to_spawn and spawn_timer >= spawn_interval:
			spawn_timer = 0.0
			var new_plat = Sprite2D.new()
			new_plat.texture = radiance_platform_tex if radiance_platform_tex else (coke_bottle_tex if coke_bottle_tex else null)
			new_plat.scale = Vector2(0.14, 0.14)
			new_plat.modulate = Color(1.0, 1.0, 1.0, 0.95) if spawned_count < (total_platforms_to_spawn - 1) else Color(1.3, 1.2, 0.3, 1.0) # Golden Apex Platform!
			
			var px = d_pos.x + d_size.x * x_pattern[spawned_count % x_pattern.size()]
			var py = d_pos.y + 10.0
			new_plat.position = Vector2(px, py)
			bullet_container.add_child(new_plat)
			blue_platforms.append(new_plat)
			spawned_count += 1
			
		# Cross-shaft flying swords hazard
		if fmod(climb_clock, (0.65 if climb_idx == 1 else 0.45)) < dt:
			var side_sword = Sprite2D.new()
			side_sword.texture = radiance_sword_tex if radiance_sword_tex else null
			side_sword.scale = Vector2(0.32, 0.32)
			var from_left = (randf() < 0.5)
			var sy = d_pos.y + randf_range(60, d_size.y - 60)
			side_sword.position = Vector2(d_pos.x - 20 if from_left else d_pos.x + d_size.x + 20, sy)
			side_sword.rotation = PI / 2.0 if from_left else -PI / 2.0
			bullet_container.add_child(side_sword)
			active_bullets.append(side_sword)
			bullet_velocities.append(Vector2(260.0 if from_left else -260.0, 0))
			bullet_rot_speeds.append(0.0)
			bullet_types.append("radiance_sword")
			
		# Check if player stepped on the 15th (final golden apex) platform or reached the high top!
		if spawned_count >= total_platforms_to_spawn:
			if blue_platforms.size() > 0:
				for p_chk in blue_platforms:
					if is_instance_valid(p_chk) and is_instance_valid(menu_soul):
						if menu_soul.position.distance_to(p_chk.position) < 55.0 and p_chk.modulate.r > 1.1: # Golden apex platform!
							apex_reached = true
							break
				if menu_soul and menu_soul.position.y <= d_pos.y + 120.0:
					apex_reached = true
					
			# Failsafe: if all 15 platforms descended and finished scrolling past, complete climb!
			if blue_platforms.is_empty() or climb_clock >= 20.0:
				apex_reached = true
				
		if apex_reached:
			play_sfx("reaper_ult") # Climax sound!
			break
						
	# Restore Radiance boss back down for the next shooting phase
	_clear_bullets()
	if is_instance_valid(radiance_node):
		var tw_ret = create_tween()
		tw_ret.tween_property(radiance_node, "position:y", d_pos.y + 115.0, 0.6)
		await tw_ret.finished

# Completely purges all bullets and containers
func _clear_bullets() -> void:
	_cleanup_purple_soul()
	_cleanup_green_soul()
	_cleanup_yellow_soul()
	_cleanup_blue_soul()
	if bullet_container:
		for child in bullet_container.get_children():
			# Preserve the Radiance boss sprite so stages 2 & 3 don't break!
			if child == radiance_node:
				continue
			child.queue_free()
	active_bullets.clear()
	bullet_velocities.clear()
	bullet_rot_speeds.clear()
	bullet_types.clear()

# --- STATE TRANSITIONS ---

func start_dodge_phase(target_size: Vector2, target_pos: Vector2, duration: float = 0.5) -> void:
	_hide_buttons()
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "current_size", target_size, duration)
	tween.tween_property(self, "current_pos", target_pos, duration)

func end_dodge_phase(duration: float = 0.5) -> void:
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "current_size", box_default_size, duration)
	tween.tween_property(self, "current_pos", box_default_pos, duration)
	tween.chain().tween_callback(func():
		if current_phase != BattlePhase.GAME_OVER:
			_show_buttons()
	)

func update_ui_selection(new_state: MenuState) -> void:
	current_menu_state = new_state
	if not menu_soul: return
	
	var target_btn: Node2D
	match current_menu_state:
		MenuState.FIGHT: target_btn = btn_fight
		MenuState.ACT: target_btn = btn_act
		MenuState.ITEM: target_btn = btn_item
		MenuState.MERCY: target_btn = btn_mercy
		MenuState.HIDDEN:
			menu_soul.visible = false
			return
			
	menu_soul.visible = true
	if target_btn:
		menu_soul.position = target_btn.position + soul_offset

	if btn_fight and "frame" in btn_fight:
		btn_fight.frame = 1 if current_menu_state == MenuState.FIGHT else 0
		btn_act.frame = 1 if current_menu_state == MenuState.ACT else 0
		btn_item.frame = 1 if current_menu_state == MenuState.ITEM else 0
		btn_mercy.frame = 1 if current_menu_state == MenuState.MERCY else 0

func _process(delta: float) -> void:
	_apply_transform(current_size, current_pos)
	
	if current_phase == BattlePhase.ATTACK_MINIGAME:
		if attack_bar_moving:
			attack_bar_pos_x += attack_bar_speed * delta
			attack_bar.position.x = attack_bar_pos_x
			if attack_bar_pos_x > (box_default_pos.x + box_default_size.x - 20):
				_miss_attack()
				
	elif current_phase == BattlePhase.DODGE_PHASE:
		attack_timer_total += delta
		
		# Player Soul Movement
		if menu_soul and menu_soul.visible:
			if is_green_soul_active:
				# Green Soul is locked in center, shield is positioned around it
				menu_soul.position = current_pos + current_size / 2.0
				_update_shield_position()
			elif is_purple_soul_active:
				# Purple soul moves strictly across 3 strings and is pulled up towards the bomber
				var target_x = purple_lane_x[current_purple_lane] if (current_purple_lane >= 0 and current_purple_lane < purple_lane_x.size()) else menu_soul.position.x
				menu_soul.position.x = lerpf(menu_soul.position.x, target_x, 18.0 * delta)
				
				# Drift upwards towards the bomber (smooth & slower)
				var enrage = clampf(1.0 - float(enemy_current_hp) / 80.0, 0.0, 1.0)
				var drift_spd = 26.0 + enrage * 12.0
				menu_soul.position.y -= drift_spd * delta
				
				var min_y = current_pos.y + 46.0
				var max_y = current_pos.y + current_size.y - 18.0
				menu_soul.position.y = clampf(menu_soul.position.y, min_y, max_y)
				
				# Danger: touching the top bomber
				if menu_soul.position.y <= current_pos.y + 48.0 and not is_invulnerable:
					_on_player_hit(current_enemy.attack if current_enemy else 7, "bomber")
					menu_soul.position.y += 35.0
			elif is_blue_soul_active:
				# Blue Soul: Horizontal movement + Variable Gravity + Platform Collision
				var h_move = 0.0
				if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): h_move += 1.0
				if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): h_move -= 1.0
				
				var soul_speed = 220.0
				menu_soul.position.x += h_move * soul_speed * delta
				
				# Variable Jump Height (Undertale Physics):
				# If player is jumping upwards and holding Up/W/Z/Space, gravity is reduced (allowing higher jump).
				# If player releases the button early, heavy gravity kicks in immediately for a short hop!
				var is_holding_jump = (
					Input.is_key_pressed(KEY_UP) or 
					Input.is_key_pressed(KEY_W) or 
					Input.is_key_pressed(KEY_Z) or 
					Input.is_key_pressed(KEY_SPACE) or
					Input.is_action_pressed("ui_up") or
					Input.is_action_pressed("interact")
				)
				
				var gravity = 950.0
				if blue_soul_velocity_y < 0.0:
					if is_holding_jump:
						gravity = 420.0 # Float higher while holding jump button!
					else:
						gravity = 1400.0 # Quick falloff if released early!
				else:
					gravity = 950.0 # Normal falling gravity
					
				blue_soul_velocity_y += gravity * delta
				blue_soul_velocity_y = minf(blue_soul_velocity_y, 650.0) # Terminal velocity
				menu_soul.position.y += blue_soul_velocity_y * delta
				
				var min_x = current_pos.x + 16
				var max_x = current_pos.x + current_size.x - 16
				var floor_y = current_pos.y + current_size.y - 16
				menu_soul.position.x = clampf(menu_soul.position.x, min_x, max_x)
				
				# Check floor
				if menu_soul.position.y >= floor_y:
					menu_soul.position.y = floor_y
					blue_soul_velocity_y = 0.0
					blue_soul_is_grounded = true
				else:
					blue_soul_is_grounded = false
					# Check platform landing (one-way platforms from above)
					for plat in blue_platforms:
						if is_instance_valid(plat) and plat.visible:
							var plat_top = plat.position.y - 14.0
							var plat_left = plat.position.x - 70.0
							var plat_right = plat.position.x + 70.0
							if menu_soul.position.x >= plat_left and menu_soul.position.x <= plat_right:
								# Expanded landing threshold & snap to platform
								var soul_prev_y = menu_soul.position.y - blue_soul_velocity_y * delta
								if (menu_soul.position.y >= plat_top - 6.0 and soul_prev_y <= plat_top + 28.0) or (abs(menu_soul.position.y - plat_top) <= 8.0):
									if blue_soul_velocity_y >= 0.0:
										menu_soul.position.y = plat_top
										blue_soul_velocity_y = 0.0
										blue_soul_is_grounded = true
										break
			else:
				var move_vec = Vector2.ZERO
				if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): move_vec.x += 1
				if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): move_vec.x -= 1
				if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): move_vec.y += 1
				if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): move_vec.y -= 1
				
				var soul_speed = 220.0
				menu_soul.position += move_vec.normalized() * soul_speed * delta
				
				var min_x = current_pos.x + 16
				var max_x = current_pos.x + current_size.x - 16
				var min_y = current_pos.y + 16
				var max_y = current_pos.y + current_size.y - 16
				menu_soul.position.x = clampf(menu_soul.position.x, min_x, max_x)
				menu_soul.position.y = clampf(menu_soul.position.y, min_y, max_y)
				
				# Auto-fire for Loh Mode in Yellow Soul (every 0.4s)
				if is_yellow_soul_active and GameManager.is_loh_mode:
					yellow_auto_shoot_timer += delta
					if yellow_auto_shoot_timer >= 0.4:
						yellow_auto_shoot_timer = 0.0
						_shoot_yellow_bullet()
			
		# Update Bullet Positions, Bat Homing & Animation
		for i in range(active_bullets.size() - 1, -1, -1):
			var b = active_bullets[i]
			if is_instance_valid(b):
				var b_type = bullet_types[i] if i < bullet_types.size() else "bottle"
				
				if b_type == "shard":
					bullet_velocities[i].y += 450.0 * delta
				elif b_type == "bubble":
					b.position.x += sin(attack_timer_total * 6.0 + i) * 35.0 * delta
				elif b_type == "bat":
					if bat_tex1 and bat_tex2:
						b.texture = bat_tex1 if fmod(attack_timer_total + i * 0.2, 0.3) < 0.15 else bat_tex2
					if menu_soul:
						var dir = (menu_soul.position - b.position).normalized()
						bullet_velocities[i] = dir * 75.0
						
				b.position += bullet_velocities[i] * delta
				if i < bullet_rot_speeds.size() and bullet_rot_speeds[i] != 0.0:
					b.rotation += bullet_rot_speeds[i] * delta
				
				# Hit & Shield Deflection Detection
				if menu_soul and menu_soul.visible and not is_invulnerable:
					if is_green_soul_active:
						var to_b = b.position - menu_soul.position
						var dist = to_b.length()
						var max_shield_dist = 52.0 if b_type == "sonic_wave" else 42.0
						if dist <= max_shield_dist:
							var inc_dir = to_b.normalized()
							var dot = shield_dir.dot(inc_dir)
							if dot > 0.45:
								# BLOCKED BY SHIELD!
								if b_type == "sonic_wave":
									# 0 damage! Play block smash sound
									play_sfx("bottle_smash")
									b.queue_free()
									active_bullets.remove_at(i)
									bullet_velocities.remove_at(i)
									bullet_rot_speeds.remove_at(i)
									bullet_types.remove_at(i)
									
									# Shield breaks, soul turns RED, slams into left wall!
									_cleanup_green_soul()
									if menu_soul:
										menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)
										var left_wall_x = current_pos.x + 18.0
										var tw_slam = create_tween()
										tw_slam.tween_property(menu_soul, "position:x", left_wall_x, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
										tw_slam.tween_property(menu_soul, "position:x", left_wall_x + 8.0, 0.1).set_trans(Tween.TRANS_SINE)
									continue
								else:
									play_sfx("bottle_fall")
									b.queue_free()
									active_bullets.remove_at(i)
									bullet_velocities.remove_at(i)
									bullet_rot_speeds.remove_at(i)
									bullet_types.remove_at(i)
									continue
							elif dist <= (28.0 if b_type == "sonic_wave" else 16.0):
								# DIRECT HIT!
								if b_type == "sonic_wave":
									# 25 damage without shield!
									_on_player_hit(25, "warden")
									b.queue_free()
									active_bullets.remove_at(i)
									bullet_velocities.remove_at(i)
									bullet_rot_speeds.remove_at(i)
									bullet_types.remove_at(i)
									
									# Shield breaks, soul turns RED, slams into left wall!
									_cleanup_green_soul()
									if menu_soul:
										menu_soul.modulate = Color(1.0, 0.0, 0.0, 1.0)
										var left_wall_x = current_pos.x + 18.0
										var tw_slam = create_tween()
										tw_slam.tween_property(menu_soul, "position:x", left_wall_x, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
										tw_slam.tween_property(menu_soul, "position:x", left_wall_x + 8.0, 0.1).set_trans(Tween.TRANS_SINE)
									if current_phase == BattlePhase.GAME_OVER: return
									continue
								else:
									var dmg = 5
									_on_player_hit(dmg, b_type)
									b.queue_free()
									active_bullets.remove_at(i)
									bullet_velocities.remove_at(i)
									bullet_rot_speeds.remove_at(i)
									bullet_types.remove_at(i)
									if current_phase == BattlePhase.GAME_OVER: return
									continue
					else:
						# Non-green souls (Red, Purple, Blue, Yellow) normal hit detection
						var hit = false
						if b_type == "liquid":
							if menu_soul.position.y >= b.position.y - 12.0:
								hit = true
						elif b_type == "hk_blast":
							# Rectangular capsule / proximity hit check for hollow knight blast
							if abs(menu_soul.position.y - b.position.y) < 28.0 and abs(menu_soul.position.x - b.position.x) < 42.0:
								hit = true
						elif b_type == "radiance_sword":
							if menu_soul.position.distance_to(b.position) < 24.0:
								hit = true
						elif b_type == "reaper_bullet":
							if menu_soul.position.distance_to(b.position) < 18.0:
								hit = true
						elif b_type == "car":
							if menu_soul.position.distance_to(b.position) < 32.0:
								hit = true
						elif b_type == "bat":
							if menu_soul.position.distance_to(b.position) < 22.0:
								hit = true
						elif b_type == "grape":
							if menu_soul.position.distance_to(b.position) < 20.0:
								hit = true
						elif b_type == "bomber":
							if menu_soul.position.distance_to(b.position) < 26.0:
								hit = true
						else:
							var soul_center = menu_soul.position
							var bullet_center = b.position
							if b is ColorRect: bullet_center += b.size / 2.0
							if soul_center.distance_to(bullet_center) < 22.0:
								hit = true
								
						if hit:
							_on_player_hit(current_enemy.attack if current_enemy else 6, b_type)
							if current_phase == BattlePhase.GAME_OVER: return
								
		# Update Yellow Soul Projectiles & Cooldown
		if is_yellow_soul_active:
			if yellow_shoot_cooldown > 0.0:
				yellow_shoot_cooldown -= delta
				
			for y_idx in range(yellow_soul_bullets.size() - 1, -1, -1):
				var yb = yellow_soul_bullets[y_idx]
				if is_instance_valid(yb):
					yb.position.y += yellow_soul_bullet_speeds[y_idx] * delta
					
					# Destroy if out of top arena bounds
					if yb.position.y < current_pos.y - 30.0:
						yb.queue_free()
						yellow_soul_bullets.remove_at(y_idx)
						yellow_soul_bullet_speeds.remove_at(y_idx)
						continue
						
					# Check collision against Radiance Face!
					if is_radiance_final_phase and radiance_face_area != Vector2.ZERO:
						if yb.position.distance_to(radiance_face_area) <= 68.0:
							_on_radiance_face_hit()
							yb.queue_free()
							yellow_soul_bullets.remove_at(y_idx)
							yellow_soul_bullet_speeds.remove_at(y_idx)
							continue
							
					# Check collision against enemy bullets to blast them away!
					for e_idx in range(active_bullets.size() - 1, -1, -1):
						var eb = active_bullets[e_idx]
						if is_instance_valid(eb) and is_instance_valid(yb):
							if yb.position.distance_to(eb.position) < 42.0:
								play_sfx("bottle_fall")
								# Sparkle / destroy enemy projectile
								eb.queue_free()
								active_bullets.remove_at(e_idx)
								bullet_velocities.remove_at(e_idx)
								bullet_rot_speeds.remove_at(e_idx)
								bullet_types.remove_at(e_idx)
								
								yb.queue_free()
								yellow_soul_bullets.remove_at(y_idx)
								yellow_soul_bullet_speeds.remove_at(y_idx)
								break
								
		# Invulnerability timer
		if is_invulnerable:
			invuln_timer -= delta
			if menu_soul and menu_soul.visible:
				menu_soul.modulate.a = 0.3 if fmod(invuln_timer, 0.16) > 0.08 else 1.0
			if invuln_timer <= 0.0:
				is_invulnerable = false
				if menu_soul: menu_soul.modulate.a = 1.0

func _on_player_hit(damage: int, source_type: String = "") -> void:
	if source_type != "":
		last_hit_source = source_type
	take_damage(damage)
	if current_hp <= 0:
		_trigger_game_over()
		return
	is_invulnerable = true
	invuln_timer = 0.9
	_show_hit_reaction()

func _show_hit_reaction() -> void:
	if speech_bubble_panel and speech_bubble_label:
		speech_bubble_label.text = hit_quotes.pick_random()
		_set_enemy_laughing(true)
		var enemy_pos = enemy_sprite_node.position if enemy_sprite_node else box_default_pos + Vector2(box_default_size.x / 2.0, -110)
		speech_bubble_panel.position = enemy_pos + Vector2(80, -60)
		speech_bubble_panel.visible = true
		speech_bubble_panel.scale = Vector2(0.6, 0.6)
		speech_bubble_panel.modulate.a = 1.0
		var tween = create_tween()
		tween.tween_property(speech_bubble_panel, "scale", Vector2(1.0, 1.0), 0.1).set_trans(Tween.TRANS_BACK)
		tween.chain().tween_interval(0.9)
		tween.chain().tween_property(speech_bubble_panel, "modulate:a", 0.0, 0.2)
		tween.chain().tween_callback(func():
			speech_bubble_panel.visible = false
			speech_bubble_panel.modulate.a = 1.0
			_set_enemy_laughing(false)
		)

func play_sfx(base_name: String) -> void:
	var extensions = [".ogg", ".wav", ".mp3"]
	var folders = ["res://sounds/sfx/", "res://sounds/", "res://audio/sfx/", "res://audio/", "res://music/"]
	for folder in folders:
		for ext in extensions:
			var path = folder + base_name + ext
			if ResourceLoader.exists(path):
				var sfx_stream = load(path)
				var p = AudioStreamPlayer.new()
				p.stream = sfx_stream
				p.finished.connect(func():
					if p in active_sfx_players: active_sfx_players.erase(p)
					p.queue_free()
				)
				add_child(p)
				active_sfx_players.append(p)
				p.play()
				return

func _stop_all_sfx() -> void:
	for p in active_sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	active_sfx_players.clear()

# --- GAME OVER SEQUENCE ---

func _get_death_quote() -> String:
	match last_hit_source:
		"bottle", "shard", "liquid", "bubble":
			return ["* Смотри не лопни!", "* Жопа слиплась?", "* Осторожнее с газиками...", "* Передоз Кока-Колой!"].pick_random()
		"car":
			return ["* Speed Speed Speed...", "* Не переходи дорогу на красный!", "* Тебя переехала легенда BMW M3 GTR."].pick_random()
		"hk_blast":
			return ["* Слишком чистый сосуд для тебя...", "* Душу выбило начисто!", "* Сила Пустоты оказалась сильнее."].pick_random()
		"bat":
			return ["* Закусан стаей белых мышей...", "* Мыши не дремлют!", "* В темноте летучие мыши быстрее."].pick_random()
		"reaper_bullet":
			return ["* DIE! DIE! DIE!", "* Смерть ходит среди нас...", "* Ульта Жнеца не оставляет шансов."].pick_random()
		"bomber":
			return ["* 00:01... БУМ!", "* Не успел допечатать слово!", "* Бомба сдетонировала!", "* Виноград оказался взрывоопасным!"].pick_random()
		"grape":
			return ["* Сбит ядовитым виноградом!", "* Осторожнее с ягодами!", "* Виноградный передоз."].pick_random()
		"arrow":
			return ["* Получил стрелу в колено!", "* Скелет стреляет без промаха.", "* Хедшот из лука!"].pick_random()
		"trident":
			return ["* Пронзён трезубцем утопленника!", "* Тяга к воде сгубила.", "* Утопленник утащил на дно."].pick_random()
		"sonic_wave", "warden":
			return ["* Звуковая волна Вардена разнесла душу на куски!", "* В темноте надо было держать щит...", "* 30 УРОНА... Варден не шутит!"].pick_random()
		_:
			return "* Не теряйте решимости!"

func _trigger_game_over() -> void:
	current_phase = BattlePhase.GAME_OVER
	if music_player: music_player.stop()
	_stop_all_sfx()
	game_over_death_quote = _get_death_quote()
	_clear_bullets()
	_hide_buttons()
	
	if enemy_sprite_node: enemy_sprite_node.visible = false
	if bg_box: bg_box.visible = false
	if border_box: border_box.visible = false
	if flavor_label: flavor_label.visible = false
	if speech_bubble_panel: speech_bubble_panel.visible = false
	for lbl in option_labels: lbl.visible = false
	
	# Heart Shake & Shatter
	if menu_soul:
		menu_soul.visible = true
		menu_soul.position = Vector2(576, 300)
		menu_soul.modulate = Color(1, 0.2, 0.2, 1)
		
		var tween = create_tween().set_loops(3)
		tween.tween_property(menu_soul, "position:x", 576 + 5, 0.06)
		tween.tween_property(menu_soul, "position:x", 576 - 5, 0.06)
		await tween.finished
		
		# Shatter into fragments
		menu_soul.visible = false
		for i in range(6):
			var frag = ColorRect.new()
			frag.size = Vector2(6, 6)
			frag.color = Color(1, 0.2, 0.2, 1)
			frag.position = Vector2(576, 300)
			add_child(frag)
			var angle = randf_range(0, TAU)
			var speed = randf_range(120, 220)
			var f_tw = create_tween()
			f_tw.tween_property(frag, "position", frag.position + Vector2(cos(angle), sin(angle)) * speed, 0.8)
			f_tw.parallel().tween_property(frag, "modulate:a", 0.0, 0.8)
			f_tw.chain().tween_callback(frag.queue_free)
			
	await get_tree().create_timer(1.2).timeout
	if current_phase != BattlePhase.GAME_OVER: return
	
	game_over_container.visible = true
	game_over_choice = 0
	_update_game_over_text()
	
	# Prevent accidental immediate input mash from skipping game over menu
	await get_tree().create_timer(0.4).timeout
	game_over_input_ready = true

var game_over_input_ready: bool = false

func _update_game_over_text() -> void:
	var r_str = "[ Заново ]" if game_over_choice == 0 else "  Заново  "
	var q_str = "[ Сдаться ]" if game_over_choice == 1 else "  Сдаться  "
	
	if game_over_choice == 0:
		game_over_label.text = "ВЫ ПРОИГРАЛИ...\n" + game_over_death_quote + "\n\n      * " + r_str + "            " + q_str
	else:
		game_over_label.text = "ВЫ ПРОИГРАЛИ...\n" + game_over_death_quote + "\n\n        " + r_str + "          * " + q_str

func _restart_battle() -> void:
	game_over_container.visible = false
	game_over_input_ready = false
	
	# Stop death sounds and clean all leftover projectiles
	_stop_all_sfx()
	_clear_bullets()
	
	# If player already reached final Radiance battle, restart directly into Stage 1 of Radiance!
	if final_phase_checkpoint_saved:
		current_hp = max_hp # Restore player full HP
		_update_hp_visuals()
		enemy_current_hp = 7
		jamal_heal_stage = 3
		
		if bg_box: bg_box.visible = true
		if border_box: border_box.visible = true
		_hide_buttons()
		_close_submenu()
		if flavor_label: flavor_label.visible = false
		if enemy_sprite_node: enemy_sprite_node.visible = false
		
		current_phase = BattlePhase.DODGE_PHASE
		_start_radiance_final_battle()
	else:
		if enemy_sprite_node:
			enemy_sprite_node.visible = true
			enemy_sprite_node.modulate.a = 1.0
		if bg_box: bg_box.visible = true
		if border_box: border_box.visible = true
		if flavor_label: flavor_label.visible = true
		
		current_size = box_default_size
		current_pos = box_default_pos
		_apply_transform(current_size, current_pos)
		
		if menu_soul:
			menu_soul.modulate = Color(1, 1, 1, 1)
			menu_soul.visible = true
			
		var dummy_player = {"name": player_name, "hp": 50, "max_hp": 50, "lv": 5, "atk": 4}
		setup(dummy_player, current_enemy if current_enemy else debug_enemy)
		_show_buttons()
		_close_submenu()

func _get_current_act_options() -> Array[String]:
	match pacifist_step:
		0:
			return ["Оценка", "Поздороваться", "Пошутить"]
		1:
			return ["Оценка", "Спросить 'Как сам?'", "Пошутить про возраст"]
		2:
			return ["Оценка", "Предложить тост", "Спросить про подарки"]
		3:
			return ["Оценка", "Спеть 'Happy Birthday'", "Подарить баночку Колы"]
		4, 5:
			return ["Оценка", "Поздравить от души!"]
		_:
			return ["Оценка", "Поздравить от души!"]

func _input(event: InputEvent) -> void:
	# ALT + L Cheat Console Toggle
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_L and (Input.is_key_pressed(KEY_ALT) or event.alt_pressed):
			_toggle_cheat_console()
			get_viewport().set_input_as_handled()
			return
			
	if cheat_console_panel and cheat_console_panel.visible:
		return # Block game keys while typing in cheat console
		
	if current_phase == BattlePhase.DODGE_PHASE:
		if is_blue_soul_active:
			# Blue Soul Jump (High Undertale jump physics on Up, W, or Z)
			if event.is_action_pressed("ui_up") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_UP or event.keycode == KEY_W or event.keycode == KEY_Z or event.keycode == KEY_SPACE)):
				var can_jump = blue_soul_is_grounded
				if not can_jump and is_instance_valid(menu_soul):
					# Proximity check / Coyote jump forgiveness on moving platforms
					for plat in blue_platforms:
						if is_instance_valid(plat) and plat.visible:
							if abs(menu_soul.position.x - plat.position.x) <= 75.0:
								if abs(menu_soul.position.y - (plat.position.y - 14.0)) <= 18.0:
									can_jump = true
									break
									
				if can_jump:
					blue_soul_velocity_y = -480.0 # Powerful high jump!
					blue_soul_is_grounded = false
					play_sfx("bubble")
					get_viewport().set_input_as_handled()
					return
		elif is_green_soul_active:
			if event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_UP or event.keycode == KEY_W)):
				shield_dir = Vector2.UP
				_update_shield_position()
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_DOWN or event.keycode == KEY_S)):
				shield_dir = Vector2.DOWN
				_update_shield_position()
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
				shield_dir = Vector2.LEFT
				_update_shield_position()
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
				shield_dir = Vector2.RIGHT
				_update_shield_position()
				get_viewport().set_input_as_handled()
				return
		elif is_purple_soul_active:
			if event is InputEventKey and event.pressed and not event.is_echo():
				# ONLY Left and Right Arrow keys change strings!
				if event.keycode == KEY_LEFT or event.physical_keycode == KEY_LEFT:
					current_purple_lane = maxi(0, current_purple_lane - 1)
					get_viewport().set_input_as_handled()
					return
				elif event.keycode == KEY_RIGHT or event.physical_keycode == KEY_RIGHT:
					current_purple_lane = mini(2, current_purple_lane + 1)
					get_viewport().set_input_as_handled()
					return
				else:
					# ALL other keys (Ф, Ы, В, Ц, Я, Ч, С, A, D, W, S, Z, X, C, etc.) are strictly for typing!
					_handle_typing_key(event)
					get_viewport().set_input_as_handled()
					return
		elif is_yellow_soul_active:
			if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
				_shoot_yellow_bullet()
				get_viewport().set_input_as_handled()
				return

	if current_phase == BattlePhase.GAME_OVER:
		if not game_over_input_ready:
			get_viewport().set_input_as_handled()
			return
			
		if event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
			game_over_choice = 1
			_update_game_over_text()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
			game_over_choice = 0
			_update_game_over_text()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE)):
			game_over_input_ready = false
			if game_over_choice == 0:
				_restart_battle()
			else:
				get_tree().quit()
			get_viewport().set_input_as_handled()
		return
		
	if current_phase == BattlePhase.MAIN_MENU:
		if current_menu_state == MenuState.HIDDEN: return
		
		if event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
			if int(current_menu_state) < int(MenuState.MERCY):
				update_ui_selection((int(current_menu_state) + 1) as MenuState)
		elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
			if int(current_menu_state) > int(MenuState.FIGHT):
				update_ui_selection((int(current_menu_state) - 1) as MenuState)
				
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE)):
			_on_main_menu_confirmed()
			get_viewport().set_input_as_handled()
			
	elif current_phase in [BattlePhase.TARGET_SELECT, BattlePhase.ACT_SELECT, BattlePhase.ITEM_SELECT, BattlePhase.MERCY_SELECT]:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_X or event.keycode == KEY_ESCAPE or event.keycode == KEY_SHIFT)):
			_close_submenu()
			get_viewport().set_input_as_handled()
			return
			
		var total = submenu_options.size()
		if event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_RIGHT or event.keycode == KEY_D)):
			if submenu_index + 1 < total and submenu_index % 2 == 0:
				submenu_index += 1
				_update_submenu_soul_pos()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_LEFT or event.keycode == KEY_A)):
			if submenu_index % 2 == 1:
				submenu_index -= 1
				_update_submenu_soul_pos()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_DOWN or event.keycode == KEY_S)):
			if submenu_index + 2 < total:
				submenu_index += 2
				_update_submenu_soul_pos()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_UP or event.keycode == KEY_W)):
			if submenu_index - 2 >= 0:
				submenu_index -= 2
				_update_submenu_soul_pos()
				get_viewport().set_input_as_handled()
				
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE)):
			_on_submenu_confirmed()
			get_viewport().set_input_as_handled()

	elif current_phase == BattlePhase.ATTACK_MINIGAME:
		if attack_bar_moving and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE))):
			_hit_attack()
			get_viewport().set_input_as_handled()
			
	elif current_phase == BattlePhase.KFC_HEAL:
		get_viewport().set_input_as_handled()
		return
			
	elif current_phase == BattlePhase.DIALOGUE:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Z or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE)):
			_show_speech_and_dodge()
			get_viewport().set_input_as_handled()

func _on_main_menu_confirmed() -> void:
	var enemy_n = current_enemy.name if current_enemy else "Джамал"
	match current_menu_state:
		MenuState.FIGHT:
			_open_submenu(BattlePhase.TARGET_SELECT, [enemy_n])
		MenuState.ACT:
			_open_submenu(BattlePhase.ACT_SELECT, _get_current_act_options())
		MenuState.ITEM:
			if player_items.is_empty():
				_open_submenu(BattlePhase.ITEM_SELECT, ["(Пусто)"])
			else:
				_open_submenu(BattlePhase.ITEM_SELECT, player_items)
		MenuState.MERCY:
			_open_submenu(BattlePhase.MERCY_SELECT, ["Пощада", "Сбежать"])

func _on_submenu_confirmed() -> void:
	match current_phase:
		BattlePhase.TARGET_SELECT:
			if current_menu_state == MenuState.FIGHT:
				_start_attack_minigame()
				
		BattlePhase.ACT_SELECT:
			var act_chosen = submenu_options[submenu_index]
			var p_name = player_name
			if act_chosen == "Оценка" or act_chosen == "Check":
				_set_enemy_laughing(false)
				var e_name = current_enemy.name if current_enemy else "Джамал"
				var e_atk = current_enemy.attack if current_enemy else 7
				var e_def = current_enemy.defense if current_enemy else 3
				_show_dialogue("* " + e_name.to_upper() + " - АТК " + str(e_atk) + " ЗАЩ " + str(e_def) + "\n* Сегодня празднует свой день рождения. Не любит драться, если его уважают.")
			elif act_chosen == "Поздороваться" or act_chosen == "Greet":
				_set_enemy_laughing(false)
				pacifist_step = maxi(pacifist_step, 1)
				_show_dialogue("* Вы вежливо поздоровались.\n* Джамал оживился и помахал рукой: 'О, здарова, " + p_name + "! По какому поводу ты в Руинах?'")
			elif act_chosen == "Пошутить":
				_set_enemy_laughing(true)
				_show_dialogue("* Вы рассказали анекдот про Колу без сахара.\n* Джамал усмехнулся: 'Ха-ха, смешно! Но сначала поздороваться надо!'")
			elif act_chosen.begins_with("Спросить 'Как сам?'"):
				_set_enemy_laughing(false)
				pacifist_step = maxi(pacifist_step, 2)
				_show_dialogue("* Вы спросили Джамала, как у него настроение и жизнь.\n* Джамал довольно вздохнул: 'Да вот, днюху отмечаю! Колу пью, курочку жду... Но гостей пока маловато.'")
			elif act_chosen == "Пошутить про возраст":
				_set_enemy_laughing(false)
				_show_dialogue("* Вы намекнули, что он уже не такой молодой.\n* Джамал возмутился: 'Эй, не настолько уж я и стар! Лучше спроси нормально, как дела!'")
			elif act_chosen == "Предложить тост":
				_set_enemy_laughing(true)
				pacifist_step = maxi(pacifist_step, 3)
				_show_dialogue("* Вы подняли воображаемый стаканчик за здоровье Джамала!\n* Джамал чокнулся баночкой: 'Хах! За это грех не выпить! А ты песню праздничную знаешь?'")
			elif act_chosen == "Спросить про подарки":
				_set_enemy_laughing(false)
				_show_dialogue("* Вы спросили, что ему подарили.\n* Джамал почесал затылок: 'Да пока ничего особенного... Предложи лучше тост!'")
			elif act_chosen == "Спеть 'Happy Birthday'":
				_set_enemy_laughing(true)
				pacifist_step = maxi(pacifist_step, 4)
				_show_dialogue("* Вы фальшиво, но от всего сердца спели: 'Happy Birthday to you, Джамал...'\n* Джамал пустил слезу: 'Блин, как душевно спел! Спасибо, " + p_name + "! Поздравь же меня нормально!'")
			elif act_chosen == "Подарить баночку Колы":
				_set_enemy_laughing(true)
				pacifist_step = maxi(pacifist_step, 4)
				_show_dialogue("* Вы протянули Джамалу баночку ледяной классической Колы.\n* Глаза Джамала засияли: 'ВОТ ЭТО ПОДАРОК! Спасибо, " + p_name + "! Поздравь же меня от души!'")
			elif act_chosen == "Поздравить от души!":
				_set_enemy_laughing(true)
				if pacifist_step >= 4:
					pacifist_step = 5
					is_spareable = true
					_show_dialogue("* Вы от всей души пожелали Джамалу бесконечной Колы, вечного запаса KFC и крепкого здоровья!\n* Джамал растроган до глубины души: 'Спасибо, " + p_name + "... Ты настоящий друг!'\n* (Имя Джамала засияло ЖЁЛТЫМ золотом!)")
				else:
					_show_dialogue("* Вы поздравили Джамала, но праздник ещё не набрал обороты!\n* Продолжайте общение в меню ACT.")
			else:
				_set_enemy_laughing(false)
				_show_dialogue("* Вы сделали: " + act_chosen + ".\n* Джамал улыбается.")
				
		BattlePhase.ITEM_SELECT:
			var item = submenu_options[submenu_index]
			if item == "(Пусто)":
				_show_dialogue("* В карманах ничего не осталось!")
			else:
				player_items.remove_at(submenu_index)
				if item == "Терияки соус":
					current_hp = mini(current_hp + 20, max_hp)
					_update_hp_visuals()
					_show_dialogue("* Вы выпили Терияки соус.\n* Вы восстановили 35 HP... Оу. Вас чуть стошнило, -15 HP.\n* (Итого +20 HP)")
				elif item == "Бурито из ОКИ":
					current_hp = mini(current_hp + 30, max_hp)
					_update_hp_visuals()
					_show_dialogue("* Вы съели Бурито из ОКИ.\n* За свои деньги неплохо! Восстановлено 30 HP.")
				else:
					current_hp = mini(current_hp + 20, max_hp)
					_update_hp_visuals()
					_show_dialogue("* Вы использовали " + item + ".\n* Восстановлено 20 ОЗ!")
			
		BattlePhase.MERCY_SELECT:
			var mercy_opt = submenu_options[submenu_index]
			if mercy_opt == "Пощада" or mercy_opt == "Spare":
				if is_spareable or (current_enemy and enemy_current_hp <= 15):
					if enemy_current_hp <= 15:
						_update_enemy_sprite("surrender")
					GameManager.unlock_achievement("pacifist")
					_show_dialogue("* Вы пощадили Джамала.\n* Джамал протягивает вам баночку ледяной Колы: 'Отметили на славу!'")
					await get_tree().create_timer(2.2).timeout
					_transition_to_ending("pacifist")
				else:
					_show_dialogue("* Джамал ещё не готов заканчивать праздник. Пообщайтесь с ним в меню ACT!")
			else:
				_show_dialogue("* Вы сбежали с поля боя!")
				await get_tree().create_timer(1.2).timeout
				if get_parent() is CanvasLayer: get_parent().queue_free()
				else: queue_free()

# --- HP & DAMAGE ---

func take_damage(amount: int) -> void:
	if GameManager.is_pussy_mode and amount > 0:
		amount = 1
	current_hp = clampi(current_hp - amount, 0, max_hp)
	_update_hp_visuals()

func _update_hp_visuals() -> void:
	if hp_bar:
		hp_bar.max_value = max_hp
		var tween = create_tween()
		tween.tween_property(hp_bar, "value", current_hp, 0.2).set_trans(Tween.TRANS_SINE)
		
	if hp_label:
		hp_label.text = str(current_hp) + " / " + str(max_hp)

# --- HELPERS ---

func _hide_buttons() -> void:
	if btn_fight: btn_fight.hide()
	if btn_act: btn_act.hide()
	if btn_item: btn_item.hide()
	if btn_mercy: btn_mercy.hide()

func _show_buttons() -> void:
	if btn_fight: btn_fight.show()
	if btn_act: btn_act.show()
	if btn_item: btn_item.show()
	if btn_mercy: btn_mercy.show()

func _apply_transform(s: Vector2, p: Vector2) -> void:
	if bg_box:
		bg_box.size = s
		bg_box.position = p
	if border_box:
		border_box.size = s
		border_box.position = p
	
	if shape_top and shape_top.shape is SegmentShape2D:
		shape_top.shape.a = p
		shape_top.shape.b = p + Vector2(s.x, 0)
	if shape_bottom and shape_bottom.shape is SegmentShape2D:
		shape_bottom.shape.a = p + Vector2(0, s.y)
		shape_bottom.shape.b = p + s
	if shape_left and shape_left.shape is SegmentShape2D:
		shape_left.shape.a = p
		shape_left.shape.b = p + Vector2(0, s.y)
	if shape_right and shape_right.shape is SegmentShape2D:
		shape_right.shape.a = p + Vector2(s.x, 0)
		shape_right.shape.b = p + s
