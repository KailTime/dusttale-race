extends Node2D
class_name BattleCore

signal battle_finished(outcome: String)

enum BattlePhase {
	MAIN_MENU,
	SUB_MENU_FIGHT,
	SUB_MENU_ACT,
	SUB_MENU_ITEM,
	SUB_MENU_MERCY,
	ATTACK_MINIGAME,
	ENEMY_SPEECH,
	BOX_RESIZING,
	DODGE_PHASE,
	DIALOGUE_RESULT,
	VICTORY,
	GAME_OVER,
	WAITING_FOR_OPPONENT,
	PVP_ROUND,
	SANS_BONES
}

var current_phase: BattlePhase = BattlePhase.MAIN_MENU

func is_dodge_phase() -> bool:
	return current_phase == BattlePhase.DODGE_PHASE or current_phase == BattlePhase.BOX_RESIZING

func register_bullet(bullet: Node2D) -> void:
	if is_instance_valid(bullets_container):
		bullets_container.add_child(bullet)
	bullets_list.append(bullet)

var is_pvp_multiplayer: bool = false
var is_my_pvp_turn: bool = true
var last_action_type: String = ""
var last_act_name: String = ""
var last_act_text: String = ""
var last_item_name: String = ""
var last_item_heal: int = 0

# Blue Soul Mode & 4-Way Gravity (the movement itself is in blue_soul.gd)
var is_blue_soul: bool = false
var blue_gravity_dir: int = 0 # 0=DOWN, 1=UP, 2=LEFT, 3=RIGHT
var blue_soul := BlueSoul.new()
var is_slamming: bool = false
const BLUE_GRAVITY_DIRS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]

# Sans Manual Attack
# Human vs Sans: FIGHT starts a real-time round (scripts/battle/pvp/pvp_round.gd).
var is_pvp: bool = false            # the enemy is the other player (local or network)
var pvp_round: PvpRound = null
var pvp_pending_hazards: Array = []  # hazards that arrived before our round existed
const PVP_BOX_SIZE := Vector2(340, 200)

# Data & Participants
var enemy_data: EnemyData
var active_monsters: Array[BaseMonster] = []
# ── Several monsters at once (setup_battle makes the first, add_foe the others) ──
# Each: {data, hp, max_hp, monster, sprite, head, spareable, state ("in"/"dead"/"spared"), node}.
# enemy_data / enemy_hp / enemy_sprite / enemy_head / is_spareable always hold the one
# being targeted (foe_index); _focus() swaps them. All foes still "in" attack each turn.
var foes: Array[Dictionary] = []
var foe_index := 0
var _pick_target_for := ""        # "fight" / "act": the menu lists the targets
var _target_ids: Array = []
var _target_chosen := false
const FOE_SPACING := 210.0
var active_monster: BaseMonster:
	get:
		return active_monsters[0] if active_monsters.size() > 0 else null
var enemy_hp: int = 30
var enemy_max_hp: int = 30
var is_human: bool = true
var player_key: String = "human"
var player_hp: int = 20
var player_max_hp: int = 20
var player_lv: int = 1
var player_atk: int = 4
var sans_stamina: float = 100.0
var sans_stamina_max: float = 100.0

var is_spareable: bool = false
var i_frame_timer: float = 0.0
var attack_pattern_index: int = 0
var dodge_timer: float = 0.0
var current_dodge_duration: float = 4.5

# UI References
var font_res: Font
var bg_box: ColorRect
var border_box: ReferenceRect
var default_box_pos: Vector2 = Vector2(276, 300)
var default_box_size: Vector2 = Vector2(600, 200)

var buttons: Array[Sprite2D] = []
var button_textures = [
	preload("res://sprites/general/ui_buttons_fight.png"),
	preload("res://sprites/general/ui_buttons_act.png"),
	preload("res://sprites/general/ui_buttons_item.png"),
	preload("res://sprites/general/ui_buttons_mercy.png")
]
var main_cursor: int = 0
var sub_cursor: int = 0
var sub_options: Array = []
var is_overdrive_active: bool = false

# Enemy Visuals
var enemy_sprite: Sprite2D
var enemy_head: Sprite2D           # optional swaying head over the body (EnemyData.head_sprite)
var _enemy_head_t := 0.0
var enemy_idle_frame: int = 0
var enemy_idle_timer: float = 0.0

# Dodge Soul & Bullets
var soul_node: CharacterBody2D
var bullets_container: Node2D
var bullets_list: Array[Node2D] = []

# HUD Labels
var name_label: Label
var lv_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var stamina_bar: ProgressBar
var stamina_label: Label
var combo_label: Label

# Human's series: each critical hit in a row adds one. It raises damage and speeds up
# the attack bar, so a long series is worth more and is harder to keep.
# Kept in world_state, so it carries from battle to battle until it breaks.
const COMBO_DMG_STEP := 0.25     # +25% damage per hit in the series
const COMBO_DMG_MAX := 4         # up to ×2
const COMBO_SPEED_STEP := 0.15   # +15% bar speed per hit
const COMBO_SPEED_MAX := 6       # up to ×1.9
const ATTACK_SPEED_BASE := 450.0
var flavor_label: Label
var sub_labels: Array[Label] = []
var speech_bubble: PanelContainer
var speech_label: Label

# Attack Minigame
var minigame_container: Node2D
var attack_line: ColorRect
var target_line: ColorRect
var attack_speed: float = 450.0
# Sans's knife (found in the Ruins): same timing bar as the Human
const ATTACK_TARGET = preload("res://scripts/battle/attack_target.gd")
const SANS_KNIFE_COST := 8.0
const SANS_KNIFE_HITS := [3, 2, 1]   # cuts of 1 for a critical / good / any other stop
var sans_knife_attack := false

func _sans_has_knife() -> bool:
	return not is_human and GameManager.get_sans().get("inventory", []).has("knife")
var attack_pos: float = 0.0
var attack_active: bool = false

var sans_chose_fight: bool = false
var _battle_outcome_sent: bool = false
var current_outcome: String = "win"

# Sans battle buffs & state
var sans_battle_buff: String = "" # "rest", "focus", or ""
var sans_act_category: String = "" # "self", "enemy", "human", or ""
var current_soul_speed: float = 190.0
var is_fleeing_pending: bool = false

# Textures for Sans's attacks & portraits
var bone_vert_tex = preload("res://sprites/player/Sans/battle/bone_vert.png")
var bone_horiz_tex = preload("res://sprites/player/Sans/battle/bone_horiz.png")
var bone_small_tex = preload("res://sprites/player/Sans/battle/bone_small.png")
var sans_head_normal_tex = preload("res://sprites/player/Sans/battle/sans_head.png")
var sans_head_tired_tex = preload("res://sprites/player/Sans/battle/sans_head_tired.png")
var blaster_textures = [
	preload("res://sprites/player/Sans/battle/sans_blaster_0.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_1.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_2.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_3.png")
]

# Audio & Special mechanics
var music_player: AudioStreamPlayer
var is_moment_of_repetition: bool = false
var sans_portrait: Sprite2D
var sans_battle_actor: SansBattleActor
const SANS_ACTOR_SCALE := 2.0                 # how big Sans stands in battle
const SANS_ACTOR_POS := Vector2(576, 258)     # his feet; the box starts at y=300
const JAMAL_BATTLE_HEIGHT := 170.0            # secret mode: Jamal's picture height in battle
const MONSTER_FEET_Y := 290.0                 # monsters stand on the top of the box
const HUMAN_ENEMY_SCALE := 4.0                # the Human seen as an opponent (24x38 → 96x152)

func _ready() -> void:
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		font_res = load("res://fonts/DeterminationMono.otf")
	elif ResourceLoader.exists("res://fonts/DeterminationMono.ttf"):
		font_res = load("res://fonts/DeterminationMono.ttf")
		
	_build_ui()
	_refresh_main_menu()

	if not GameManager.pvp_opponent_dodge_ended.is_connected(_on_pvp_opponent_dodge_ended):
		GameManager.pvp_opponent_dodge_ended.connect(_on_pvp_opponent_dodge_ended)
	if not GameManager.pvp_opponent_acted.is_connected(_on_pvp_opponent_acted):
		GameManager.pvp_opponent_acted.connect(_on_pvp_opponent_acted)
	if not GameManager.pvp_opponent_used_item.is_connected(_on_pvp_opponent_used_item):
		GameManager.pvp_opponent_used_item.connect(_on_pvp_opponent_used_item)
	if not GameManager.pvp_opponent_fled.is_connected(_on_pvp_opponent_fled):
		GameManager.pvp_opponent_fled.connect(_on_pvp_opponent_fled)
	if not GameManager.pvp_round_started.is_connected(_on_pvp_round_started):
		GameManager.pvp_round_started.connect(_on_pvp_round_started)
	if not GameManager.pvp_hazard_spawned.is_connected(_on_pvp_hazard_spawned):
		GameManager.pvp_hazard_spawned.connect(_on_pvp_hazard_spawned)
	if not GameManager.pvp_round_ended.is_connected(_on_pvp_round_ended):
		GameManager.pvp_round_ended.connect(_on_pvp_round_ended)
	if not GameManager.pvp_round_event.is_connected(_on_pvp_round_event):
		GameManager.pvp_round_event.connect(_on_pvp_round_event)
	if not GameManager.pvp_object_updated.is_connected(_on_pvp_object_updated):
		GameManager.pvp_object_updated.connect(_on_pvp_object_updated)
	if not GameManager.pvp_soul_position_updated.is_connected(_on_pvp_soul_position_updated):
		GameManager.pvp_soul_position_updated.connect(_on_pvp_soul_position_updated)

func setup(player_stats: Dictionary, p_enemy: EnemyData, p_is_human: bool = true) -> void:
	setup_battle(player_stats, p_enemy, p_is_human)

func setup_battle(player_stats: Dictionary, p_enemy: EnemyData, p_is_human: bool = true, first_turn_key: String = "") -> void:
	is_human = p_is_human
	player_key = "human" if is_human else "sans"
	enemy_data = p_enemy
	
	if enemy_data:
		enemy_max_hp = enemy_data.max_hp
		enemy_hp = enemy_max_hp
		if enemy_sprite and enemy_data.sprite:
			enemy_sprite.texture = enemy_data.sprite
			
	active_monsters.clear()
	var monster_cell = BaseMonster.create_for_enemy(enemy_data)
	monster_cell.setup(enemy_data)
	active_monsters.append(monster_cell)
	foes = [{"data": enemy_data, "hp": enemy_hp, "max_hp": enemy_max_hp, "monster": monster_cell,
		"sprite": enemy_sprite, "head": null, "spareable": false, "state": "in", "node": null}]
	foe_index = 0
			
	if is_human:
		player_hp = player_stats.get("hp", 20)
		player_max_hp = player_stats.get("hp_max", 20)
		player_lv = player_stats.get("lv", 1)
		player_atk = GameManager.get_equipped_at("human")
		if stamina_bar: stamina_bar.visible = false
		if stamina_label: stamina_label.visible = false
		if sans_portrait: sans_portrait.visible = false
	else:
		# Sans always has 1 HP; Jamal (secret mode) has real HP stored in the same slot.
		player_hp = player_stats.get("hp", 1) if GameManager.secret_jamal else 1
		player_max_hp = player_stats.get("hp_max", 1) if GameManager.secret_jamal else 1
		player_lv = player_stats.get("lv", 1)
		player_atk = GameManager.get_equipped_at("sans")
		sans_stamina = player_stats.get("stamina", 100.0)
		sans_stamina_max = player_stats.get("stamina_max", 100.0)
		# Jamal (secret mode) is his own thing: no stamina, no Sans portrait.
		var sans_ui = not GameManager.secret_jamal
		if stamina_bar: stamina_bar.visible = sans_ui
		if stamina_label: stamina_label.visible = sans_ui
		if sans_portrait: sans_portrait.visible = sans_ui

	# The Human as an opponent (PvP): big and close, like Sans, pixels kept sharp.
	if enemy_data and enemy_data.name.to_lower() == "human" and enemy_sprite and enemy_data.sprite:
		enemy_sprite.visible = true
		enemy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		enemy_sprite.scale = Vector2(HUMAN_ENEMY_SCALE, HUMAN_ENEMY_SCALE)
		var h_h = enemy_data.sprite.get_height() * HUMAN_ENEMY_SCALE
		enemy_sprite.position = Vector2(576, 288 - h_h / 2.0)  # feet on the timer bar
	# Secret boss fight: Jamal, one big picture.
	elif enemy_data and enemy_data.name.to_lower() == "jamal" and enemy_sprite and enemy_data.sprite:
		enemy_sprite.visible = true
		enemy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var tex_h = float(enemy_data.sprite.get_height())
		enemy_sprite.scale = Vector2.ONE * (JAMAL_BATTLE_HEIGHT / tex_h)
		enemy_sprite.position = Vector2(576, 288 - JAMAL_BATTLE_HEIGHT / 2.0)  # feet on the timer bar
	# Check if Sans is the enemy actor (e.g. Human encounters Sans)
	elif enemy_data and enemy_data.name.to_lower().contains("sans"):
		pass   # (handled just below)
	# A monster: sharp pixels, its own size, feet on the top of the box; maybe a swaying head.
	elif enemy_data and enemy_sprite and enemy_data.sprite:
		_setup_monster_sprite()
	if enemy_data and enemy_data.name.to_lower().contains("sans"):
		if enemy_sprite: enemy_sprite.visible = false
		if sans_battle_actor == null:
			sans_battle_actor = SansBattleActor.new()
			# Big and close, right above the box (feet just over the timer bar at y≈288).
			sans_battle_actor.position = SANS_ACTOR_POS
			sans_battle_actor.scale = Vector2(SANS_ACTOR_SCALE, SANS_ACTOR_SCALE)
			sans_battle_actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(sans_battle_actor)
		sans_battle_actor.visible = true
		
	_update_soul_texture()
	_update_hud()
	
	# world.gd names the other player's battle data exactly "Sans" / "Human".
	is_pvp = enemy_data != null and enemy_data.name.to_lower() in ["sans", "human", "jamal"]
	is_pvp_multiplayer = is_pvp and GameManager.is_multiplayer
	if is_pvp:
		var opp = GameManager.world_state[_enemy_key()]
		enemy_max_hp = opp.get("hp_max", enemy_max_hp)
		enemy_hp = opp.get("hp", enemy_max_hp)
	
	# Moment of repetition check:
	# Sans stamina <= 33.33% AND Human HP > 75%
	var human_data = GameManager.world_state.get("human", {})
	var human_hp_curr = float(human_data.get("hp", 20))
	var human_hp_max_curr = float(human_data.get("hp_max", 20))
	var human_ratio = human_hp_curr / maxf(1.0, human_hp_max_curr)
	
	var sans_data = GameManager.world_state.get("sans", {})
	var s_stam_curr = float(sans_data.get("stamina", sans_stamina))
	var s_stam_max_curr = float(sans_data.get("stamina_max", 100.0))
	var sans_ratio = s_stam_curr / maxf(1.0, s_stam_max_curr)
	
	if sans_ratio <= 0.3334 and human_ratio > 0.75 and not GameManager.secret_jamal:
		_activate_moment_of_repetition()  # a Sans thing; Jamal's mode has none of it
	else:
		_play_standard_battle_music()
		_set_flavor_text("* " + (enemy_data.encounter_text if enemy_data else "Фроггит преграждает путь!"))
		
	if is_pvp_multiplayer:
		if first_turn_key != "":
			is_my_pvp_turn = (player_key == first_turn_key)
		else:
			is_my_pvp_turn = (player_key == "human")
			
		if not is_my_pvp_turn:
			_set_waiting_for_opponent("* Ожидайте действия игрока...")
		else:
			_set_my_turn()
	elif is_pvp and first_turn_key == _enemy_key():
		# Ambush: the other player was in the room first, so they attack first.
		_start_pvp_round.call_deferred(first_turn_key)
	else:
		_refresh_main_menu()

func _set_waiting_for_opponent(custom_text: String = "* Ожидайте действия игрока...") -> void:
	current_phase = BattlePhase.WAITING_FOR_OPPONENT
	is_my_pvp_turn = false
	soul_node.visible = false
	for lbl in sub_labels: lbl.visible = false
	for btn in buttons:
		btn.frame = 0
		btn.modulate = Color(0.35, 0.35, 0.35, 0.6)
	_set_flavor_text(custom_text)

# `text`: what the box shows — e.g. what the other player just did, so it isn't lost.
func _set_my_turn(text: String = "* Твой ход! Выбери действие.") -> void:
	current_phase = BattlePhase.MAIN_MENU
	is_my_pvp_turn = true
	main_cursor = 0
	for btn in buttons:
		btn.modulate = Color.WHITE
	_set_flavor_text(text)
	_refresh_main_menu()

func _build_ui() -> void:
	# Fullscreen Black BG
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(1920, 1080)
	bg.z_index = -10
	add_child(bg)
	
	# Arena Box
	bg_box = ColorRect.new()
	bg_box.position = default_box_pos
	bg_box.size = default_box_size
	bg_box.color = Color.BLACK
	add_child(bg_box)
	
	border_box = ReferenceRect.new()
	border_box.position = default_box_pos
	border_box.size = default_box_size
	border_box.border_color = Color.WHITE
	border_box.border_width = 4.0
	border_box.editor_only = false
	add_child(border_box)
	
	# Enemy Sprite
	enemy_sprite = Sprite2D.new()
	enemy_sprite.position = Vector2(576, 185)
	enemy_sprite.scale = Vector2(2.0, 2.0)
	add_child(enemy_sprite)
	
	# Flavor Text inside Box
	flavor_label = Label.new()
	flavor_label.position = default_box_pos + Vector2(30, 25)
	flavor_label.size = Vector2(default_box_size.x - 60, default_box_size.y - 50)
	flavor_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_res:
		flavor_label.add_theme_font_override("font", font_res)
		flavor_label.add_theme_font_size_override("font_size", 24)
	add_child(flavor_label)
	
	# Submenu Option Labels (up to 4)
	for i in range(4):
		var lbl = Label.new()
		if font_res:
			lbl.add_theme_font_override("font", font_res)
			lbl.add_theme_font_size_override("font_size", 22)
		lbl.visible = false
		add_child(lbl)
		sub_labels.append(lbl)
		
	# Buttons (FIGHT, ACT, ITEM, MERCY)
	var btn_xs = [330, 480, 640, 800]
	for i in range(4):
		var btn = Sprite2D.new()
		btn.texture = button_textures[i]
		btn.vframes = 2
		btn.frame = 0
		btn.position = Vector2(btn_xs[i], 580)
		add_child(btn)
		buttons.append(btn)
		
	# HUD (Name, LV, HP, Stamina)
	var name_lv_box = HBoxContainer.new()
	name_lv_box.position = Vector2(276, 515)
	name_lv_box.add_theme_constant_override("separation", 18)
	add_child(name_lv_box)
	
	name_label = Label.new()
	if font_res:
		name_label.add_theme_font_override("font", font_res)
		name_label.add_theme_font_size_override("font_size", 20)
	name_lv_box.add_child(name_label)
	
	lv_label = Label.new()
	if font_res:
		lv_label.add_theme_font_override("font", font_res)
		lv_label.add_theme_font_size_override("font_size", 20)
	name_lv_box.add_child(lv_label)
	
	var hp_prefix = Label.new()
	hp_prefix.name = "HpPrefix"
	hp_prefix.text = "HP"
	hp_prefix.position = Vector2(450, 517)
	if font_res:
		hp_prefix.add_theme_font_override("font", font_res)
		hp_prefix.add_theme_font_size_override("font_size", 14)
	add_child(hp_prefix)
	
	hp_bar = ProgressBar.new()
	hp_bar.position = Vector2(480, 517)
	hp_bar.size = Vector2(100, 18)
	hp_bar.show_percentage = false
	var bar_bg = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.7, 0, 0)
	var bar_fg = StyleBoxFlat.new()
	bar_fg.bg_color = Color(1.0, 0.9, 0.1)
	hp_bar.add_theme_stylebox_override("background", bar_bg)
	hp_bar.add_theme_stylebox_override("fill", bar_fg)
	add_child(hp_bar)
	
	hp_label = Label.new()
	hp_label.position = Vector2(590, 515)
	if font_res:
		hp_label.add_theme_font_override("font", font_res)
		hp_label.add_theme_font_size_override("font_size", 20)
	add_child(hp_label)
	
	# Sans Stamina Display
	stamina_bar = ProgressBar.new()
	stamina_bar.position = Vector2(670, 517)
	stamina_bar.size = Vector2(90, 18)
	stamina_bar.show_percentage = false
	var st_bg = StyleBoxFlat.new()
	st_bg.bg_color = Color(0.1, 0.1, 0.3)
	var st_fg = StyleBoxFlat.new()
	st_fg.bg_color = Color(0.3, 0.7, 1.0)
	stamina_bar.add_theme_stylebox_override("background", st_bg)
	stamina_bar.add_theme_stylebox_override("fill", st_fg)
	stamina_bar.visible = false
	add_child(stamina_bar)
	
	# Human's attack series (the "speedrunner" combo)
	combo_label = Label.new()
	combo_label.position = Vector2(670, 515)
	if font_res:
		combo_label.add_theme_font_override("font", font_res)
		combo_label.add_theme_font_size_override("font_size", 20)
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	combo_label.visible = false
	add_child(combo_label)

	stamina_label = Label.new()
	stamina_label.text = "STAMINA"
	stamina_label.position = Vector2(770, 515)
	stamina_label.visible = false
	if font_res:
		stamina_label.add_theme_font_override("font", font_res)
		stamina_label.add_theme_font_size_override("font_size", 16)
	stamina_label.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
	add_child(stamina_label)
	
	# Sans Battle Portrait (indicates tired face / condition)
	sans_portrait = Sprite2D.new()
	sans_portrait.texture = SansFaces.tex("normal")
	sans_portrait.position = Vector2(412, 526)   # between the name and the HP bar, clear of "1 / 1"
	sans_portrait.scale = Vector2(0.65, 0.65)
	sans_portrait.visible = false
	add_child(sans_portrait)
	
	# Music Player for battle and Moment of Repetition
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	add_child(music_player)
	
	# Soul Cursor / Dodge Soul
	soul_node = CharacterBody2D.new()
	soul_node.z_index = 20
	var soul_spr = Sprite2D.new()
	soul_spr.name = "Sprite"
	soul_node.add_child(soul_spr)
	var soul_col = CollisionShape2D.new()
	var circ = CircleShape2D.new()
	circ.radius = 7.0
	soul_col.shape = circ
	soul_node.add_child(soul_col)
	add_child(soul_node)
	_update_soul_texture()
	
	# Bullets Container
	bullets_container = Node2D.new()
	bullets_container.z_index = 15
	add_child(bullets_container)
	
	# Speech Bubble
	_create_speech_bubble()
	
	# Attack Minigame UI
	_create_minigame_ui()
	
	# Sans Rule-Breaking Bone QTE UI
	
	# Sans Manual Attack Panel (Q Blaster, Z Blue Soul)


func _create_speech_bubble() -> void:
	speech_bubble = PanelContainer.new()
	speech_bubble.z_index = 25
	speech_bubble.visible = false
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = Color.BLACK
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	speech_bubble.add_theme_stylebox_override("panel", style)
	speech_bubble.position = Vector2(650, 140)
	
	speech_label = Label.new()
	speech_label.add_theme_color_override("font_color", Color.BLACK)
	if font_res:
		speech_label.add_theme_font_override("font", font_res)
		speech_label.add_theme_font_size_override("font_size", 18)
	speech_bubble.add_child(speech_label)
	add_child(speech_bubble)

func _create_minigame_ui() -> void:
	minigame_container = Node2D.new()
	minigame_container.visible = false
	minigame_container.z_index = 10
	add_child(minigame_container)

	# The target board: brighter towards the centre line = harder hit.
	var board = ATTACK_TARGET.new()
	minigame_container.add_child(board)
	board.setup(Rect2(default_box_pos + Vector2(10, 10), default_box_size - Vector2(20, 20)),
		default_box_pos.x + default_box_size.x / 2.0)

	target_line = ColorRect.new()
	target_line.size = Vector2(8, default_box_size.y - 20)
	target_line.position = default_box_pos + Vector2(default_box_size.x / 2.0 - 4, 10)
	target_line.color = Color(1, 1, 1, 0.4)
	minigame_container.add_child(target_line)
	
	attack_line = ColorRect.new()
	attack_line.size = Vector2(12, default_box_size.y - 20)
	attack_line.color = Color.WHITE
	minigame_container.add_child(attack_line)

func _update_soul_texture(soul_frame: int = 0) -> void:
	var spr = soul_node.get_node_or_null("Sprite") as Sprite2D
	if spr:
		if is_human:
			var tex_path = "res://sprites/player/Frisk/simple/soul_human.png"
			if ResourceLoader.exists(tex_path):
				spr.texture = load(tex_path)
				spr.hframes = 8
				spr.vframes = 1
				spr.frame = soul_frame
				spr.flip_v = false
		else:
			var tex_path = "res://sprites/player/Sans/simple/soul_sans.png"
			if ResourceLoader.exists(tex_path):
				spr.texture = load(tex_path)
				spr.hframes = 1
				spr.vframes = 1
				spr.frame = 0
				spr.flip_v = false
			elif ResourceLoader.exists("res://sprites/enemies/enemy_souls.png"):
				spr.texture = load("res://sprites/enemies/enemy_souls.png")
				spr.hframes = 1
				spr.vframes = 1
				spr.frame = 0
				spr.flip_v = false
			elif ResourceLoader.exists("res://sprites/general/soul_white.png"):
				spr.texture = load("res://sprites/general/soul_white.png")
				spr.hframes = 1
				spr.vframes = 1
				spr.frame = 0
				spr.flip_v = false
		spr.rotation = 0.0
		spr.flip_h = false
		spr.scale = Vector2(1.0, 1.0)
		spr.modulate = Color.WHITE

func _update_hud() -> void:
	var p_name = GameManager.world_state[player_key].get("name", "Chara" if is_human else "Sans")
	name_label.text = p_name.to_upper()
	lv_label.text = "LV " + str(player_lv)
	
	hp_bar.max_value = player_max_hp
	hp_bar.value = player_hp
	hp_label.text = "%d / %d" % [player_hp, player_max_hp]
	_layout_hp_bar()

	if is_instance_valid(combo_label):
		var c = _combo()
		combo_label.visible = _combo_enabled() and c > 0
		combo_label.text = "СЕРИЯ ×%d" % c

	if not is_human:
		stamina_bar.max_value = sans_stamina_max
		stamina_bar.value = sans_stamina
		_refresh_sans_face()

# The HP bar is as long as MAX HP (GameManager.hp_bar_width); the numbers follow it, and
# what stands to the right (series / stamina) moves on only if the bar reaches it.
func _layout_hp_bar() -> void:
	var w: float = GameManager.hp_bar_width(player_max_hp)
	hp_bar.size = Vector2(w, hp_bar.size.y)
	hp_label.position.x = hp_bar.position.x + w + 12.0
	var after := maxf(670.0, hp_label.position.x + hp_label.get_minimum_size().x + 24.0)
	combo_label.position.x = after
	stamina_bar.position.x = after
	stamina_label.position.x = after + 100.0


func _activate_moment_of_repetition() -> void:
	is_moment_of_repetition = true
	_set_flavor_text("* Чувствуется эффект дежавю...\n* Момент повторения.")
	if is_instance_valid(stamina_bar):
		stamina_bar.modulate = Color(0.4, 0.8, 1.0)
	
	_refresh_sans_face()
	if is_instance_valid(sans_battle_actor):
		sans_battle_actor.set_tired(true)
		
	# Search for the custom track composed by user
	var music_tracks = [
		"res://music/moment_of_repetition.mp3",
		"res://music/moment_of_repetition.ogg",
		"res://music/moment_of_repetition.wav",
		"res://music/MomentOfRepetition.mp3",
		"res://music/MomentOfRepetition.ogg",
		"res://music/Moment_of_repetition.mp3",
		"res://music/Moment_of_repetition.ogg"
	]
	var found_stream: AudioStream = null
	for m_path in music_tracks:
		if ResourceLoader.exists(m_path):
			found_stream = load(m_path)
			break
			
	if is_instance_valid(music_player):
		if found_stream:
			music_player.stream = found_stream
			music_player.play()
		else:
			print("[BattleCore] 'moment_of_repetition' audio track not found in res://music/, waiting for file.")

func _play_standard_battle_music() -> void:
	if is_instance_valid(music_player):
		if enemy_data and enemy_data.battle_music:
			music_player.stream = enemy_data.battle_music
			music_player.play()

func _process(delta: float) -> void:
	_handle_idle_animation(delta)
	if not is_human and is_instance_valid(sans_portrait) and sans_portrait.visible:
		_idle_face_tick(delta)
	
	if i_frame_timer > 0.0:
		i_frame_timer -= delta
		soul_node.modulate.a = 0.4 if fmod(i_frame_timer * 12.0, 2.0) > 1.0 else 1.0
	else:
		soul_node.modulate.a = 1.0
		
	match current_phase:
		BattlePhase.ATTACK_MINIGAME:
			_process_attack_minigame(delta)
		BattlePhase.DODGE_PHASE:
			_process_dodge_phase(delta)
	# the page counter goes away together with the options
	if _page_label and _page_label.visible and not sub_labels[0].visible:
		_page_label.visible = false

func _setup_monster_sprite() -> void:
	enemy_sprite.visible = true
	enemy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	enemy_sprite.scale = Vector2.ONE * enemy_data.battle_scale
	enemy_sprite.position = Vector2(576, MONSTER_FEET_Y - enemy_data.sprite.get_height() * enemy_data.battle_scale / 2.0)
	if enemy_data.head_sprite:
		if enemy_head == null:
			enemy_head = Sprite2D.new()
			enemy_head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			enemy_sprite.add_child(enemy_head)
		enemy_head.texture = enemy_data.head_sprite
		enemy_head.visible = true
	elif enemy_head:
		enemy_head.visible = false


# The head sways side to side and bobs a little; whole pixels, so it stays crisp.
func _sway_head(delta: float) -> void:
	if enemy_head == null or not enemy_head.visible:
		return
	_enemy_head_t += delta
	var s := enemy_data.head_sway if enemy_data else 2.0
	enemy_head.position = Vector2(roundf(sin(_enemy_head_t * 2.2) * s), roundf(absf(cos(_enemy_head_t * 2.2)) * s * 0.5))


func _handle_idle_animation(delta: float) -> void:
	_sway_head(delta)
	if foes.size() > 1:
		enemy_idle_timer += delta
		if enemy_idle_timer >= 0.55:
			enemy_idle_timer = 0.0
			enemy_idle_frame = 1 - enemy_idle_frame
			for f in foes:
				if f["data"].sprite_frame2 and is_instance_valid(f["sprite"]):
					f["sprite"].texture = f["data"].sprite_frame2 if enemy_idle_frame == 1 else f["data"].sprite
		return
	if not enemy_data or not enemy_data.sprite_frame2: return
	enemy_idle_timer += delta
	if enemy_idle_timer >= 0.55:
		enemy_idle_timer = 0.0
		enemy_idle_frame = 1 - enemy_idle_frame
		enemy_sprite.texture = enemy_data.sprite_frame2 if enemy_idle_frame == 1 else enemy_data.sprite

# ════════════════════════════════════════
#  INPUT & MENU
# ════════════════════════════════════════
func _unhandled_input(event: InputEvent) -> void:
	if current_phase == BattlePhase.PVP_ROUND:
		return  # the round reads its own input

	if not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
		
	match current_phase:
		BattlePhase.WAITING_FOR_OPPONENT:
			return
		BattlePhase.MAIN_MENU:
			_input_main_menu(event)
		BattlePhase.SUB_MENU_FIGHT, BattlePhase.SUB_MENU_ACT, BattlePhase.SUB_MENU_ITEM, BattlePhase.SUB_MENU_MERCY:
			_input_sub_menu(event)
		BattlePhase.ATTACK_MINIGAME:
			if event.is_action_pressed("interact") or event.keycode == KEY_Z:
				_execute_attack_hit()
		BattlePhase.DIALOGUE_RESULT:
			if event.is_action_pressed("interact") or event.keycode == KEY_Z:
				_finish_dialogue_result()
		BattlePhase.VICTORY:
			if event.is_action_pressed("interact") or event.keycode == KEY_Z:
				_finish_battle_with_outcome(current_outcome)
		BattlePhase.DODGE_PHASE:
			if event.physical_keycode in [KEY_X, KEY_SHIFT]:
				_sans_blink()

func _input_main_menu(event: InputEvent) -> void:
	if current_phase == BattlePhase.WAITING_FOR_OPPONENT or (is_pvp_multiplayer and not is_my_pvp_turn):
		return
	if event.is_action_pressed("ui_right") or event.keycode in [KEY_RIGHT, KEY_D]:
		main_cursor = (main_cursor + 1) % 4
		_refresh_main_menu()
	elif event.is_action_pressed("ui_left") or event.keycode in [KEY_LEFT, KEY_A]:
		main_cursor = (main_cursor - 1 + 4) % 4
		_refresh_main_menu()
	elif event.is_action_pressed("interact") or event.keycode == KEY_Z:
		_confirm_main_menu()

func _refresh_main_menu() -> void:
	if current_phase == BattlePhase.WAITING_FOR_OPPONENT:
		soul_node.visible = false
		for i in range(4):
			buttons[i].frame = 0
			buttons[i].modulate = Color(0.35, 0.35, 0.35, 0.6)
		return
		
	for i in range(4):
		buttons[i].frame = 1 if i == main_cursor else 0
		buttons[i].modulate = Color.WHITE
		
	# Soul position next to active button
	var btn = buttons[main_cursor]
	soul_node.visible = true
	soul_node.position = btn.position + Vector2(-42, 0)

func _confirm_main_menu() -> void:
	match main_cursor:
		0: _open_sub_fight()
		1: _open_sub_act()
		2: _open_sub_item()
		3: _open_sub_mercy()

func _open_sub_fight() -> void:
	if is_pvp:
		_start_pvp_round(player_key)
		return
	if _multi() and not _target_chosen:
		_open_target_list("fight")
		return
	current_phase = BattlePhase.SUB_MENU_FIGHT
	if is_human:
		sub_options = [enemy_data.name if enemy_data else "Froggit"]
	else:
		sub_options = ["Кости", "Бластер", "Нож" if _sans_has_knife() else "Нож (нет)", "Форсаж"]
	sub_cursor = 0
	_render_sub_options()

func _open_sub_act() -> void:
	if _multi() and not _target_chosen and not _jamal_mode():
		_open_target_list("act")
		return
	current_phase = BattlePhase.SUB_MENU_ACT
	if _jamal_mode():
		sub_options = JAMAL_MODE_ACTS[player_key].keys()   # each side has its own list
	elif is_human:
		if active_monster:
			sub_options = active_monster.get_act_options(true)
		else:
			sub_options = enemy_data.act_options if (enemy_data and enemy_data.act_options.size() > 0) else ["Check"]
	else:
		sans_act_category = ""
		var has_human = (enemy_data and enemy_data.name.to_lower().contains("human"))
		sub_options = ["Я", "Противник"] if not has_human else ["Я", "Противник", "Человек"]
	sub_cursor = 0
	_render_sub_options()

func _open_sub_item() -> void:
	current_phase = BattlePhase.SUB_MENU_ITEM
	var inv = GameManager.world_state[player_key].get("inventory", [])
	sub_options = []
	for item_id in inv:
		var d = GameManager.get_item_data(item_id)
		sub_options.append(d.get("name", item_id))
	if sub_options.is_empty():
		sub_options = ["— Пусто —"]
	sub_cursor = 0
	_render_sub_options()

func _open_sub_mercy() -> void:
	if forced_kill_on_mercy and not is_human:
		_force_overdrive_kill()
		return
	current_phase = BattlePhase.SUB_MENU_MERCY
	# The Jamal fight has nowhere to run to: mercy (from both) or to the end.
	sub_options = ["Пощада (Spare)"] if (_jamal_mode() or (enemy_data and enemy_data.no_flee)) else ["Пощада (Spare)", "Сбежать (Flee)"]
	sub_cursor = 0
	_render_sub_options()

func _render_sub_options() -> void:
	flavor_label.visible = false
	for lbl in sub_labels: lbl.visible = false
	
	# Layout 2x2 grid in arena box; more than 4 options (a full bag) go on pages of 4.
	var base_pos = default_box_pos + Vector2(60, 40)
	var col_offset = 240
	var row_offset = 50
	var page = sub_cursor / 4
	_show_sub_page(page)

	for i in range(4):
		if page * 4 + i >= sub_options.size(): break
		var col = i % 2
		var row = i / 2
		var lbl = sub_labels[i]
		lbl.text = "* " + sub_options[page * 4 + i]
		lbl.position = base_pos + Vector2(col * col_offset, row * row_offset)
		lbl.visible = true
		
		# Mercy spare highlight yellow if spareable
		if current_phase == BattlePhase.SUB_MENU_MERCY and i == 0 and is_spareable:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.016))
		elif current_phase == BattlePhase.SUB_MENU_FIGHT and not is_human and i == 3:
			# Forsage highlighted in cyan
			lbl.add_theme_color_override("font_color", Color(0.3, 0.85, 1.0))
		elif current_phase == BattlePhase.SUB_MENU_FIGHT and not is_human and i == 2 and not _sans_has_knife():
			# Knife: grey until Sans finds it in the Ruins
			lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
		else:
			lbl.add_theme_color_override("font_color", Color.WHITE)
			
	_refresh_sub_cursor()

var _shown_page := -1
var _page_label: Label

# "СТР. 2/3" under the options when there is more than one page.
func _show_sub_page(page: int) -> void:
	_shown_page = page
	var pages = int(ceil(sub_options.size() / 4.0))
	if _page_label == null:
		_page_label = Label.new()
		if font_res:
			_page_label.add_theme_font_override("font", font_res)
			_page_label.add_theme_font_size_override("font_size", 18)
		_page_label.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
		add_child(_page_label)
	_page_label.position = default_box_pos + Vector2(default_box_size.x - 130, default_box_size.y - 36)
	_page_label.text = "СТР. %d/%d" % [page + 1, pages]
	_page_label.visible = pages > 1

func _refresh_sub_cursor() -> void:
	if sub_cursor / 4 != _shown_page:
		_render_sub_options()   # moved onto another page
		return
	var idx = sub_cursor % 4
	if idx < sub_labels.size() and sub_labels[idx].visible:
		var target_lbl = sub_labels[idx]
		soul_node.visible = true
		soul_node.position = target_lbl.position + Vector2(-22, 14)

func _input_sub_menu(event: InputEvent) -> void:
	var count = sub_options.size()
	if count <= 0: return
	
	if event.is_action_pressed("run") or event.keycode in [KEY_X, KEY_ESCAPE]:
		if current_phase == BattlePhase.SUB_MENU_ACT and not is_human and sans_act_category != "":
			sans_act_category = ""
			var has_human = (enemy_data and enemy_data.name.to_lower().contains("human"))
			sub_options = ["Я", "Противник"] if not has_human else ["Я", "Противник", "Человек"]
			sub_cursor = 0
			_render_sub_options()
			return
		_back_to_main_menu()
		return
		
	if event.is_action_pressed("ui_down") or event.keycode in [KEY_DOWN, KEY_S]:
		if count > 2:
			sub_cursor = (sub_cursor + 2) % count
			_refresh_sub_cursor()
	elif event.is_action_pressed("ui_up") or event.keycode in [KEY_UP, KEY_W]:
		if count > 2:
			sub_cursor = (sub_cursor - 2 + count) % count
			_refresh_sub_cursor()
	elif event.is_action_pressed("ui_right") or event.keycode in [KEY_RIGHT, KEY_D]:
		sub_cursor = (sub_cursor + 1) % count
		_refresh_sub_cursor()
	elif event.is_action_pressed("ui_left") or event.keycode in [KEY_LEFT, KEY_A]:
		sub_cursor = (sub_cursor - 1 + count) % count
		_refresh_sub_cursor()
	elif event.is_action_pressed("interact") or event.keycode == KEY_Z:
		_confirm_sub_menu()

func _back_to_main_menu() -> void:
	_pick_target_for = ""
	current_phase = BattlePhase.MAIN_MENU
	sans_act_category = ""
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = true
	_refresh_main_menu()

func _confirm_sub_menu() -> void:
	if _pick_target_for != "":
		var kind := _pick_target_for
		_pick_target_for = ""
		_focus(_target_ids[sub_cursor])
		_target_chosen = true
		if kind == "fight":
			if is_human:
				sans_chose_fight = false
				_start_attack_minigame()
			else:
				_open_sub_fight()
		else:
			_open_sub_act()
		_target_chosen = false
		return
	match current_phase:
		BattlePhase.SUB_MENU_FIGHT:
			if is_human:
				sans_chose_fight = false
				_start_attack_minigame()
			else:
				_confirm_sans_fight_choice()
		BattlePhase.SUB_MENU_ACT:
			sans_chose_fight = false
			if is_human or _jamal_mode():
				_execute_act_choice()
			else:
				_confirm_sans_act_choice()
		BattlePhase.SUB_MENU_ITEM:
			sans_chose_fight = false
			_execute_item_choice()
		BattlePhase.SUB_MENU_MERCY:
			sans_chose_fight = false
			_execute_mercy_choice()

# ════════════════════════════════════════
#  FIGHT MINIGAME
# ════════════════════════════════════════
func _start_attack_minigame() -> void:
	current_phase = BattlePhase.ATTACK_MINIGAME
	for lbl in sub_labels: lbl.visible = false
	soul_node.visible = false
	
	minigame_container.visible = true
	attack_speed = ATTACK_SPEED_BASE
	if _combo_enabled() and not sans_knife_attack:
		attack_speed *= 1.0 + COMBO_SPEED_STEP * mini(_combo(), COMBO_SPEED_MAX)
	attack_pos = default_box_pos.x + 10
	attack_line.position.x = attack_pos
	attack_line.position.y = default_box_pos.y + 10
	attack_active = true

func _process_attack_minigame(delta: float) -> void:
	if not attack_active: return
	attack_pos += attack_speed * delta
	attack_line.position.x = attack_pos
	
	# Reached end of box -> miss!
	if attack_pos >= default_box_pos.x + default_box_size.x - 20:
		_execute_attack_miss()

func _execute_attack_hit() -> void:
	if not attack_active: return
	attack_active = false
	
	var target_x = target_line.position.x + 4
	var dist = abs(attack_pos + 6 - target_x)
	var e_def = enemy_data.defense if enemy_data else 5
	var base_dmg = max(1, player_atk - int(e_def / 2))
	var dmg = 0
	
	if not is_human:
		# Sans hits for 1, always. With the knife a better stop gives more cuts, not bigger ones.
		var hits := 1
		if sans_knife_attack:
			sans_knife_attack = false
			hits = SANS_KNIFE_HITS[0] if dist < 16 else (SANS_KNIFE_HITS[1] if dist < 45 else SANS_KNIFE_HITS[2])
		else:
			_spawn_ground_bones_under_enemy()
		_finish_sans_strike(hits)
		return
	else:
		if dist < 16:
			dmg = max(11, int(round(base_dmg * 1.5)) + 2)
		elif dist < 45:
			dmg = base_dmg
		elif dist < 100:
			dmg = max(1, int(base_dmg * 0.7))
		else:
			dmg = max(1, int(base_dmg * 0.4))
		if _combo_enabled():
			# the bonus comes from the series built so far; this hit then grows, keeps or breaks it
			dmg = int(round(dmg * (1.0 + COMBO_DMG_STEP * mini(_combo(), COMBO_DMG_MAX))))
			if dist < 16:
				_set_combo(_combo() + 1)
			elif dist >= 45:
				_set_combo(0)

	_apply_damage_to_enemy(dmg)


func _finish_sans_strike(hits: int) -> void:
	await _sans_hit_stream(hits, 0.12)
	await get_tree().create_timer(0.8).timeout
	minigame_container.visible = false
	if enemy_hp <= 0:
		_win_battle()
	else:
		_start_enemy_turn()


# ── Human's series ──
func _combo_enabled() -> bool:
	return is_human and not is_pvp and not (enemy_data and enemy_data.training)

func _combo() -> int:
	return int(GameManager.world_state.get("human", {}).get("combo", 0))

func _set_combo(value: int) -> void:
	var old = _combo()
	GameManager.world_state["human"]["combo"] = value
	if value == 0 and old > 0:
		_show_floating_text("СЕРИЯ ПРЕРВАНА", Color(0.7, 0.7, 0.7))
	_update_hud()

func _execute_attack_miss() -> void:
	attack_active = false
	sans_chose_fight = false
	sans_knife_attack = false
	if _combo_enabled():
		_set_combo(0)
	_show_floating_text("MISS", Color(0.7, 0.7, 0.7))
	await get_tree().create_timer(1.0).timeout
	minigame_container.visible = false
	_start_enemy_turn()

func _shake_screen(duration: float = 0.3, intensity: float = 8.0) -> void:
	var tw = create_tween()
	var steps = int(duration / 0.04)
	for i in range(steps):
		var offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
		tw.tween_property(self, "position", offset, 0.04)
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)

var _shake_tw: Tween
var _enemy_home_x := 0.0

func _shake_enemy() -> void:
	# a new shake on top of a running one starts from the true spot, so the sprite never drifts
	if _shake_tw and _shake_tw.is_running():
		_shake_tw.kill()
		enemy_sprite.position.x = _enemy_home_x
	else:
		_enemy_home_x = enemy_sprite.position.x
	var orig_x = _enemy_home_x
	var tw = create_tween()
	_shake_tw = tw
	tw.tween_property(enemy_sprite, "position:x", orig_x - 8, 0.04)
	tw.tween_property(enemy_sprite, "position:x", orig_x + 8, 0.04)
	tw.tween_property(enemy_sprite, "position:x", orig_x - 4, 0.04)
	tw.tween_property(enemy_sprite, "position:x", orig_x, 0.04)

func _confirm_sans_fight_choice() -> void:
	match sub_cursor:
		0: # Кости
			if sans_stamina < 5.0:
				_show_dialogue_result("* Недостаточно сил для атаки костями!\n* Санс слишком истощён.")
				return
			sans_stamina = maxf(0.0, sans_stamina - 5.0)
			GameManager.use_stamina(5.0)
			_update_hud()
			sans_chose_fight = true
			_execute_sans_fight_bones()
		1: # Бластер
			_execute_sans_gaster_blaster()
		2: # Нож — only once Sans has picked it up in the Ruins (he can take it from the Human)
			if not _sans_has_knife():
				_show_dialogue_result("* У вас пока нет ножа.\n* (Этот предмет ещё предстоит найти в Руинах!)")
				return
			if sans_stamina < SANS_KNIFE_COST:
				_show_dialogue_result("* Нет сил даже на нож.\n* Санс слишком истощён.")
				return
			sans_stamina = maxf(0.0, sans_stamina - SANS_KNIFE_COST)
			GameManager.use_stamina(SANS_KNIFE_COST)
			_update_hud()
			sans_knife_attack = true
			flash_sans_face("serious", 2.0)
			_start_attack_minigame()   # the same timing bar as the Human's
		3: # Форсаж
			_execute_sans_overdrive()

func _confirm_sans_act_choice() -> void:
	if sans_act_category == "":
		var has_human = (enemy_data and enemy_data.name.to_lower().contains("human"))
		match sub_cursor:
			0: # "Я"
				sans_act_category = "self"
				sub_options = ["Отдохнуть", "Приготовиться"]
				sub_cursor = 0
				_render_sub_options()
			1: # "Противник"
				sans_act_category = "enemy"
				if active_monster:
					sub_options = active_monster.get_act_options(false)
				else:
					sub_options = enemy_data.act_options if (enemy_data and enemy_data.act_options.size() > 0) else ["Check"]
				sub_cursor = 0
				_render_sub_options()
			2: # "Человек"
				if has_human:
					sans_act_category = "human"
					sub_options = ["Оценить дистанцию", "Холодный расчёт"]
					sub_cursor = 0
					_render_sub_options()
	else:
		match sans_act_category:
			"self":
				if sub_cursor == 0:
					sans_battle_buff = "rest"
					_show_dialogue_result("* Санс решил перевести дух.\n* Скорость души снизится, но стамина будет восстанавливаться!")
				else:
					sans_battle_buff = "focus"
					_show_dialogue_result("* Санс сконцентрировался.\n* Душа быстрее, а увороты тратят на 50% меньше сил!")
			"enemy":
				_execute_act_choice()
			"human":
				var h = GameManager.get_human()
				var h_room = h.get("room", "Room_01")
				if sub_cursor == 0:
					_show_dialogue_result("* Человек сейчас находится в %s.\n* Ты ощущаешь его присутствие в Руинах." % h_room)
				else:
					_show_dialogue_result("* Санс рассчитывает время.\n* «нужно действовать на шаг впереди...»")

# Sans's bones against a monster. Every bone that lands does exactly 1 damage.
#   1. On choosing «Кости»: three bones burst up under the monster — 1 + 1 + 1, free.
#   2. Then the monster attacks, and WHILE Sans dodges, SANS_BONE_COUNT times a bone
#      appears left or right of the monster with a Z circle. Press Z when the shrinking
#      ring meets the button: a volley of SANS_VOLLEY bones flies in, 1 damage each.
#      Early or late = the bone drops.
#   Up to 3 + 5×3 = 18 a turn: a Froggit (30 HP) falls in two turns.
const Z_PROMPT = preload("res://scripts/battle/z_prompt.gd")
const SANS_GROUND_BONES := 3
const SANS_BONE_COUNT := 5
const SANS_VOLLEY := 3              # bones per timely Z
const SANS_VOLLEY_GAP := 0.3        # seconds between bones of a volley
const SANS_BONE_RING_TIME := 0.7    # how fast the ring closes (smaller = harder)
const SANS_BARRAGE_FIRST := 0.4     # seconds into the dodge before the first circle
const SANS_BARRAGE_SLOT := 1.4      # seconds from one circle to the next
const SANS_BARRAGE_DODGE_TIME := 8.0  # the dodge lasts long enough for all five

# ── Sans's face in the corner (SansFaces) ──
# His state picks it (stamina, stress); a moment of something else on top: a blue eye
# while he attacks, worry when a hit costs him stamina, serious after a kill, and now
# and then a wink / a look aside while he thinks in the menu.
var _face_flash := ""
var _face_flash_until := 0
var _idle_face_in := 4.0

func _sans_face() -> String:
	if _face_flash != "" and Time.get_ticks_msec() < _face_flash_until:
		return _face_flash
	if is_moment_of_repetition:
		return "closed"
	var stress: float = GameManager.world_state["sans"].get("stress", 0.0)
	return SansFaces.mood(sans_stamina / maxf(1.0, sans_stamina_max), stress)


func _refresh_sans_face() -> void:
	if is_instance_valid(sans_portrait):
		sans_portrait.texture = SansFaces.tex(_sans_face())


func flash_sans_face(face: String, seconds: float) -> void:
	if is_human:
		return
	_face_flash = face
	_face_flash_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	_refresh_sans_face()
	get_tree().create_timer(seconds + 0.05).timeout.connect(_refresh_sans_face)


func _idle_face_tick(delta: float) -> void:
	if current_phase != BattlePhase.MAIN_MENU or _sans_face() != "normal":
		return
	_idle_face_in -= delta
	if _idle_face_in <= 0.0:
		_idle_face_in = randf_range(4.0, 8.0)
		flash_sans_face(SansFaces.IDLE_LOOKS.pick_random(), 0.7)


func _sans_path_thought_on_attack() -> void:
	if GameManager.sans_path == "persistence":
		SansThoughts.say("прости.", 2.0)


func _execute_sans_fight_bones() -> void:
	flash_sans_face("blue_eye", 2.5)
	_sans_path_thought_on_attack()
	for lbl in sub_labels: lbl.visible = false
	soul_node.visible = false
	flavor_label.visible = false
	current_phase = BattlePhase.SANS_BONES

	_spawn_varied_bone_attack(1)
	for i in SANS_GROUND_BONES:
		_sans_hit()
		await get_tree().create_timer(0.08).timeout
	await get_tree().create_timer(0.5).timeout
	if enemy_hp <= 0:
		_win_battle()
	else:
		_start_enemy_turn()   # the Z circles come during the dodge (_sans_bone_barrage)


func _barrage_on() -> bool:
	return is_inside_tree() and current_phase == BattlePhase.DODGE_PHASE and enemy_hp > 0


# Runs alongside the dodge phase after Sans chose «Кости».
func _sans_bone_barrage() -> void:
	await get_tree().create_timer(SANS_BARRAGE_FIRST).timeout
	for i in SANS_BONE_COUNT:
		if not _barrage_on():
			return
		var slot_end := Time.get_ticks_msec() + int(SANS_BARRAGE_SLOT * 1000.0)
		var e_pos = enemy_sprite.position
		var side = -1.0 if randf() < 0.5 else 1.0
		var start = Vector2(e_pos.x + side * 230.0, e_pos.y + randf_range(-30.0, 25.0))
		var bone = Sprite2D.new()
		bone.texture = bone_horiz_tex
		bone.scale = Vector2(1.0, 1.3)
		bone.position = start
		bone.z_index = 28
		add_child(bone)
		var prompt = Z_PROMPT.new()
		prompt.font = font_res
		prompt.duration = SANS_BONE_RING_TIME
		prompt.position = start + Vector2(0, -30)
		prompt.z_index = 40
		add_child(prompt)

		var result := ""
		while result == "":
			await get_tree().process_frame
			if not _barrage_on():
				bone.queue_free()
				prompt.queue_free()
				return
			if Input.is_action_just_pressed("interact"):
				result = prompt.result_for_press()
			elif prompt.expired():
				result = "miss"
		prompt.finish(result)
		get_tree().create_timer(0.3).timeout.connect(prompt.queue_free)

		if result == "hit":
			_fire_volley(bone, start, side, e_pos)
		else:
			var tw = create_tween()
			tw.tween_property(bone, "position:y", bone.position.y + 40.0, 0.25)
			tw.parallel().tween_property(bone, "modulate:a", 0.0, 0.25)
			tw.tween_callback(bone.queue_free)

		while Time.get_ticks_msec() < slot_end:
			await get_tree().process_frame


# The shown bone goes first, two more follow from the same side.
func _fire_volley(bone: Sprite2D, start: Vector2, side: float, e_pos: Vector2) -> void:
	var volley = [bone]
	for k in SANS_VOLLEY - 1:
		var extra = bone.duplicate()
		extra.position = start + Vector2(side * 18.0 * (k + 1), randf_range(-18.0, 18.0))
		add_child(extra)
		volley.append(extra)
	for b in volley:
		_fly_bone_into_enemy(b, Vector2(e_pos.x - side * 12.0, e_pos.y + randf_range(-15.0, 15.0)))
		await get_tree().create_timer(SANS_VOLLEY_GAP).timeout
	await get_tree().create_timer(0.15).timeout
	_win_if_killed_in_dodge()


# The bones finished the monster mid-dodge: stop its attack, box back, victory.
func _win_if_killed_in_dodge() -> void:
	if enemy_hp > 0 or current_phase != BattlePhase.DODGE_PHASE:
		return
	current_phase = BattlePhase.BOX_RESIZING
	_clear_bullets()
	soul_node.visible = false
	set_blue_soul(false)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(bg_box, "size", default_box_size, 0.25)
	tw.tween_property(bg_box, "position", default_box_pos, 0.25)
	tw.tween_property(border_box, "size", default_box_size, 0.25)
	tw.tween_property(border_box, "position", default_box_pos, 0.25)
	await tw.finished
	_win_battle()


func _fly_bone_into_enemy(bone: Sprite2D, target: Vector2) -> void:
	var tw = create_tween()
	tw.tween_property(bone, "position", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_sans_hit)
	tw.tween_property(bone, "modulate:a", 0.0, 0.08)
	tw.tween_callback(bone.queue_free)

const SANS_BLASTER_TICKS := 10       # hits of 1 while the beam holds
const SANS_BLASTER_TICK_GAP := 0.08

func _execute_sans_gaster_blaster() -> void:
	flash_sans_face("blue_eye", 2.5)
	_sans_path_thought_on_attack()
	if sans_stamina < 12.5:
		_show_dialogue_result("* Недостаточно сил для призыва Бластера!\n* (Нужно минимум 12.5 стамины)")
		return
		
	sans_stamina = maxf(0.0, sans_stamina - 12.5)
	GameManager.use_stamina(12.5)
	_update_hud()
	
	for lbl in sub_labels: lbl.visible = false
	soul_node.visible = false
	current_phase = BattlePhase.ENEMY_SPEECH
	flavor_label.visible = false
	
	var e_pos = enemy_sprite.position
	var blaster = Sprite2D.new()
	blaster.texture = blaster_textures[0]
	blaster.scale = Vector2(2.0, 2.0)
	var spawn_pos = Vector2(e_pos.x - 160, e_pos.y - 70)
	var target_pos = Vector2(e_pos.x - 110, e_pos.y - 20)
	blaster.position = spawn_pos
	
	# Calculate aim vector from blaster to enemy (texture mouth faces DOWN, so angle - PI/2):
	var aim_dir = (e_pos - target_pos).normalized()
	blaster.rotation = aim_dir.angle() - PI / 2.0
	blaster.z_index = 32
	add_child(blaster)
	
	var tw = create_tween()
	tw.tween_property(blaster, "position", target_pos, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	
	for frame_idx in range(1, 4):
		blaster.texture = blaster_textures[frame_idx]
		await get_tree().create_timer(0.06).timeout
		
	# Laser beam firing directly from the mouth through the enemy:
	var mouth_pos = blaster.position + aim_dir * 30.0
	var laser = Line2D.new()
	laser.z_index = 31
	laser.default_color = Color(1.0, 1.0, 1.0, 0.95)
	laser.width = 42.0
	laser.begin_cap_mode = Line2D.LINE_CAP_ROUND
	laser.end_cap_mode = Line2D.LINE_CAP_ROUND
	laser.add_point(mouth_pos)
	laser.add_point(mouth_pos + aim_dir * 700.0)
	add_child(laser)
	
	_shake_screen(0.35, 9.0)

	# the beam holds and grinds: a stream of 1s, not one big number
	for i in SANS_BLASTER_TICKS:
		_sans_hit()
		laser.width = 42.0 + randf_range(-5.0, 5.0)
		await get_tree().create_timer(SANS_BLASTER_TICK_GAP).timeout

	var tw2 = create_tween().set_parallel(true)
	tw2.tween_property(laser, "width", 0.0, 0.18)
	tw2.tween_property(blaster, "position", blaster.position - aim_dir * 45.0, 0.25)
	tw2.tween_property(blaster, "modulate:a", 0.0, 0.25)
	await tw2.finished
	
	laser.queue_free()
	blaster.queue_free()
	
	await get_tree().create_timer(0.4).timeout
	if enemy_hp <= 0:
		_win_battle()
	else:
		_start_enemy_turn()

const OVERDRIVE_GRACE := 0.36   # seconds the barrage keeps going after Z is let go

# ── Story: Sans's first fight (scripts/story/sans_intro.gd) ──
# MERCY is not his to choose: the soul jumps to FIGHT by itself and an overdrive runs
# until the enemy is dust, Z or no Z.
var forced_kill_on_mercy := false
var _overdrive_forced := false
signal mercy_overridden()

func _force_overdrive_kill() -> void:
	current_phase = BattlePhase.BOX_RESIZING          # nothing reacts to keys meanwhile
	mercy_overridden.emit()
	_shake_screen(0.25, 6.0)
	await get_tree().create_timer(0.35).timeout
	main_cursor = 0
	_refresh_main_menu()                               # the soul jumps to FIGHT
	_shake_screen(0.2, 4.0)
	await get_tree().create_timer(0.45).timeout
	_open_sub_fight()
	sub_cursor = 3                                     # "Форсаж"
	_refresh_sub_cursor()
	await get_tree().create_timer(0.45).timeout
	sans_stamina = maxf(sans_stamina, 5.0)
	_overdrive_forced = true
	_execute_sans_overdrive()


func _execute_sans_overdrive() -> void:
	flash_sans_face("blue_eye", 6.0)
	if sans_stamina < 5.0:
		_show_dialogue_result("* Санс слишком истощён для Форсажа!\n* Сил совсем не осталось.")
		return
		
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = false
	sans_chose_fight = false
	
	is_overdrive_active = true
	_clear_bullets()
	
	# Shrink box to dodge arena
	current_phase = BattlePhase.BOX_RESIZING
	var dodge_size = Vector2(220, 180)
	var dodge_pos = default_box_pos + Vector2((default_box_size.x - dodge_size.x) / 2.0, (default_box_size.y - dodge_size.y) / 2.0)
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(bg_box, "size", dodge_size, 0.22)
	tw.tween_property(bg_box, "position", dodge_pos, 0.22)
	tw.tween_property(border_box, "size", dodge_size, 0.22)
	tw.tween_property(border_box, "position", dodge_pos, 0.22)
	await tw.finished
	
	# Place soul in center of arena and enable dodge phase
	soul_node.visible = true
	soul_node.position = dodge_pos + dodge_size / 2.0
	current_soul_speed = 210.0
	dodge_timer = 0.0
	current_phase = BattlePhase.DODGE_PHASE
	
	if is_instance_valid(stamina_bar):
		stamina_bar.modulate = Color(0.2, 0.85, 1.0)
		
	# Start enemy attack pattern in arena so Sans must dodge during Overdrive!
	attack_pattern_index = 1 - attack_pattern_index
	if active_monster:
		active_monster.trigger_attack(self, attack_pattern_index, dodge_pos, dodge_size)
		
	var wave_idx: int = 0
	# The barrage runs while Z is held: the player decides how much stamina to pour in.
	# Letting go stops the bones; the dodge phase then finishes as usual.
	var hint = Label.new()
	hint.text = "ДЕРЖИ Z"
	hint.add_theme_font_override("font", font_res)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.3, 0.85, 1.0))
	hint.position = dodge_pos + Vector2(dodge_size.x / 2.0 - 44, -30)
	hint.z_index = 40
	hint.visible = not _overdrive_forced
	add_child(hint)
	var grace: float = 0.6   # a little longer at the start: time to press Z again after the menu
	while (sans_stamina > 0.0 or _overdrive_forced) and enemy_hp > 0 and current_phase == BattlePhase.DODGE_PHASE:
		if Input.is_action_pressed("interact") or _overdrive_forced:
			grace = OVERDRIVE_GRACE
		else:
			grace -= 0.12
			if grace <= 0.0:
				break
		var drain: float = 1.5
		sans_stamina = maxf(0.0, sans_stamina - drain)
		GameManager.use_stamina(drain)
		_update_hud()
		
		# Spawn bone wave:
		_spawn_varied_bone_attack(wave_idx)
		_sans_hit()

		# Every 5th wave, also fire an overdrive blaster: its beam adds a few more 1s
		if wave_idx > 0 and wave_idx % 5 == 0:
			_spawn_overdrive_blaster(wave_idx)
			_sans_hit_stream(3, 0.04)
			_shake_screen(0.15, 6.0)
			
		wave_idx += 1
		await get_tree().create_timer(0.12).timeout

	if is_instance_valid(hint):
		hint.queue_free()
	is_overdrive_active = false
	_overdrive_forced = false
	if is_instance_valid(stamina_bar):
		stamina_bar.modulate = Color.WHITE
		
	# Check battle outcome:
	if enemy_hp <= 0:
		_clear_bullets()
		soul_node.visible = false
		_win_battle()
		return
		
	if player_hp <= 0:
		# Player was hit with 0 stamina and took fatal hit
		return
		
	if sans_stamina <= 0.0:
		_clear_bullets()
		soul_node.visible = false
		GameManager.world_state["sans"]["exhausted"] = true
		
		current_phase = BattlePhase.BOX_RESIZING
		var tw_end = create_tween().set_parallel(true)
		tw_end.tween_property(bg_box, "size", default_box_size, 0.25)
		tw_end.tween_property(bg_box, "position", default_box_pos, 0.25)
		tw_end.tween_property(border_box, "size", default_box_size, 0.25)
		tw_end.tween_property(border_box, "position", default_box_pos, 0.25)
		await tw_end.finished
		
		_show_dialogue_result("* Санс полностью выдохся от Форсажа!\n* Стамина на нуле.")

func _spawn_overdrive_blaster(idx: int) -> void:
	var e_pos = enemy_sprite.position
	var is_right = (idx % 2 == 1)
	var b = Sprite2D.new()
	b.texture = blaster_textures[3]
	b.scale = Vector2(1.6, 1.6)
	var spawn_x = e_pos.x + (120 if is_right else -120)
	var spawn_pos = Vector2(spawn_x, e_pos.y - 25)
	b.position = spawn_pos
	
	var aim_dir = (e_pos - spawn_pos).normalized()
	b.rotation = aim_dir.angle() - PI / 2.0
	b.z_index = 32
	add_child(b)
	
	var mouth_pos = b.position + aim_dir * 24.0
	var laser = Line2D.new()
	laser.z_index = 31
	laser.default_color = Color(0.3, 0.85, 1.0, 0.95)
	laser.width = 28.0
	laser.begin_cap_mode = Line2D.LINE_CAP_ROUND
	laser.end_cap_mode = Line2D.LINE_CAP_ROUND
	laser.add_point(mouth_pos)
	laser.add_point(mouth_pos + aim_dir * 500.0)
	add_child(laser)
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(laser, "width", 0.0, 0.18)
	tw.tween_property(b, "position", b.position - aim_dir * 30.0, 0.22)
	tw.tween_property(b, "modulate:a", 0.0, 0.22)
	await tw.finished
	laser.queue_free()
	b.queue_free()

func _get_bone_texture() -> Texture2D:
	return bone_vert_tex

func _spawn_ground_bones_under_enemy() -> void:
	_spawn_varied_bone_attack(randi() % 3)

func _spawn_varied_bone_attack(hit_index: int) -> void:
	var pattern = hit_index % 3
	var e_pos = enemy_sprite.position
	var ground_y = e_pos.y + 45
	
	match pattern:
		0:
			# Pattern A: Lateral Cross Bones
			for dir in [-1.0, 1.0]:
				var b = Sprite2D.new()
				b.texture = bone_horiz_tex
				b.z_index = 28
				b.scale = Vector2(1.2, 1.4)
				b.position = Vector2(e_pos.x + dir * 110, e_pos.y)
				add_child(b)
				
				var tw = create_tween()
				tw.tween_property(b, "position:x", e_pos.x + dir * 15, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.08)
				tw.tween_property(b, "modulate:a", 0.0, 0.06)
				tw.chain().tween_callback(b.queue_free)
		1:
			# Pattern B: Fanning burst from below
			var angles = [-0.38, 0.0, 0.38]
			for a in angles:
				var b = Sprite2D.new()
				b.texture = bone_vert_tex
				b.z_index = 28
				b.scale = Vector2(1.2, 1.3)
				b.position = Vector2(e_pos.x + sin(a) * 30, ground_y + 35)
				b.rotation = a
				add_child(b)
				
				var tw = create_tween()
				var target_pos = Vector2(e_pos.x + sin(a) * 55, ground_y - 30)
				tw.tween_property(b, "position", target_pos, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.09)
				tw.tween_property(b, "position", Vector2(target_pos.x, ground_y + 40), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.chain().tween_callback(b.queue_free)
		2:
			# Pattern C: Wave Eruption
			var offsets = [-36, -12, 12, 36]
			for i in range(offsets.size()):
				var off = offsets[i]
				var b = Sprite2D.new()
				b.texture = bone_small_tex
				b.z_index = 28
				b.scale = Vector2(1.2, 1.2)
				b.position = Vector2(e_pos.x + off, ground_y + 30)
				add_child(b)
				
				var tw = create_tween()
				tw.tween_interval(i * 0.035)
				tw.tween_property(b, "position:y", ground_y - 28, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.07)
				tw.tween_property(b, "position:y", ground_y + 35, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.chain().tween_callback(b.queue_free)

func _apply_damage_to_enemy(dmg: int) -> void:
	var hp_before = enemy_hp
	enemy_hp = max(0, enemy_hp - dmg)
	_show_floating_text(str(dmg), Color(1.0, 0.15, 0.15))
	_show_enemy_hp_bar(hp_before, enemy_hp)
	
	# Shake enemy sprite
	_shake_enemy()
	
	await get_tree().create_timer(1.0).timeout
	minigame_container.visible = false
	
	if enemy_hp <= 0:
		_win_battle()
	else:
		_start_enemy_turn()

# Under the damage number: the monster's HP bar sliding from before to after, then gone.
# Quick hits in a row (Sans's 1s) reuse the bar that is already up.
var _hp_bar: Node2D
var _hp_fill: ColorRect
var _hp_tw: Tween
const HP_BAR_W := 120.0

func _show_enemy_hp_bar(hp_before: int, hp_after: int) -> void:
	if enemy_max_hp <= 0:
		return
	if not is_instance_valid(_hp_bar):
		_hp_bar = Node2D.new()
		_hp_bar.position = enemy_sprite.position + Vector2(-HP_BAR_W / 2.0, -4)
		_hp_bar.z_index = 30
		add_child(_hp_bar)
		var back := ColorRect.new()
		back.size = Vector2(HP_BAR_W, 10)
		back.color = Color(0.45, 0.05, 0.05)
		_hp_bar.add_child(back)
		_hp_fill = ColorRect.new()
		_hp_fill.size = Vector2(HP_BAR_W * float(hp_before) / enemy_max_hp, 10)
		_hp_fill.color = Color(0.2, 0.9, 0.3)
		_hp_bar.add_child(_hp_fill)
	if _hp_tw and _hp_tw.is_valid():
		_hp_tw.kill()
	_hp_bar.modulate.a = 1.0
	_hp_tw = create_tween()
	_hp_tw.tween_property(_hp_fill, "size:x", HP_BAR_W * float(hp_after) / enemy_max_hp, 0.3)
	_hp_tw.tween_interval(0.7)
	_hp_tw.tween_property(_hp_bar, "modulate:a", 0.0, 0.3)
	_hp_tw.tween_callback(_hp_bar.queue_free)


# Sans's hit: always exactly 1 damage. His strength is in how many hits land, not how hard.
const SANS_HIT_COLOR := Color(0.3, 0.85, 1.0)

func _sans_hit() -> void:
	if enemy_hp <= 0:
		return
	var before = enemy_hp
	var dmg := 2 if GameManager.sans_path == "determination" else 1   # Determination: harder hits
	enemy_hp = max(0, enemy_hp - dmg)
	_show_floating_text(str(dmg), SANS_HIT_COLOR, Vector2(randf_range(-55, 45), randf_range(-25, 20)))
	_show_enemy_hp_bar(before, enemy_hp)
	_shake_enemy()


# Several 1s in a row without holding up the caller.
func _sans_hit_stream(count: int, gap: float) -> void:
	for i in count:
		if not is_inside_tree():
			return
		_sans_hit()
		await get_tree().create_timer(gap).timeout


func _show_floating_text(txt: String, color: Color, offset := Vector2.ZERO) -> void:
	var lbl = Label.new()
	lbl.text = txt
	lbl.position = enemy_sprite.position + Vector2(-30, -50) + offset
	lbl.add_theme_color_override("font_color", color)
	if font_res:
		lbl.add_theme_font_override("font", font_res)
		lbl.add_theme_font_size_override("font_size", 30)
	lbl.z_index = 30
	add_child(lbl)
	
	var tw = create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 25, 0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(lbl.queue_free)

# ════════════════════════════════════════
#  ACT / ITEM / MERCY
# ════════════════════════════════════════
func _execute_act_choice() -> void:
	_set_their_spare_offer(false)  # answering a mercy offer with something else turns it down
	var act_name = sub_options[sub_cursor]
	var text = ""

	if _jamal_mode():
		# Boss fight: the acting side's own text; CHECK shows the real numbers.
		text = _jamal_check_text() if act_name == "Check" else JAMAL_MODE_ACTS[player_key].get(act_name, "")
	elif active_monster:
		var act_res = active_monster.handle_act(act_name, self, is_human)
		if act_res.get("spareable", false):
			is_spareable = true
		text = act_res.get("text", "* Действие выполнено.")
	else:
		text = "* Вы взаимодействуете с врагом."
			
	last_action_type = "act"
	last_act_name = act_name
	last_act_text = text
	_show_dialogue_result(text)

func _execute_item_choice() -> void:
	_set_their_spare_offer(false)
	var inv = GameManager.world_state[player_key].get("inventory", [])
	if sub_cursor >= inv.size():
		_back_to_main_menu()
		return
		
	var item_id = inv[sub_cursor]
	var item_data = GameManager.get_item_data(item_id)

	# GameManager applies the item to world_state, so hand it the live battle numbers first.
	var me = GameManager.world_state[player_key]
	me["hp"] = player_hp
	if player_key == "sans":
		me["stamina"] = sans_stamina
	var hp_before = player_hp
	var stamina_before = sans_stamina
	var text = GameManager.use_item(player_key, item_id)
	player_hp = me["hp"]
	if player_key == "sans":
		sans_stamina = me.get("stamina", sans_stamina)
	player_atk = GameManager.get_equipped_at(player_key)  # a weapon may have been equipped
	_update_hud()

	last_action_type = "item"
	last_item_name = item_data.get("name", item_id)
	# For Sans the "heal" sent to the opponent is stamina.
	var heals_stamina = player_key == "sans" and not GameManager.secret_jamal  # Jamal heals HP
	last_item_heal = roundi(sans_stamina - stamina_before) if heals_stamina else player_hp - hp_before
	_show_dialogue_result(text)

func _execute_mercy_choice() -> void:
	if sub_cursor == 0 and _jamal_mode():
		_offer_jamal_spare()
		return
	if sub_cursor == 0 and _multi():
		_spare_all_ready()
		return
	if sub_cursor == 0:
		# Spare
		if is_spareable:
			_spare_battle()
			return
		# the monster may answer MERCY itself (Toriel: her own words every try)
		var res: Dictionary = active_monster.on_mercy_attempt(self, is_human) if (active_monster and active_monster.has_method("on_mercy_attempt")) else {}
		if not res.is_empty():
			is_spareable = res.get("spareable", false)
			last_action_type = "act"
			last_act_name = "Пощада"
			last_act_text = res["text"]
			_show_dialogue_result(last_act_text)
		else:
			var e_name = enemy_data.name if enemy_data else "Враг"
			last_action_type = "act"
			last_act_name = "Пощада"
			last_act_text = "* %s ещё не готов к пощаде!" % e_name
			_show_dialogue_result(last_act_text)
	else:
		# Flee: Must survive 1 enemy attack round!
		is_fleeing_pending = true
		last_action_type = "flee"
		_show_dialogue_result("* Вы пытаетесь сбежать...\n* Нужно выдержать атаку противника!")

func _show_dialogue_result(text: String) -> void:
	current_phase = BattlePhase.DIALOGUE_RESULT
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = true
	flavor_label.text = text
	soul_node.visible = false
	if last_action_type == "":
		last_action_type = "act"
		last_act_name = "Действие"
		last_act_text = text

func _finish_dialogue_result() -> void:
	if is_pvp_multiplayer:
		if is_fleeing_pending:
			GameManager.send_pvp_act("Побег", "* Противник пытается сбежать!")
			_set_waiting_for_opponent("* Вы пытаетесь сбежать...\n* Переживите атаку противника!")
		elif last_action_type == "item":
			GameManager.send_pvp_item(last_item_name, last_item_heal, player_hp)
			_set_waiting_for_opponent("* Ожидайте действия игрока...")
		else:
			GameManager.send_pvp_act(last_act_name, last_act_text)
			_set_waiting_for_opponent("* Ожидайте действия игрока...")
		last_action_type = ""
	else:
		_start_enemy_turn()

# ════════════════════════════════════════
#  ENEMY TURN & DODGE PHASE
# ════════════════════════════════════════
func _start_enemy_turn() -> void:
	if is_pvp:
		# Local game: the second player attacks on the same keyboard (mouse + QWER).
		_start_pvp_round(_enemy_key())
		return
	current_phase = BattlePhase.ENEMY_SPEECH
	# a monster may do something of its own first (Napstablook tries to flee from Sans)
	if active_monster and active_monster.has_method("before_turn"):
		await active_monster.before_turn(self)
		if enemy_hp <= 0 or current_phase != BattlePhase.ENEMY_SPEECH:
			return
	flavor_label.visible = false
	
	# Speech Bubble Quote
	var quote = active_monster.get_speech_quote(self) if active_monster else "Ribbit, ribbit."
	speech_label.text = quote
	speech_bubble.visible = true
	
	await get_tree().create_timer(1.2).timeout
	speech_bubble.visible = false
	_start_dodge_phase()

func _start_dodge_phase() -> void:
	current_phase = BattlePhase.BOX_RESIZING
	dodge_timer = 0.0
	_clear_bullets()
	
	# Shrink box to dodge size
	var dodge_size = Vector2(220, 180)
	var dodge_pos = default_box_pos + Vector2((default_box_size.x - dodge_size.x) / 2.0, (default_box_size.y - dodge_size.y) / 2.0)
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(bg_box, "size", dodge_size, 0.25)
	tw.tween_property(bg_box, "position", dodge_pos, 0.25)
	tw.tween_property(border_box, "size", dodge_size, 0.25)
	tw.tween_property(border_box, "position", dodge_pos, 0.25)
	await tw.finished
	
	# Place soul in center of arena
	soul_node.visible = true
	soul_node.position = dodge_pos + dodge_size / 2.0
	dodge_timer = 0.0
	
	current_soul_speed = 190.0
	if not is_human:
		if sans_battle_buff == "rest":
			current_soul_speed = 125.0
		elif sans_battle_buff == "focus":
			current_soul_speed = 230.0
	
	var bone_barrage := not is_human and sans_chose_fight
	current_dodge_duration = SANS_BARRAGE_DODGE_TIME if bone_barrage else 5.2

	current_phase = BattlePhase.DODGE_PHASE
	if bone_barrage:
		_sans_bone_barrage()
	
	# Trigger attacks from monster cells (with multi-monster synergy combo support)
	attack_pattern_index = 1 - attack_pattern_index
	if active_monsters.size() >= 2 and active_monsters[0].can_combo_with(active_monsters[1]):
		active_monsters[0].trigger_combo_attack(active_monsters[1], self, dodge_pos, dodge_size)
	else:
		for m in active_monsters:
			m.trigger_attack(self, attack_pattern_index, dodge_pos, dodge_size)

func _process_dodge_phase(delta: float) -> void:
	dodge_timer += delta
	_move_soul(delta)
	
	if not is_human:
		if sans_battle_buff == "rest":
			sans_stamina = minf(sans_stamina_max, sans_stamina + 5.0 * delta)
			GameManager.rest_sans(5.0 * delta)
			_update_hud()
			
	
	if not is_overdrive_active and dodge_timer >= current_dodge_duration:
		_end_dodge_phase()

func _move_soul(delta: float) -> void:
	if is_slamming:
		return

	if not is_blue_soul:
		var dir = Vector2(
			Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
			Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
		).normalized()
		
		if dir != Vector2.ZERO:
			_last_soul_dir = dir
		var speed = current_soul_speed
		soul_node.velocity = dir * speed
		soul_node.move_and_slide()
		
		# Clamp inside dodge box
		var b_pos = bg_box.position
		var b_size = bg_box.size
		soul_node.position.x = clampf(soul_node.position.x, b_pos.x + 12, b_pos.x + b_size.x - 12)
		soul_node.position.y = clampf(soul_node.position.y, b_pos.y + 12, b_pos.y + b_size.y - 12)
	else:
		# Blue soul: gravity toward blue_gravity_dir, the opposite arrow jumps (blue_soul.gd).
		var input = Vector2(
			Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
			Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
		if Input.is_key_pressed(KEY_W): input.y = -1.0
		if Input.is_key_pressed(KEY_S): input.y = 1.0
		if Input.is_key_pressed(KEY_A): input.x = -1.0
		if Input.is_key_pressed(KEY_D): input.x = 1.0
		var lo = bg_box.position + Vector2(12, 12)
		var hi = bg_box.position + bg_box.size - Vector2(12, 12)
		soul_node.position = blue_soul.step(soul_node.position, lo, hi, input, current_soul_speed, delta)

# ── Sans's teleport: X (or Shift) — the soul jumps where the arrows point ──
# (no arrows held: the way it moved last). Costs stamina; a moment untouchable.
const SANS_BLINK_DISTANCE := 52.0
const SANS_BLINK_COST := 6.0
const SANS_BLINK_COOLDOWN := 0.3
const SANS_BLINK_SAFE := 0.15
var _last_soul_dir := Vector2.UP
var _blink_ready_at := 0


func _sans_blink() -> void:
	if is_human or GameManager.secret_jamal or is_blue_soul or is_slamming:
		return
	if Time.get_ticks_msec() < _blink_ready_at or sans_stamina < SANS_BLINK_COST:
		return
	var dir := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")).normalized()
	if dir == Vector2.ZERO:
		dir = _last_soul_dir
	var from: Vector2 = soul_node.position
	var lo := bg_box.position + Vector2(12, 12)
	var hi := bg_box.position + bg_box.size - Vector2(12, 12)
	soul_node.position = (from + dir * SANS_BLINK_DISTANCE).clamp(lo, hi)
	sans_stamina = maxf(0.0, sans_stamina - SANS_BLINK_COST)
	GameManager.use_stamina(SANS_BLINK_COST)
	_update_hud()
	_blink_ready_at = Time.get_ticks_msec() + int(SANS_BLINK_COOLDOWN * 1000.0)
	i_frame_timer = maxf(i_frame_timer, SANS_BLINK_SAFE)
	# a pale-blue ghost where the soul was
	var spr := soul_node.get_node_or_null("Sprite") as Sprite2D
	if spr:
		var ghost := Sprite2D.new()
		ghost.texture = spr.texture
		ghost.hframes = spr.hframes
		ghost.frame = spr.frame
		ghost.position = from
		ghost.z_index = soul_node.z_index - 1
		ghost.modulate = Color(0.55, 0.85, 1.0, 0.7)
		add_child(ghost)
		var tw := ghost.create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.3)
		tw.tween_callback(ghost.queue_free)


func set_blue_soul(enabled: bool, dir: int = 0) -> void:
	is_blue_soul = enabled
	blue_gravity_dir = dir
	blue_soul.set_gravity(BLUE_GRAVITY_DIRS[clampi(dir, 0, 3)])
	var spr = soul_node.get_node_or_null("Sprite") as Sprite2D
	if spr:
		if is_blue_soul:
			spr.modulate = Color(0.2, 0.45, 1.0) # Blue Soul
			match dir:
				0: spr.rotation = 0.0
				1: spr.rotation = PI
				2: spr.rotation = PI / 2.0
				3: spr.rotation = -PI / 2.0
		else:
			spr.modulate = Color.WHITE
			spr.rotation = 0.0

func apply_blue_soul_gravity_dir(dir: int) -> void:
	blue_gravity_dir = dir
	blue_soul.set_gravity(BLUE_GRAVITY_DIRS[clampi(dir, 0, 3)])
	var spr = soul_node.get_node_or_null("Sprite") as Sprite2D
	if spr and is_blue_soul:
		match dir:
			0: spr.rotation = 0.0
			1: spr.rotation = PI
			2: spr.rotation = PI / 2.0
			3: spr.rotation = -PI / 2.0

func execute_blue_soul_slam(dir: int) -> void:
	if not is_blue_soul:
		set_blue_soul(true, dir)
	else:
		apply_blue_soul_gravity_dir(dir)
		
	var b_pos = bg_box.position
	var b_size = bg_box.size
	var target = soul_node.position
	
	match dir:
		0: target.y = b_pos.y + b_size.y - 12.0
		1: target.y = b_pos.y + 12.0
		2: target.x = b_pos.x + 12.0
		3: target.x = b_pos.x + b_size.x - 12.0
		
	is_slamming = true
	
	var tw = create_tween()
	tw.tween_property(soul_node, "position", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	
	is_slamming = false
	blue_soul.on_floor = true
	_shake_screen(0.18, 5.0)



func _on_soul_hit() -> void:
	if i_frame_timer > 0.0 or _overdrive_forced: return   # the forced overdrive can't be lost
	i_frame_timer = 0.85
	
	if is_human:
		# Human takes damage calculated from Froggit ATK and Human DF
		var total_df = GameManager.get_equipped_df("human")
		var raw_atk = enemy_data.attack if enemy_data else 4
		var dmg = max(2, raw_atk - int(total_df / 10))
		player_hp = max(0, player_hp - dmg)
		if _combo_enabled() and _combo() > 0:
			_set_combo(0)   # getting hit breaks the series
		_update_hud()
		if player_hp <= 0:
			_lose_battle()
	else:
		# Sans dodges using Stamina!
		var total_df = GameManager.get_equipped_df("sans")
		var dodge_cost = maxf(2.5, 7.5 - float(total_df - 1) * 0.3)
		if sans_battle_buff == "focus":
			dodge_cost *= 0.5
			
		if sans_stamina >= dodge_cost:
			sans_stamina = max(0.0, sans_stamina - dodge_cost)
			GameManager.use_stamina(dodge_cost)
			flash_sans_face("worried", 0.8)
			_show_soul_miss()
			_update_hud()
		else:
			# Stamina exhausted -> Sans takes fatal hit!
			player_hp = 0
			_update_hud()
			_lose_battle()

func _show_soul_miss() -> void:
	var lbl = Label.new()
	lbl.text = "MISS"
	lbl.position = soul_node.position + Vector2(-18, -30)
	lbl.add_theme_color_override("font_color", Color(0.4, 0.8, 1.0))
	if font_res:
		lbl.add_theme_font_override("font", font_res)
		lbl.add_theme_font_size_override("font_size", 18)
	lbl.z_index = 35
	add_child(lbl)
	
	var tw = create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 18, 0.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(lbl.queue_free)

func _end_dodge_phase() -> void:
	if current_phase != BattlePhase.DODGE_PHASE:
		return
		
	if is_fleeing_pending:
		is_fleeing_pending = false
		_flee_battle()
		return
		
	current_phase = BattlePhase.BOX_RESIZING
	dodge_timer = 0.0
	sans_battle_buff = ""
	if is_instance_valid(stamina_bar):
		stamina_bar.modulate = Color.WHITE
	set_blue_soul(false)
	is_slamming = false
	
	sans_chose_fight = false
	_clear_bullets()
	soul_node.visible = false
	
	# Expand box back to default size
	var tw = create_tween().set_parallel(true)
	tw.tween_property(bg_box, "size", default_box_size, 0.25)
	tw.tween_property(bg_box, "position", default_box_pos, 0.25)
	tw.tween_property(border_box, "size", default_box_size, 0.25)
	tw.tween_property(border_box, "position", default_box_pos, 0.25)
	await tw.finished
	
	_clear_bullets()
	if is_pvp_multiplayer:
		GameManager.send_pvp_dodge_ended(player_hp, sans_stamina)
		_set_my_turn()
	else:
		current_phase = BattlePhase.MAIN_MENU
		_set_flavor_text("* Фроггит ждёт твоего хода.")
		_refresh_main_menu()

func _clear_bullets() -> void:
	for b in bullets_list:
		if is_instance_valid(b):
			b.queue_free()
	bullets_list.clear()
	
	if is_instance_valid(bullets_container):
		for child in bullets_container.get_children():
			if is_instance_valid(child):
				child.queue_free()

func _set_flavor_text(txt: String) -> void:
	flavor_label.visible = true
	flavor_label.text = txt

# ════════════════════════════════════════
#  OUTCOMES (WIN, SPARE, FLEE, LOSE)
# ════════════════════════════════════════
func _win_battle() -> void:
	if _jamal_mode():
		_end_jamal_mode(is_human)  # I won: if I'm the Human, the Human won
		return
	if _foe_down_fight_on():
		return
	current_phase = BattlePhase.VICTORY
	current_outcome = "win"
	sans_chose_fight = false
	_clear_bullets()
	soul_node.visible = false
	flavor_label.visible = true
	
	if enemy_data and enemy_data.training:
		# The Dummy: torn, not killed — nothing to gain from it.
		flavor_label.text = "* %s порван." % enemy_data.name
		var tw_t = create_tween()
		tw_t.tween_property(enemy_sprite, "modulate:a", 0.0, 0.8)
		await get_tree().create_timer(1.6).timeout
		_finish_battle_with_outcome("win")
		return

	# last words
	var last_words := ""
	if enemy_data:
		last_words = enemy_data.death_text_sans if (not is_human and enemy_data.death_text_sans != "") else enemy_data.death_text
	if active_monster and active_monster.has_method("get_death_text"):
		var own: String = active_monster.get_death_text(self)    # (Toriel: depends on who you are)
		if own != "":
			last_words = own
	if last_words != "":
		flavor_label.text = last_words
		await get_tree().create_timer(3.0).timeout

	if enemy_data and enemy_data.leaves_when_killed_by(player_key):
		# he just leaves: no EXP, no gold, not a kill
		flavor_label.text = "* %s исчезает." % enemy_data.name
		var tw_n = create_tween()
		tw_n.tween_property(enemy_sprite, "modulate:a", 0.0, 1.0)
		await get_tree().create_timer(1.8).timeout
		_finish_battle_with_outcome("win")
		return
	flash_sans_face("serious", 3.0)
	if not is_human and GameManager.sans_path == "determination":
		SansThoughts.say(["следующий.", "не трать моё время."].pick_random(), 2.5)
	var exp_g = enemy_data.exp_reward if enemy_data else 20
	var gold_g = enemy_data.gold_reward if enemy_data else 10
	if foes.size() > 1:
		# all of them: what every fallen one gives, one kill each
		exp_g = 0
		gold_g = 0
		for f in foes:
			if f["state"] == "dead":
				exp_g += f["data"].exp_reward
				gold_g += f["data"].gold_reward
				GameManager.record_kill(player_key)
	else:
		GameManager.record_kill(player_key)
	GameManager.add_gold(player_key, gold_g)
	var leveled_up = GameManager.add_exp(player_key, exp_g)
	
	if leveled_up:
		var p_data = GameManager.world_state[player_key]
		player_lv = p_data.get("lv", player_lv)
		player_max_hp = p_data.get("hp_max", player_max_hp)
		player_hp = p_data.get("hp", player_hp)
		player_atk = GameManager.get_equipped_at(player_key)
		if not is_human:
			sans_stamina = p_data.get("stamina", sans_stamina)
			sans_stamina_max = p_data.get("stamina_max", sans_stamina_max)
		_update_hud()
		flavor_label.text = "* ПОБЕДА!\n* Вы получили %d EXP и %d золота.\n* Твой УР повысился до %d!" % [exp_g, gold_g, player_lv]
	else:
		flavor_label.text = "* ПОБЕДА!\n* Вы получили %d EXP и %d золота." % [exp_g, gold_g]
	
	# Enemy dissolve animation
	var tw = create_tween()
	tw.tween_property(enemy_sprite, "modulate:a", 0.0, 0.8)
	
	await get_tree().create_timer(2.0).timeout
	_finish_battle_with_outcome("win")

func _spare_battle() -> void:
	current_phase = BattlePhase.VICTORY
	current_outcome = "spare"
	sans_chose_fight = false
	_clear_bullets()
	soul_node.visible = false
	flavor_label.visible = true
	flavor_label.text = "* %s уходит.\n* Вы пощадили врага!" % (enemy_data.name if enemy_data else "Враг")
	
	var tw = create_tween()
	tw.tween_property(enemy_sprite, "modulate:a", 0.0, 0.8)
	
	await get_tree().create_timer(2.0).timeout
	_finish_battle_with_outcome("spare")

func _flee_battle() -> void:
	if is_pvp_multiplayer:
		GameManager.send_pvp_fled()
	current_phase = BattlePhase.VICTORY
	current_outcome = "flee"
	sans_chose_fight = false
	_clear_bullets()
	flavor_label.visible = true
	flavor_label.text = "* Вы успешно сбежали!"
	
	await get_tree().create_timer(1.2).timeout
	_finish_battle_with_outcome("flee")

func _lose_battle() -> void:
	current_phase = BattlePhase.GAME_OVER
	current_outcome = "lose"
	sans_chose_fight = false
	_clear_bullets()
	flavor_label.visible = true
	flavor_label.text = "* Ваша душа разбилась..."
	
	if is_pvp_multiplayer:
		GameManager.send_pvp_dodge_ended(0, 0.0)
	if _jamal_mode():
		_end_jamal_mode(not is_human)  # I died: if I'm Jamal, the Human won
		return

	await get_tree().create_timer(1.5).timeout
	GameManager.rollback()
	_finish_battle_with_outcome("lose")

func _finish_battle_with_outcome(outcome: String) -> void:
	if _battle_outcome_sent: return
	_battle_outcome_sent = true
	if is_instance_valid(music_player):
		music_player.stop()
	if not is_human:
		GameManager.world_state["sans"]["stamina"] = sans_stamina
		if sans_stamina <= 0.0:
			GameManager.world_state["sans"]["exhausted"] = true
		GameManager.emit_signal("state_changed")
	battle_finished.emit(outcome)

# ════════════════════════════════════════
#  PVP MULTIPLAYER TURN RELAY
# ════════════════════════════════════════
func _on_pvp_opponent_dodge_ended(remaining_hp: int, remaining_stamina: float) -> void:
	if not is_pvp_multiplayer:
		return
	# If the defender died mid-round, our round is still open: close it and reset the box.
	if is_instance_valid(pvp_round):
		_close_pvp_round()
		_tween_box(Rect2(default_box_pos, default_box_size))
	enemy_hp = remaining_hp
	if _enemy_key() == "sans":
		GameManager.world_state["sans"]["stamina"] = remaining_stamina
	_update_hud()
	if enemy_hp <= 0:
		_win_battle()
		return
	_set_waiting_for_opponent("* Ожидайте действия игрока...")

func _on_pvp_opponent_acted(act_name: String, act_text: String) -> void:
	if not is_pvp_multiplayer:
		return
	if _jamal_mode():
		if act_name == JAMAL_PEACE_ACT:
			_jamal_peace()
			return
		# A spare offer stands only for the very next turn.
		_set_their_spare_offer(act_name == JAMAL_SPARE_ACT)
	var opponent_title = _opponent_title()
	if _jamal_mode() and act_name == JAMAL_SPARE_ACT:
		_set_my_turn("* %s предлагает мир.\n* Выбери ПОЩАДУ, чтобы закончить бой." % opponent_title)
		return
	if act_name == "Побег":
		_set_my_turn("* " + opponent_title + " пытается сбежать!\n* Твой ход! Атакуй его!")
	else:
		_set_my_turn("* " + opponent_title + " выбрал: " + _act_title(act_name) + ".\n* Твой ход! Выбери действие.")


# How an ACT reads in the other player's box.
func _act_title(act_name: String) -> String:
	match act_name:
		"Check", "Оценка": return "ПРОВЕРКА"
		"Talk": return "РАЗГОВОР"
	return act_name.to_upper()

func _on_pvp_opponent_used_item(item_name: String, heal_amt: int, new_hp: int) -> void:
	if not is_pvp_multiplayer:
		return
	_set_their_spare_offer(false)
	enemy_hp = new_hp
	var opponent_title = _opponent_title()
	var gain = ""
	if heal_amt > 0:
		if is_human and not _jamal_mode():
			# Sans ate something: the "heal" is stamina, which my next attack round reads.
			var s = GameManager.world_state["sans"]
			s["stamina"] = minf(s.get("stamina_max", 100.0), s.get("stamina", 0.0) + heal_amt)
			gain = " (+%d стамины)" % heal_amt
		else:
			gain = " (+%d ОЗ)" % heal_amt
	_update_hud()
	_set_my_turn("* " + opponent_title + " использовал " + item_name + gain + "!\n* Твой ход! Выбери действие.")

func _on_pvp_opponent_fled() -> void:
	if not is_pvp_multiplayer:
		return
	_clear_bullets()
	current_phase = BattlePhase.VICTORY
	current_outcome = "flee"
	flavor_label.visible = true
	var opponent_title = _opponent_title()
	flavor_label.text = "* " + opponent_title + " сбежал из битвы!"
	await get_tree().create_timer(1.2).timeout
	_finish_battle_with_outcome("flee")

# ════════════════════════════════════════
#  HUMAN vs SANS: REAL-TIME ATTACK ROUND
# ════════════════════════════════════════

func _enemy_key() -> String:
	return "sans" if player_key == "human" else "human"


func _pvp_box_rect() -> Rect2:
	var pos = default_box_pos + Vector2((default_box_size.x - PVP_BOX_SIZE.x) / 2.0, 0.0)
	return Rect2(pos, PVP_BOX_SIZE)


func _tween_box(rect: Rect2) -> Tween:
	var tw = create_tween().set_parallel(true)
	tw.tween_property(bg_box, "size", rect.size, 0.25)
	tw.tween_property(bg_box, "position", rect.position, 0.25)
	tw.tween_property(border_box, "size", rect.size, 0.25)
	tw.tween_property(border_box, "position", rect.position, 0.25)
	return tw


# Starts a round on this screen. attacker_key is "human" or "sans".
# Network game: the attacker's screen calls this and tells the other screen,
# which calls it too (via _on_pvp_round_started) and plays the defender.
func _start_pvp_round(attacker_key: String) -> void:
	_close_pvp_round()
	var i_attack = (attacker_key == player_key)
	if i_attack:
		_set_their_spare_offer(false)  # attacking instead of sparing
	if is_pvp_multiplayer and i_attack:
		GameManager.send_pvp_round_start(attacker_key)

	current_phase = BattlePhase.PVP_ROUND
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = false
	speech_bubble.visible = false
	soul_node.visible = false
	var rect = _pvp_box_rect()
	_tween_box(rect)

	# Defender's numbers come from whoever is defending: me, or the other player.
	var def_hp: int
	var def_hp_max: int
	var def_stamina: float
	var def_stamina_max: float
	if i_attack:
		def_hp = enemy_hp
		def_hp_max = enemy_max_hp
		var s = GameManager.world_state["sans"]
		def_stamina = s.get("stamina", 100.0)
		def_stamina_max = s.get("stamina_max", 100.0)
	else:
		def_hp = player_hp
		def_hp_max = player_max_hp
		def_stamina = sans_stamina
		def_stamina_max = sans_stamina_max

	pvp_round = PvpRound.new()
	add_child(pvp_round)
	pvp_round.finished.connect(_on_pvp_round_finished)
	pvp_round.start({
		"attacker": attacker_key,
		"control_attacker": i_attack or not is_pvp_multiplayer,
		"control_defender": not i_attack or not is_pvp_multiplayer,
		"networked": is_pvp_multiplayer,
		"box": rect,
		"attacker_lv": player_lv if i_attack else GameManager.world_state[attacker_key].get("lv", 1),
		"attacker_weapon": GameManager.world_state[attacker_key].get("weapon", ""),
		"font": font_res,
		"hp": def_hp, "hp_max": def_hp_max,
		"stamina": def_stamina, "stamina_max": def_stamina_max,
	})
	for data in pvp_pending_hazards:
		pvp_round.add_remote_hazard(data)
	pvp_pending_hazards.clear()


func _close_pvp_round() -> void:
	if is_instance_valid(pvp_round):
		pvp_round.finished.disconnect(_on_pvp_round_finished)
		pvp_round.queue_free()
	pvp_round = null


func _on_pvp_round_finished(result: Dictionary) -> void:
	pvp_round = null
	await _tween_box(Rect2(default_box_pos, default_box_size)).finished
	var i_defended = (result.defender == player_key)

	if i_defended:
		player_hp = result.hp
		if not is_human:
			sans_stamina = result.stamina
			GameManager.world_state["sans"]["stamina"] = sans_stamina
			GameManager.world_state["sans"]["exhausted"] = sans_stamina <= 0.0
			GameManager.world_state["sans"]["hp"] = player_hp  # Jamal has real HP
		else:
			GameManager.world_state["human"]["hp"] = player_hp
		_update_hud()
		if result.dead:
			_lose_battle()  # over the network this also tells the attacker
			return
		if is_pvp_multiplayer:
			GameManager.send_pvp_dodge_ended(player_hp, sans_stamina)
		if is_fleeing_pending:
			is_fleeing_pending = false
			_flee_battle()
			return
		if is_pvp_multiplayer:
			_set_my_turn()
		else:
			current_phase = BattlePhase.MAIN_MENU
			_set_flavor_text("* Твой ход.")
			_refresh_main_menu()
		return

	# I attacked.
	if is_pvp_multiplayer:
		# The defender's screen decides the outcome; wait for _on_pvp_opponent_dodge_ended.
		_set_waiting_for_opponent("* Противник подводит итог...")
		return
	enemy_hp = result.hp
	var opp = GameManager.world_state[_enemy_key()]
	opp["hp"] = enemy_hp
	if _enemy_key() == "sans":
		opp["stamina"] = result.stamina
		opp["exhausted"] = result.stamina <= 0.0
	if result.dead:
		_win_battle()
	else:
		_start_enemy_turn()


# ── network messages (see GameManager "PVP ROUND RELAY") ──

func _on_pvp_round_started(attacker_key: String) -> void:
	if is_pvp_multiplayer and attacker_key != player_key:
		_set_their_spare_offer(false)  # they attacked instead of sparing
		_start_pvp_round(attacker_key)


# ════════════════════════════════════════
#  JAMAL MODE (secret): its own rules, none of Sans's.
#  - Whoever dies, the game is over: straight to an ending, no rollback.
#  - MERCY works only when BOTH choose it: one offers, the other answers
#    with MERCY on their very next turn.
#  Endings (scenes/ui/EndingCredits.tscn): "genocide" = Jamal defeated,
#  "jamal_win" = the Human defeated, "pacifist" = both chose mercy.
# ════════════════════════════════════════
# ACT in the boss fight, written from the side doing it. Jamal gets the friendly
# birthday ones; the Human checks and talks. "Check" text is built from real numbers.
const JAMAL_MODE_ACTS := {
	"sans": {   # Jamal acting on the Human
		"Check": "",
		"Поздороваться": "* Ты жмёшь Человеку руку.\n* Он явно не ожидал такой вежливости.",
		"Спросить 'Как сам?'": "* «Как сам?»\n* Человек растерянно молчит.",
		"Предложить тост": "* Ты поднимаешь колу.\n* «За мир и газировку!»",
		"Спеть 'Happy Birthday'": "* Ты поёшь Happy Birthday.\n* Человек не знает, куда деть глаза.",
	},
	"human": {  # the Human acting on Jamal
		"Check": "",
		"Talk": "* Ты пытаешься заговорить с Джамалом.\n* Он отпивает колу и молча кивает.",
	},
}
const JAMAL_SPARE_ACT := "Пощада"
const JAMAL_PEACE_ACT := "МИР"
var _their_spare_offer := false
var _jamal_over := false

func _jamal_mode() -> bool:
	return is_pvp and GameManager.secret_jamal


# CHECK in the boss fight: the real numbers of the one you fight, plus a line about them.
func _jamal_check_text() -> String:
	var who = "ДЖАМАЛ" if is_human else "ЧЕЛОВЕК"
	var line = enemy_data.check_description if enemy_data else ""
	return "* %s — ОЗ %d/%d, AT %d, DF %d.\n* %s" % [who, enemy_hp, enemy_max_hp,
		enemy_data.attack if enemy_data else 0, enemy_data.defense if enemy_data else 0, line]


func _opponent_title() -> String:
	if not is_human:
		return "Человек"
	return "Джамал" if _jamal_mode() else "Санс"


func _set_their_spare_offer(on: bool) -> void:
	_their_spare_offer = on
	if _jamal_mode():
		is_spareable = on  # MERCY turns yellow when the other side offered


func _offer_jamal_spare() -> void:
	if _their_spare_offer:
		# Both chose mercy: peace.
		if is_pvp_multiplayer:
			GameManager.send_pvp_act(JAMAL_PEACE_ACT, "* Обе стороны выбрали мир.")
		_jamal_peace()
		return
	last_action_type = "act"
	last_act_name = JAMAL_SPARE_ACT
	last_act_text = "* Противник предлагает мир."
	var other = "Джамал" if is_human else "Человек"
	var text = "* Вы предлагаете мир.\n* Если %s тоже выберет ПОЩАДУ — бой закончится." % other
	if not is_pvp_multiplayer:
		text += "\n* (Ответить пощадой можно только в сетевой игре.)"
	_show_dialogue_result(text)


func _jamal_peace() -> void:
	if _jamal_over:
		return
	_jamal_over = true
	current_phase = BattlePhase.VICTORY
	_close_pvp_round()
	_clear_bullets()
	soul_node.visible = false
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = true
	flavor_label.text = "* Вы оба выбрали мир.\n* Бой окончен."
	await get_tree().create_timer(2.0).timeout
	GameManager.go_to_ending("pacifist")


func _end_jamal_mode(human_won: bool) -> void:
	if human_won and _jamal_stage == 1:
		_begin_luche_jamal()   # Jamal doesn't stay down: stage 2
		return
	if _jamal_over:
		return
	_jamal_over = true
	current_phase = BattlePhase.VICTORY if (human_won == is_human) else BattlePhase.GAME_OVER
	_close_pvp_round()
	_clear_bullets()
	soul_node.visible = false
	for lbl in sub_labels: lbl.visible = false
	flavor_label.visible = true
	flavor_label.text = "* Джамал повержен..." if human_won else "* Человек повержен.\n* Джамал победил."
	if human_won == is_human and enemy_sprite:
		create_tween().tween_property(enemy_sprite, "modulate:a", 0.0, 0.8)
	await get_tree().create_timer(2.2).timeout
	GameManager.go_to_ending("genocide" if human_won else "jamal_win")


# ── Stage 2: ЛУЧЕДЖАМАЛ (scripts/battle/pvp/luche_round.gd) ──
# Jamal's HP hits 0 in the turn-based fight → he comes back as ЛучеДжамал and the
# fight becomes one real-time shoot-out until someone dies. Both screens get here
# on their own (Jamal's through _lose_battle, the Human's through _win_battle),
# so both start stage 2 at about the same moment.
const LUCHE_ROUND = preload("res://scripts/battle/pvp/luche_round.gd")
const LUCHE_INTRO_TIME := 2.6
var _jamal_stage := 1
var luche_round: Node = null

func _begin_luche_jamal() -> void:
	if _jamal_stage != 1:
		return
	_jamal_stage = 2
	_close_pvp_round()
	_clear_bullets()
	current_phase = BattlePhase.PVP_ROUND   # no menu from here on
	is_my_pvp_turn = false
	soul_node.visible = false
	speech_bubble.visible = false
	for lbl in sub_labels: lbl.visible = false
	_set_battle_hud_visible(false)
	flavor_label.visible = true
	flavor_label.text = "* Джамал не сдаётся.\n* Он сияет...\n* ЛУЧЕДЖАМАЛ!"
	await _tween_box(Rect2(default_box_pos, default_box_size)).finished
	# the old picture flares up and burns away (Jamal on his screen, the Human on Jamal's)
	if enemy_sprite and enemy_sprite.visible:
		var tw = create_tween()
		tw.tween_property(enemy_sprite, "modulate", Color(3, 3, 2.4, 1), 0.6)
		tw.tween_property(enemy_sprite, "modulate", Color(3, 3, 2.4, 0), 0.8)
	_shake_screen(0.6, 7.0)
	if is_instance_valid(music_player):
		music_player.pitch_scale = 1.12   # the same song, but faster
	await get_tree().create_timer(LUCHE_INTRO_TIME).timeout
	if not is_inside_tree():
		return
	enemy_sprite.visible = false
	flavor_label.visible = false
	# The climb has no box: the frame disappears until the shoot-out.
	bg_box.visible = false
	border_box.visible = false

	# The Human's HP carries over from stage 1.
	var human_hp = player_hp if is_human else enemy_hp
	var human_hp_max = player_max_hp if is_human else enemy_max_hp
	luche_round = LUCHE_ROUND.new()
	add_child(luche_round)
	luche_round.finished.connect(_on_luche_finished)
	luche_round.ascent_finished.connect(_on_luche_ascent_done)
	luche_round.start({
		"control_human": is_human or not is_pvp_multiplayer,
		"control_jamal": not is_human or not is_pvp_multiplayer,
		"networked": is_pvp_multiplayer,
		"font": font_res,
		"hp": human_hp, "hp_max": human_hp_max,
		"jamal_hp": GameManager.LUCHE_JAMAL_HP,
	})


# The climb is over: the frame grows out of the middle of the shoot-out box.
func _on_luche_ascent_done() -> void:
	var r: Rect2 = LUCHE_ROUND.BOX
	for n in [bg_box, border_box]:
		n.position = r.get_center()
		n.size = Vector2.ZERO
		n.visible = true
	_tween_box(r)
	_shake_screen(0.25, 5.0)


func _on_luche_finished(human_won: bool) -> void:
	if is_instance_valid(luche_round):
		luche_round.queue_free()
	luche_round = null
	bg_box.visible = true
	border_box.visible = true
	await _tween_box(Rect2(default_box_pos, default_box_size)).finished
	_end_jamal_mode(human_won)


# The NAME / LV / HP row and the FIGHT ACT ITEM MERCY buttons (hidden in stage 2).
func _set_battle_hud_visible(on: bool) -> void:
	for btn in buttons:
		btn.visible = on
	if name_label and name_label.get_parent():
		name_label.get_parent().visible = on
	for n in [hp_bar, hp_label, get_node_or_null("HpPrefix"), stamina_bar, stamina_label, sans_portrait, combo_label]:
		if n:
			n.visible = on and n.visible


func _on_pvp_hazard_spawned(data: Dictionary) -> void:
	if not is_pvp_multiplayer:
		return
	if is_instance_valid(luche_round):
		luche_round.add_remote_hazard(data)
		return
	if is_instance_valid(pvp_round):
		pvp_round.add_remote_hazard(data)
	else:
		pvp_pending_hazards.append(data)


func _on_pvp_round_ended() -> void:
	if is_instance_valid(pvp_round):
		pvp_round.remote_round_ended()


func _on_pvp_round_event(kind: String, value: float) -> void:
	if is_instance_valid(luche_round):
		luche_round.show_remote_event(kind, value)
	elif is_instance_valid(pvp_round):
		pvp_round.show_remote_event(kind, value)


func _on_pvp_soul_position_updated(pos: Vector2) -> void:
	if is_instance_valid(luche_round):
		luche_round.set_remote_soul(pos)
	elif is_instance_valid(pvp_round):
		pvp_round.set_remote_soul(pos)


func _on_pvp_object_updated(id: String, pos: Vector2, rot: float) -> void:
	if is_instance_valid(luche_round):
		luche_round.set_remote_object(id, pos, rot)
	elif is_instance_valid(pvp_round):
		pvp_round.set_remote_object(id, pos, rot)


# ════════════════════════════════════════
#  SEVERAL MONSTERS
# ════════════════════════════════════════
# Another monster joins the fight (BattleTransition, test battles). Monsters only, no PvP.
func add_foe(data: EnemyData, node: Node = null) -> void:
	if is_pvp or data == null or data.sprite == null:
		return
	_store_focus()
	var cell := BaseMonster.create_for_enemy(data)
	cell.setup(data)
	var spr := Sprite2D.new()
	spr.texture = data.sprite
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2.ONE * data.battle_scale
	add_child(spr)
	move_child(spr, enemy_sprite.get_index() + 1)
	var head: Sprite2D = null
	if data.head_sprite:
		head = Sprite2D.new()
		head.texture = data.head_sprite
		head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.add_child(head)
	foes.append({"data": data, "hp": data.max_hp, "max_hp": data.max_hp, "monster": cell,
		"sprite": spr, "head": head, "spareable": false, "state": "in", "node": node})
	active_monsters.append(cell)
	_layout_foes()
	var names := PackedStringArray()
	for f in foes:
		names.append(f["data"].name)
	_set_flavor_text("* " + " и ".join(names) + " нападают!")


func _multi() -> bool:
	return foes.size() > 1 and not is_pvp


func _alive() -> Array:
	var out := []
	for i in foes.size():
		if foes[i]["state"] == "in":
			out.append(i)
	return out


# Side by side over the box, feet on its top.
func _layout_foes() -> void:
	var n := foes.size()
	for i in n:
		var f: Dictionary = foes[i]
		var spr: Sprite2D = f["sprite"]
		if not is_instance_valid(spr) or f["data"].sprite == null:
			continue
		var h: float = f["data"].sprite.get_height() * f["data"].battle_scale
		spr.position = Vector2(576 + (i - (n - 1) / 2.0) * FOE_SPACING, MONSTER_FEET_Y - h / 2.0)


func _store_focus() -> void:
	if foes.is_empty():
		return
	var f: Dictionary = foes[foe_index]
	f["hp"] = enemy_hp
	f["spareable"] = is_spareable
	f["head"] = enemy_head


func _focus(i: int) -> void:
	_store_focus()
	foe_index = i
	var f: Dictionary = foes[i]
	enemy_data = f["data"]
	enemy_hp = f["hp"]
	enemy_max_hp = f["max_hp"]
	is_spareable = f["spareable"]
	enemy_sprite = f["sprite"]
	enemy_head = f["head"]
	_enemy_home_x = enemy_sprite.position.x
	# the targeted one speaks and is "active_monster"; everyone still in attacks
	active_monsters.clear()
	active_monsters.append(f["monster"])
	for j in _alive():
		if j != i:
			active_monsters.append(foes[j]["monster"])


func _open_target_list(kind: String) -> void:
	_pick_target_for = kind
	current_phase = BattlePhase.SUB_MENU_FIGHT if kind == "fight" else BattlePhase.SUB_MENU_ACT
	_target_ids = _alive()
	sub_options = []
	for i in _target_ids:
		var f: Dictionary = foes[i]
		var ready: bool = f["spareable"] or f["monster"].is_spareable
		sub_options.append(f["data"].name + ("  (пощада)" if ready else ""))
	sub_cursor = 0
	_render_sub_options()


# The targeted one fell. If others are still standing: it turns to dust, they attack.
func _foe_down_fight_on() -> bool:
	if foes.size() < 2:
		return false
	_store_focus()
	foes[foe_index]["state"] = "dead"
	var left := _alive()
	if left.is_empty():
		return false
	var spr: Sprite2D = foes[foe_index]["sprite"]
	var tw := create_tween()
	tw.tween_property(spr, "modulate:a", 0.0, 0.8)
	_focus(left[0])
	_clear_bullets()
	soul_node.visible = false
	sans_chose_fight = false
	_fight_on.call_deferred()
	return true


func _fight_on() -> void:
	await get_tree().create_timer(0.6).timeout
	_start_enemy_turn()


# MERCY with several: everyone who is ready to be spared goes; the rest fight on.
func _spare_all_ready() -> void:
	_store_focus()
	var gone := PackedStringArray()
	for i in _alive():
		var f: Dictionary = foes[i]
		if f["spareable"] or f["monster"].is_spareable:
			f["state"] = "spared"
			gone.append(f["data"].name)
			active_monsters.erase(f["monster"])
			var tw := create_tween()
			tw.tween_property(f["sprite"], "modulate:a", 0.0, 0.8)
	last_action_type = "act"
	last_act_name = "Пощада"
	if gone.is_empty():
		last_act_text = "* Никто из них ещё не готов к пощаде!"
		_show_dialogue_result(last_act_text)
		return
	var left := _alive()
	if left.is_empty():
		var any_dead := foes.any(func(f): return f["state"] == "dead")
		if any_dead:
			enemy_hp = 0                      # (the last one is spared, not killed)
			_win_after_mixed()
		else:
			_spare_battle()
		return
	_focus(left[0])
	last_act_text = "* Ты пощадил: %s." % ", ".join(gone)
	_show_dialogue_result(last_act_text)


# Some were killed, the last one spared: the EXP of the fallen, the battle ends.
func _win_after_mixed() -> void:
	current_phase = BattlePhase.VICTORY
	current_outcome = "win"
	_clear_bullets()
	soul_node.visible = false
	flavor_label.visible = true
	var exp_g := 0
	var gold_g := 0
	for f in foes:
		if f["state"] == "dead":
			exp_g += f["data"].exp_reward
			gold_g += f["data"].gold_reward
			GameManager.record_kill(player_key)
	GameManager.add_gold(player_key, gold_g)
	GameManager.add_exp(player_key, exp_g)
	flavor_label.text = "* Бой окончен.\n* Вы получили %d EXP и %d золота." % [exp_g, gold_g]
	await get_tree().create_timer(2.0).timeout
	_finish_battle_with_outcome("win")
