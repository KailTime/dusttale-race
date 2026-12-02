# GameManager.gd — Autoload singleton
extends Node

enum PlayerType { HUMAN, SANS }
var controlled_player: PlayerType = PlayerType.HUMAN

# ── Item database ──
# All items defined here. Referenced by id string everywhere.
#   type              "weapon" / "armor" / "consumable"
#   at_bonus/df_bonus  equipment bonus (weapons and armor are Human-only)
#   hp_restore        what food heals when the Human eats it
#   stamina_restore   what food gives back when Sans eats it (Sans has 1 HP)
#   desc_human        what the Human reads (INFO): the narrator explains it, classic style.
#                     Never mentions Sans's stamina.
#   desc_sans         what Sans reads: his own opinion of the thing.
#   In both texts {hp} {st} {at} {df} are replaced by the item's numbers (see item_description).
const MAX_INVENTORY := 8

const ITEMS: Dictionary = {
	# ── Human starting gear ──
	"stick": {
		"name": "Палка", "type": "weapon",
		"desc_human": "* \"Палка\" — оружие, AT {at}.\n* Кривая. Но лучше, чем голые руки.",
		"desc_sans": "* Палка.\n* Кинуть бы кому-нибудь... да некому.",
		"at_bonus": 1, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	"bandage": {
		"name": "Бинт", "type": "armor",
		"desc_human": "* \"Бинт\" — броня, DF {df}.\n* Его уже кто-то носил. Не думай об этом.",
		"desc_sans": "* Бинт.\n* Мне перевязывать нечего. Одни кости.",
		"at_bonus": 0, "df_bonus": 1, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	# ── Gear to find in the Ruins ──
	"knife": {
		"name": "Ржавый нож", "type": "weapon",
		"desc_human": "* \"Ржавый нож\" — оружие, AT {at}.\n* Ржавчина его не затупила. Тебе понравится.",
		"desc_sans": "* Нож.\n* ...Не хочу держать его дольше, чем нужно.",
		"at_bonus": 3, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	"ribbon": {
		"name": "Старая лента", "type": "armor",
		"desc_human": "* \"Старая лента\" — броня, DF {df}.\n* Выцвела. Монстры почему-то целятся хуже.",
		"desc_sans": "* Лента.\n* Не мой стиль. Пусть лучше полежит у меня, чем у человека.",
		"at_bonus": 0, "df_bonus": 3, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	# ── More of the Ruins (fixed places in the rooms; the rest is spread per round) ──
	"dry_branch": {
		"name": "Сухая ветка", "type": "weapon",
		"desc_human": "* \"Сухая ветка\" — оружие, AT {at}.\n* С мёртвого дерева у дома. Ломкая, но острая.",
		"desc_sans": "* Ветка.\n* Хрустит. Совсем как я.",
		"at_bonus": 2, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	"spider_shawl": {
		"name": "Паучья шаль", "type": "armor",
		"desc_human": "* \"Паучья шаль\" — броня, DF {df}.\n* Сплетена из паутины. Липнет только к врагам.",
		"desc_sans": "* Шаль из паутины.\n* Тепло. Почти как дома.",
		"at_bonus": 0, "df_bonus": 2, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	"toriel_pie": {
		"name": "Пирог Ториэль", "type": "consumable",
		"desc_human": "* \"Пирог Ториэль\" — восстанавливает все ОЗ.\n* Ириска и корица. Пахнет домом.",
		"desc_sans": "* Её пирог.\n* ...я не имею права его есть. Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 99, "stamina_restore": 100, "droppable": true,
	},
	"old_photo": {
		"name": "Старая фотография", "type": "consumable",
		"desc_human": "* Старая фотография. Скелеты и цветы.\n* Тебе она ни о чём не говорит.",
		"desc_sans": "* фото. все ещё живы.\n* Снимает стресс.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "stress_relief": 35.0, "droppable": true,
	},
	"marked_map": {
		"name": "Помеченная карта", "type": "key",
		"desc_human": "* Карта Руин. Кто-то обвёл места, где можно сохраниться.\n* (Пока она у тебя, они видны на карте.)",
		"desc_sans": "* карта. обведены места, где он сохраняется.\n* (Пока она у тебя, они видны на карте.)",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "droppable": true,
	},
	# ── The spider bake sale (Room_21): bought with gold ──
	"spider_donut": {
		"name": "Паучий пончик", "type": "consumable",
		"desc_human": "* \"Паучий пончик\" — восстанавливает {hp} ОЗ.\n* Сделан пауками, для пауков, из пауков.",
		"desc_sans": "* Пончик с паутиной.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 12, "stamina_restore": 15, "droppable": true,
	},
	"spider_cider": {
		"name": "Паучий сидр", "type": "consumable",
		"desc_human": "* \"Паучий сидр\" — восстанавливает {hp} ОЗ.\n* Из целых пауков, не только соков.",
		"desc_sans": "* Сидр. Пахнет... лапками.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 24, "stamina_restore": 30, "droppable": true,
	},
	# ── Food: heals the Human, restores Sans's stamina ──
	"candy": {
		"name": "Конфета", "type": "consumable",
		"desc_human": "* \"Конфета\" — восстанавливает {hp} ОЗ.\n* Липкая. Прилипнет к зубам.",
		"desc_sans": "* Слишком сладко для меня.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 10, "stamina_restore": 10, "droppable": true,
	},
	"heal_small": {
		"name": "Кусок пирога", "type": "consumable",
		"desc_human": "* \"Кусок пирога\" — восстанавливает {hp} ОЗ.\n* Ещё тёплый. Пекли его не для тебя.",
		"desc_sans": "* Пахнет корицей. И домом.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 20, "stamina_restore": 25, "droppable": true,
	},
	"hotdog": {
		"name": "Хот-дог", "type": "consumable",
		"desc_human": "* \"Хот-дог\" — восстанавливает {hp} ОЗ.\n* Помятый. Откуда он вообще здесь?",
		"desc_sans": "* Классика. Чуть помялся, но это не страшно.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 12, "stamina_restore": 20, "droppable": true,
	},
	"ketchup": {
		"name": "Кетчуп", "type": "consumable",
		"desc_human": "* \"Кетчуп\" — восстанавливает {hp} ОЗ.\n* Целая бутылка. Пить это... твой выбор.",
		"desc_sans": "* О. Вот это я понимаю.\n* Восстанавливает {st} стамины.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 5, "stamina_restore": 35, "droppable": true,
	},
	# ── Jamal's own (secret boss fight). desc_jamal is what he reads himself. ──
	"kfc": {
		"name": "Ведро KFC", "type": "consumable",
		"desc_human": "* \"Ведро KFC\" — восстанавливает {hp} ОЗ.\n* Чужое ведро. Пахнет праздником.",
		"desc_sans": "* Ведро курицы.\n* Восстанавливает {st} стамины.",
		"desc_jamal": "* Ведро KFC. Святое.\n* Восстанавливает {hp} ОЗ.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 30, "stamina_restore": 20, "droppable": true,
	},
	# ── The Human's supplies for the Jamal fight ──
	"teriyaki": {
		"name": "Соус терияки", "type": "consumable",
		"desc_human": "* \"Соус терияки\" — восстанавливает {hp} ОЗ.\n* Пить соус из пачки. Сила есть.",
		"desc_sans": "* Соус терияки.\n* Восстанавливает {st} стамины.",
		"desc_jamal": "* Терияки. Не моё, но уважаю.\n* Восстанавливает {hp} ОЗ.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 45, "stamina_restore": 30, "droppable": true,
	},
	"shafa": {
		"name": "Шафа", "type": "consumable",
		"desc_human": "* \"Шафа\" — восстанавливает {hp} ОЗ.\n* Гранатовая газировка. Холодная.",
		"desc_sans": "* Шафа.\n* Восстанавливает {st} стамины.",
		"desc_jamal": "* Шафа. Почти кола.\n* Восстанавливает {hp} ОЗ.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 25, "stamina_restore": 15, "droppable": true,
	},
	# Sans takes it from the Froggit by Toriel's house (scripts/story/sans_intro.gd).
	"toriel_phone": {
		"name": "Телефон", "type": "key",
		"desc_human": "* Чужой телефон.",
		"desc_sans": "* Телефон фроггита.\n* В контактах один номер: «Ториэль».",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 0, "stamina_restore": 0, "droppable": false,
	},
	"cola": {
		"name": "Кола", "type": "consumable",
		"desc_human": "* \"Кола\" — восстанавливает {hp} ОЗ.\n* Газированная. Очень газированная.",
		"desc_sans": "* Кола.\n* Восстанавливает {st} стамины.",
		"desc_jamal": "* Кола. Без неё никуда.\n* Восстанавливает {hp} ОЗ.",
		"at_bonus": 0, "df_bonus": 0, "hp_restore": 8, "stamina_restore": 10, "droppable": true,
	},
}


# The item's description as `player_key` sees it, with its real numbers filled in.
func item_description(item_id: String, player_key: String) -> String:
	var d: Dictionary = ITEMS.get(item_id, {})
	var key := "desc_human"
	if player_key == "sans":
		key = "desc_sans" if not secret_jamal else "desc_jamal"
	var text: String = d.get(key, d.get("desc_human", ""))
	return text.format({
		"hp": d.get("hp_restore", 0), "st": d.get("stamina_restore", 0),
		"at": d.get("at_bonus", 0), "df": d.get("df_bonus", 0),
	})

# ── World state ──
# Where the race starts: the Human where he fell (Room_01), Sans in front of the Ruins door (Room_49).
# Each of these rooms has a SpawnHuman / SpawnSans marker.
const HUMAN_START_ROOM := "Room_01"
const SANS_START_ROOM := "Room_49"   # in front of the big door into the Ruins

var world_state: Dictionary = {
	"human": {
		"room":       HUMAN_START_ROOM,
		"pos":        Vector2(200, 200),
		"hp":         20,
		"hp_max":     20,
		"lv":         1,
		"exp":        0,
		"exp_next":   10,
		"at":         10,
		"df":         10,
		"weapon":     "stick",
		"armor":      "bandage",
		"inventory":  ["stick", "bandage", "candy"],
		"name":       "Chara",
		"gold":       0,
		"kills":      0,
	},
	"sans": {
		"room":       SANS_START_ROOM,
		"pos":        Vector2(200, 200),
		"hp":         1,
		"hp_max":     1,
		"lv":         1,
		"exp":        0,
		"exp_next":   10,
		"at":         1,
		"df":         1,
		"weapon":     "",
		"armor":      "",
		"inventory":  ["ketchup", "hotdog"],
		"name":       "Sans",
		"stamina":    100.0,
		"stamina_max":100.0,
		"exhausted":  false,
		"stress":     0.0,
		"stress_max": 100.0,
		"gold":       0,
		"kills":      0,
	},
	"monsters": {},
	"chests":   {},
	"traps":    {},
	"pickups":  {},   # item pickups already taken: pickup_id → who took it
	"savepoint":{"room": "", "spawn": ""},
}

var save_snapshot: Dictionary = {}

# ── Sans's map of the Ruins ──
# Sans does not know the Ruins: his map starts empty and a room appears on it once
# he has been there. Kept OUTSIDE world_state on purpose: a rollback does not erase
# it — Sans remembers. The Human always sees the whole map.
signal sans_map_changed()
var sans_known_rooms := {}

func reveal_room_for_sans(room: String) -> void:
	if room != "" and not sans_known_rooms.has(room):
		sans_known_rooms[room] = true
		sans_map_changed.emit()


func is_room_known_to_sans(room: String) -> bool:
	return sans_known_rooms.has(room)


# ── The start of the game: Sans's call ──
# Sans kills the Froggit by Toriel's house, takes its phone and calls Toriel; that call is
# what makes her leave the Human. The two wait for each other: the call goes through only
# when BOTH are ready —
#   "human_ready" — the Human has finished Toriel's lessons and the Dummy
#                   (scripts/story/human_intro.gd);
#   "sans_ready"  — Sans has dialled.
#   "call_done"   — the call happened: the open game in the Ruins begins.
# Outside world_state (a rollback does not undo it) and sent to the other player.
signal intro_changed()
const INTRO_START := {"human_ready": false, "sans_ready": false, "call_done": false}
var intro := INTRO_START.duplicate()

func intro_set(key: String, value: bool) -> void:
	if intro.get(key) == value:
		return
	intro[key] = value
	intro_changed.emit()
	if _pvp_online():
		rpc_intro_set.rpc(key, value)
	_after_call_check()


@rpc("any_peer", "call_remote", "reliable")
func rpc_intro_set(key: String, value: bool) -> void:
	intro[key] = value
	intro_changed.emit()
	_after_call_check()


# ── Toriel goes home after the call; whoever fights her leaves the Ruins ──
#   toriel_state: "away" (with the Human / on her way) → "home" (in the yard, Room_42,
#   TORIEL_WALK_HOME seconds after the call) → "spared" (went into the house) / "dead".
#   left_ruins[key]: that player fought her — the way out (Room_51, to Snowdin) is open.
# Outside world_state: a rollback does not undo them. Sent to the other player.
signal toriel_changed()
signal round_over(key: String)
const TORIEL_WALK_HOME := 40.0
var toriel_state := "away"
var left_ruins := {"human": false, "sans": false}
var _toriel_walking := false

func _after_call_check() -> void:
	if intro["call_done"] and toriel_state == "away" and not _toriel_walking:
		_toriel_walking = true
		get_tree().create_timer(TORIEL_WALK_HOME).timeout.connect(func():
			_toriel_walking = false
			if toriel_state == "away":
				set_toriel_state("home"))


func set_toriel_state(state: String) -> void:
	toriel_state = state
	toriel_changed.emit()
	if _pvp_online():
		rpc_toriel_state.rpc(state)


@rpc("any_peer", "call_remote", "reliable")
func rpc_toriel_state(state: String) -> void:
	toriel_state = state
	toriel_changed.emit()


func set_left_ruins(key: String) -> void:
	left_ruins[key] = true
	toriel_changed.emit()
	if _pvp_online():
		rpc_left_ruins.rpc(key)


@rpc("any_peer", "call_remote", "reliable")
func rpc_left_ruins(key: String) -> void:
	left_ruins[key] = true
	toriel_changed.emit()


# Someone walked out of the Ruins (to Snowdin): the round is over for both.
func end_round(key: String) -> void:
	round_over.emit(key)
	if _pvp_online():
		rpc_end_round.rpc(key)


@rpc("any_peer", "call_remote", "reliable")
func rpc_end_round(key: String) -> void:
	round_over.emit(key)


func reset_round_story() -> void:
	toriel_state = "away"
	left_ruins = {"human": false, "sans": false}
	_toriel_walking = false


func intro_call_can_connect() -> bool:
	return intro["human_ready"] and intro["sans_ready"]


# Until the call each one stays in their own start: the Human with Toriel (the fall,
# Flowey, her lessons, the Dummy), Sans at the Ruins door, in the basement, the house
# and its yard. Doors out of there stay shut (door.gd asks this).
const INTRO_AREA := {
	"human": ["Room_01", "Room_02", "Room_03", "Room_04", "Room_05", "Room_06", "Room_27"],
	"sans": ["Room_42", "Room_43", "Room_44", "Room_45", "Room_46", "Room_47", "Room_48", "Room_49", "Room_50", "Room_51"],
}

func intro_allows(player_key: String, room: String) -> bool:
	return intro["call_done"] or room in INTRO_AREA.get(player_key, [room])


# ── Settings (user://settings.cfg) ──
#   language       — "ru" / "en": the menus (localization/ui.csv). Dialogues are Russian for now.
#   skip_tutorial  — this player starts after their tutorial (Human: after the Dummy,
#                    Sans: after the Froggit). Each PC decides for its own player.
signal settings_changed()
const SETTINGS_FILE := "user://settings.cfg"
const LANGUAGES := ["ru", "en"]
var settings := {"language": "ru", "skip_tutorial": false}

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE) == OK:
		for k in settings.keys():
			settings[k] = cfg.get_value("settings", k, settings[k])
	if not settings["language"] in LANGUAGES:
		settings["language"] = "ru"
	TranslationServer.set_locale(settings["language"])


func set_setting(key: String, value) -> void:
	settings[key] = value
	if key == "language":
		TranslationServer.set_locale(value)
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_FILE)
	settings_changed.emit()


# ── The HP bar under the battle box ──
# Its length follows MAX HP, like in the original: 20 HP (LV 1) → 24 px, 99 HP → 119 px.
# Sans with his 1 HP gets a sliver (never thinner than HP_BAR_MIN).
const HP_BAR_PX_PER_HP := 1.2
const HP_BAR_MIN := 4.0

func hp_bar_width(max_hp: int) -> float:
	return maxf(HP_BAR_MIN, max_hp * HP_BAR_PX_PER_HP)


# ── Flowey ──
# The Human meets Flowey once per run, on the grass of Room_02 (scripts/battle/flowey_intro.gd).
# What the Human chose when the menu broke through: "" = not met yet, "fight" / "act" /
# "item" / "mercy". Outside world_state like Sans's map: a rollback does not bring the
# lesson back — Flowey remembers too. Sent to the other player so his Flowey goes as well.
signal flowey_changed()
var flowey_choice := ""

func set_flowey_choice(choice: String) -> void:
	flowey_choice = choice
	flowey_changed.emit()
	if _pvp_online():
		rpc_flowey_choice.rpc(choice)


@rpc("any_peer", "call_remote", "reliable")
func rpc_flowey_choice(choice: String) -> void:
	flowey_choice = choice
	flowey_changed.emit()
var has_save: bool = false
var is_loh_mode: bool = false
var is_pussy_mode: bool = false

# Networking
var is_multiplayer: bool = false
const PORT = 8910
const DEFAULT_IP = "127.0.0.1"
var client_peer_id: int = 0
var human_peer_id: int = 1
var sans_peer_id: int = 0

signal state_changed()
signal player_switched()
signal game_saved()
signal game_reset()
signal monster_killed(monster_id: String, killer_key: String)
signal achievement_unlocked(id: String, data: Dictionary)
signal server_started(port: int)
signal client_connected_to_host(id: int)
signal enter_char_select()
signal char_choice_updated(peer_id: int, choice: int, is_ready: bool, player_name: String)
signal connection_failed()
signal server_disconnected()
signal pvp_opponent_dodge_ended(remaining_hp: int, remaining_stamina: float)
signal pvp_opponent_acted(act_name: String, act_text: String)
signal pvp_opponent_used_item(item_name: String, heal_amt: int, new_hp: int)
signal pvp_opponent_fled()
signal pvp_soul_position_updated(pos: Vector2)
signal pvp_round_started(attacker_key: String)
signal pvp_hazard_spawned(data: Dictionary)
signal pvp_round_ended()
signal pvp_round_event(kind: String, value: float)

# ── Achievements ──
# Five of them. "group": "game" — the main game; "jamal" — the secret (hidden until unlocked).
var achievements: Dictionary = {
	"start_human": {"group": "game", "title": "Упавший", "desc": "Начни игру за человека", "unlocked": false},
	"lv5_human": {"group": "game", "title": "Не такой уж невинный", "desc": "Получи 5 УР за человека", "unlocked": false},
	"start_sans": {"group": "game", "title": "Не до шуток", "desc": "Начни игру за Санса", "unlocked": false},
	"lv5_sans": {"group": "game", "title": "Тяжёлая ноша", "desc": "Получи 5 УР за Санса", "unlocked": false},
	"jamal_fight": {"group": "jamal", "title": "С днём рождения?", "desc": "Начни бой с другом в режиме Джамала", "unlocked": false},
}

const ACHIEVEMENTS_FILE = "user://achievements.json"

func _load_achievements() -> void:
	if FileAccess.file_exists(ACHIEVEMENTS_FILE):
		var file = FileAccess.open(ACHIEVEMENTS_FILE, FileAccess.READ)
		if file:
			var json_str = file.get_as_text()
			var parsed = JSON.parse_string(json_str)
			if parsed is Dictionary:
				for k in parsed.keys():
					if achievements.has(k) and parsed[k] is bool:
						achievements[k]["unlocked"] = parsed[k]

func _save_achievements() -> void:
	var to_save = {}
	for k in achievements.keys():
		to_save[k] = achievements[k]["unlocked"]
	var file = FileAccess.open(ACHIEVEMENTS_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(to_save))

func reset_achievements() -> void:
	for k in achievements.keys():
		achievements[k]["unlocked"] = false
	_save_achievements()
	print("[GameManager] Achievements have been reset.")

# A little "★ Достижение" box sliding in at the top for a few seconds.
func _achievement_toast(title: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 130
	get_tree().root.add_child(layer)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0.9)
	st.border_color = Color(1, 0.92, 0.016)
	st.set_border_width_all(3)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = "★ Достижение: " + title
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(1, 0.92, 0.016))
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		l.add_theme_font_override("font", load("res://fonts/DeterminationMono.otf"))
	panel.add_child(l)
	layer.add_child(panel)
	var w := panel.get_combined_minimum_size().x
	panel.position = Vector2((1152 - w) / 2.0, -60)
	var tw := panel.create_tween()
	tw.tween_property(panel, "position:y", 14.0, 0.35).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "position:y", -60.0, 0.3)
	tw.tween_callback(layer.queue_free)


func unlock_achievement(id: String) -> bool:
	if achievements.has(id) and not achievements[id]["unlocked"]:
		achievements[id]["unlocked"] = true
		_save_achievements()
		achievement_unlocked.emit(id, achievements[id])
		print("[Achievement Unlocked] ", achievements[id]["title"])
		_achievement_toast(achievements[id]["title"])
		return true
	return false

# ── ESC Hold to Quit (4 seconds) ──
var esc_hold_timer: float = 0.0
const ESC_HOLD_DURATION: float = 4.0
var esc_canvas: CanvasLayer
var esc_panel: PanelContainer
var esc_bar: ProgressBar
var esc_label: Label

func _ready() -> void:
	_load_achievements()
	_load_settings()
	_setup_esc_quit_ui()

func _setup_esc_quit_ui() -> void:
	esc_canvas = CanvasLayer.new()
	esc_canvas.layer = 128
	add_child(esc_canvas)
	
	esc_panel = PanelContainer.new()
	esc_panel.visible = false
	esc_panel.custom_minimum_size = Vector2(340, 58)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.05, 0.95)
	style.border_color = Color(1.0, 1.0, 1.0, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	esc_panel.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	
	esc_label = Label.new()
	esc_label.text = "Выход из игры... (удерживайте ESC)"
	esc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists("res://fonts/DeterminationMono.ttf"):
		esc_label.add_theme_font_override("font", load("res://fonts/DeterminationMono.ttf"))
	elif ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		esc_label.add_theme_font_override("font", load("res://fonts/DeterminationMono.otf"))
	esc_label.add_theme_font_size_override("font_size", 16)
	esc_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.016))
	vbox.add_child(esc_label)
	
	esc_bar = ProgressBar.new()
	esc_bar.custom_minimum_size = Vector2(300, 12)
	esc_bar.max_value = ESC_HOLD_DURATION
	esc_bar.show_percentage = false
	var bar_bg = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.2, 0.2, 0.2)
	var bar_fg = StyleBoxFlat.new()
	bar_fg.bg_color = Color(1.0, 0.2, 0.2)
	esc_bar.add_theme_stylebox_override("background", bar_bg)
	esc_bar.add_theme_stylebox_override("fill", bar_fg)
	vbox.add_child(esc_bar)
	
	esc_panel.add_child(vbox)
	esc_canvas.add_child(esc_panel)
	
	# Position at top center of 1152x648 window
	esc_panel.position = Vector2((1152 - 340) / 2.0, 20)

func _process(delta: float) -> void:
	_handle_esc_quit(delta)

func _handle_esc_quit(delta: float) -> void:
	if Input.is_key_pressed(KEY_ESCAPE):
		esc_hold_timer += delta
		if esc_hold_timer >= 0.25:
			if esc_panel:
				esc_panel.visible = true
				esc_bar.value = esc_hold_timer
				var left = maxf(0.0, ESC_HOLD_DURATION - esc_hold_timer)
				esc_label.text = "Выход из игры через %.1f сек..." % left
		if esc_hold_timer >= ESC_HOLD_DURATION:
			get_tree().quit()
	else:
		if esc_hold_timer > 0.0:
			esc_hold_timer = 0.0
			if esc_panel:
				esc_panel.visible = false

# ── This round's layout: where the save points and chests stand (RoundLayout) ──
# One number from the host, so both players build the same layout. 0 = not picked yet
# (World picks one itself: offline / tests).
var round_seed := 0

@rpc("authority", "call_local", "reliable")
func rpc_round_seed(seed: int) -> void:
	round_seed = seed

# ════════════════════════════════════════
#  NETWORKING & UPNP
# ════════════════════════════════════════
var external_ip: String = ""
var upnp_status: String = ""
var upnp_success: bool = false
signal upnp_completed(success: bool, ext_ip: String, status_msg: String)

func start_upnp_async() -> void:
	upnp_status = "Поиск UPnP роутера..."
	var thread = Thread.new()
	thread.start(_run_upnp_discovery)

func _run_upnp_discovery() -> void:
	var upnp = UPNP.new()
	var discover_result = upnp.discover(2000, 2, "InternetGatewayDevice")
	if discover_result != UPNP.UPNP_RESULT_SUCCESS:
		upnp_success = false
		upnp_status = "UPnP роутер не найден"
		print("[GameManager] ", upnp_status)
		call_deferred("emit_signal", "upnp_completed", false, "", upnp_status)
		return
		
	var gateway = upnp.get_gateway()
	if not gateway or not gateway.is_valid_gateway():
		upnp_success = false
		upnp_status = "UPnP шлюз не активен"
		print("[GameManager] ", upnp_status)
		call_deferred("emit_signal", "upnp_completed", false, "", upnp_status)
		return
		
	var udp_res = upnp.add_port_mapping(PORT, PORT, "DusttaleRaceUDP", "UDP")
	var tcp_res = upnp.add_port_mapping(PORT, PORT, "DusttaleRaceTCP", "TCP")
	external_ip = upnp.query_external_address()
	
	if udp_res == UPNP.UPNP_RESULT_SUCCESS or tcp_res == UPNP.UPNP_RESULT_SUCCESS:
		upnp_success = true
		upnp_status = "Порт %d открыт! Внешний IP: %s" % [PORT, external_ip]
	else:
		upnp_success = false
		upnp_status = "Роутер отклонил проброс порта"
		
	print("[GameManager] ", upnp_status)
	call_deferred("emit_signal", "upnp_completed", upnp_success, external_ip, upnp_status)

func get_best_local_ip() -> String:
	# Prioritize Radmin VPN virtual network IP (26.x.x.x)
	var radmin = get_radmin_ip()
	if radmin != "": return radmin
	var lan = get_lan_ip()
	if lan != "": return lan
	return "127.0.0.1"

func get_radmin_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("26."):
			return ip
	return ""

func get_lan_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return ""

func host_game() -> void:
	is_multiplayer = true
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(PORT, 2)
	if err != OK:
		push_error("Failed to host: ", err)
		is_multiplayer = false
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	print("[GameManager] Hosted server on port ", PORT)
	server_started.emit(PORT)

func _on_peer_connected(id: int) -> void:
	print("[GameManager] Client connected with ID: ", id)
	client_peer_id = id
	client_connected_to_host.emit(id)
	await get_tree().create_timer(0.4).timeout
	sync_secret_mode.rpc(secret_jamal)   # same reliable channel: arrives before char select
	enter_char_select_screen.rpc()


# ── Secret mode: a one-off joke boss fight, Human vs Jamal ──
# Unlocked by typing G-A-Y in the main menu; the host's choice is sent to the client.
# Nothing of Sans: no Ruins, no overworld — the match starts straight in the
# arena (scenes/battle/JamalArena.tscn) and ends with the credits.
# The network roles and the battle code call the second player "sans"; during the
# fight that slot holds Jamal's own stats (JAMAL_STATS), and Sans's are put back after.
var secret_jamal := false
const JAMAL_BATTLE_TEX := "res://sprites/enemies/jamal/battle/jamal_battle.png"
const JAMAL_ARENA := "res://scenes/battle/JamalArena.tscn"
const JAMAL_STATS := {
	"name": "Джамал", "room": "", "pos": Vector2.ZERO,
	"hp": 90, "hp_max": 90, "lv": 1, "exp": 0, "exp_next": 10, "at": 1, "df": 1,
	"weapon": "", "armor": "", "inventory": ["kfc", "kfc", "cola", "cola"],
	"gold": 0, "kills": 0, "stamina": 100.0, "stamina_max": 100.0,
}
# Stage 2 (ЛучеДжамал, scripts/battle/pvp/luche_round.gd): his HP after he "dies" in stage 1.
const LUCHE_JAMAL_HP := 260
# The Human in this fight: LV 8 with the HP of LV 8 (20 + 4 per level = 48),
# and a bag full of food instead of more HP.
# Laid over the Human's slot for the fight; the real Human is put back after.
# He wears the stick and the bandage, like at the start of the real game: his PvP
# attacks are the stick's A / D swings. The knife and the ribbon are in the bag —
# equip the knife (ITEM) and the attacks become Q W E R + mouse.
# AT / DF are 2 higher than they were with the knife and the ribbon, so the totals stay the same.
const JAMAL_FIGHT_HUMAN := {
	"hp": 48, "hp_max": 48, "lv": 8, "at": 26, "df": 16,
	"weapon": "stick", "armor": "bandage",
	"inventory": ["teriyaki", "teriyaki", "teriyaki", "teriyaki", "shafa", "shafa", "shafa", "shafa",
		"kfc", "kfc", "heal_small", "heal_small", "stick", "bandage", "knife", "ribbon"],
}
var _sans_backup: Dictionary = {}
var _human_backup: Dictionary = {}

func second_player_title() -> String:
	return "ДЖАМАЛ" if secret_jamal else "САНС"


@rpc("authority", "call_local", "reliable")
func sync_secret_mode(on: bool) -> void:
	secret_jamal = on
	print("[GameManager] Secret Jamal mode: ", on)


# Jamal's own stats into the second player's slot (Sans's are kept aside).
func begin_jamal_battle() -> void:
	if _sans_backup.is_empty():
		_sans_backup = world_state["sans"].duplicate(true)
	world_state["sans"] = JAMAL_STATS.duplicate(true)
	if _human_backup.is_empty():
		_human_backup = world_state["human"].duplicate(true)
	world_state["human"].merge(JAMAL_FIGHT_HUMAN.duplicate(true), true)


# Back to normal: Sans and the Human get their slots back, the secret is off.
func end_jamal_battle() -> void:
	if not _sans_backup.is_empty():
		world_state["sans"] = _sans_backup
		_sans_backup = {}
	if not _human_backup.is_empty():
		world_state["human"] = _human_backup
		_human_backup = {}
	secret_jamal = false


# ── Endings ──
# The ending scene reads `pending_ending` ("pacifist" / "genocide" / "jamal_win").
var pending_ending := ""
var in_ending := false

func go_to_ending(kind: String) -> void:
	pending_ending = kind
	in_ending = true
	get_tree().call_group("battle_layer", "queue_free")   # battles live on their own layer
	get_tree().change_scene_to_file("res://scenes/ui/EndingCredits.tscn")

func _on_peer_disconnected(id: int) -> void:
	print("[GameManager] Peer disconnected: ", id)
	if id == client_peer_id:
		client_peer_id = 0

@rpc("call_local", "authority", "reliable")
func enter_char_select_screen() -> void:
	print("[GameManager] Entering character selection screen...")
	enter_char_select.emit()

@rpc("any_peer", "call_remote", "reliable")
func rpc_send_char_choice(choice: int, is_ready: bool, p_name: String) -> void:
	var sender_id = multiplayer.get_remote_sender_id()
	char_choice_updated.emit(sender_id, choice, is_ready, p_name)

func send_char_choice(choice: int, is_ready: bool, p_name: String) -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		rpc_send_char_choice.rpc(choice, is_ready, p_name)

@rpc("call_local", "authority", "reliable")
func sync_roles_and_start_match(h_peer_id: int, s_peer_id: int, h_name: String, s_name: String) -> void:
	human_peer_id = h_peer_id
	sans_peer_id = s_peer_id
	world_state["human"]["name"] = h_name
	world_state["sans"]["name"] = s_name
	
	var my_id = multiplayer.get_unique_id()
	if my_id == human_peer_id:
		controlled_player = PlayerType.HUMAN
	else:
		controlled_player = PlayerType.SANS
		
	print("[GameManager] Match started! Human: peer %d (%s), Sans: peer %d (%s). Local control: %s" % [
		human_peer_id, h_name, sans_peer_id, s_name, get_controlled_name()
	])
	if secret_jamal:
		unlock_achievement("jamal_fight")
		begin_jamal_battle()   # straight into the boss fight, no Ruins
		get_tree().change_scene_to_file(JAMAL_ARENA)
		return
	get_tree().change_scene_to_file("res://scenes/world/World.tscn")

@rpc("call_local", "authority", "reliable")
func start_multiplayer_match() -> void:
	get_tree().change_scene_to_file("res://scenes/world/World.tscn")

@rpc("call_local", "authority", "reliable")
func _assign_sans_authority(id: int) -> void:
	sans_peer_id = id

func join_game(ip: String = DEFAULT_IP) -> void:
	is_multiplayer = true
	var host_addr = ip.strip_edges()
	var host_port = PORT
	if ":" in host_addr:
		var parts = host_addr.split(":")
		host_addr = parts[0].strip_edges()
		if parts.size() > 1 and parts[1].strip_edges().is_valid_int():
			host_port = parts[1].strip_edges().to_int()
			
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(host_addr, host_port)
	if err != OK:
		push_error("Failed to join %s:%d (err %d)" % [host_addr, host_port, err])
		is_multiplayer = false
		connection_failed.emit()
		return
	multiplayer.multiplayer_peer = peer
	print("[GameManager] Joining server at %s:%d" % [host_addr, host_port])
	
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _on_connected_to_server() -> void:
	print("[GameManager] Connected to server successfully! Waiting for character selection...")

func _on_connection_failed() -> void:
	print("[GameManager] Connection to server failed!")
	stop_multiplayer()
	connection_failed.emit()

func _on_server_disconnected() -> void:
	print("[GameManager] Server disconnected!")
	stop_multiplayer()
	if in_ending:
		return  # the host left the credits first: let this player watch theirs to the end
	server_disconnected.emit()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")

func stop_multiplayer() -> void:
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_multiplayer = false
	client_peer_id = 0

@rpc("any_peer", "call_remote", "reliable")
func sync_player_name(player_key: String, p_name: String) -> void:
	if world_state.has(player_key):
		world_state[player_key]["name"] = p_name
		emit_signal("state_changed")

# ════════════════════════════════════════
#  PVP BATTLE RELAY (Turn-based multiplayer)
# ════════════════════════════════════════
func send_pvp_dodge_ended(remaining_hp: int, remaining_stamina: float) -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer():
		rpc_pvp_opponent_dodge_ended.rpc(remaining_hp, remaining_stamina)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_opponent_dodge_ended(remaining_hp: int, remaining_stamina: float) -> void:
	pvp_opponent_dodge_ended.emit(remaining_hp, remaining_stamina)

func send_pvp_act(act_name: String, act_text: String) -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer():
		rpc_pvp_opponent_acted.rpc(act_name, act_text)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_opponent_acted(act_name: String, act_text: String) -> void:
	pvp_opponent_acted.emit(act_name, act_text)

func send_pvp_item(item_name: String, heal_amt: int, new_hp: int) -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer():
		rpc_pvp_opponent_used_item.rpc(item_name, heal_amt, new_hp)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_opponent_used_item(item_name: String, heal_amt: int, new_hp: int) -> void:
	pvp_opponent_used_item.emit(item_name, heal_amt, new_hp)

func send_pvp_fled() -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer():
		rpc_pvp_opponent_fled.rpc()

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_opponent_fled() -> void:
	pvp_opponent_fled.emit()

func send_pvp_soul_position(pos: Vector2) -> void:
	if is_multiplayer and multiplayer.has_multiplayer_peer():
		rpc_pvp_soul_position.rpc(pos)

# unreliable_ordered: a late, out-of-order packet is dropped instead of yanking the soul back.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_pvp_soul_position(pos: Vector2) -> void:
	pvp_soul_position_updated.emit(pos)

# ── PvP ROUND RELAY (scripts/battle/pvp/pvp_round.gd) ──
# The attacker announces the round and sends each attack as a Dictionary;
# the defender replays them, decides hits itself and reports back.

func _pvp_online() -> bool:
	return is_multiplayer and multiplayer.has_multiplayer_peer() \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


# Round trip to the other player, in seconds (ENet's own smoothed ping); 0 offline.
const NET_RTT_MAX := 0.4
func net_rtt() -> float:
	if not _pvp_online():
		return 0.0
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return 0.0
	var peer: ENetPacketPeer = mp.get_peer(client_peer_id if multiplayer.is_server() else 1)
	if peer == null:
		return 0.0
	return clampf(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0, 0.0, NET_RTT_MAX)


# How much later the attacker's OWN copy of an attack should strike, so that on his
# screen it meets the soul where the defender really is:
#   the attack reaches the defender one ping-half late, and the soul position comes
#   back one ping-half late (+ the smoothing of the remote soul) → a whole round trip.
# Without this the attacker sees the attack hit a soul that on the defender's screen
# (the one that decides) had already moved away — "it hit on my screen but did nothing".
const NET_SOUL_SMOOTH := 0.03
func attack_lag() -> float:
	var rtt := net_rtt()
	return 0.0 if rtt <= 0.0 else rtt + NET_SOUL_SMOOTH


# The copy of an attack the attacker plays himself: same attack, its warning just
# longer by attack_lag(). Attacks steered live from this screen (car, laser) are left as they are.
static func local_attack_copy(data: Dictionary, lag: float) -> Dictionary:
	if lag <= 0.0 or data.get("kind", "") in ["mode", "car", "laser"]:
		return data
	var d := data.duplicate()
	d["tele"] = float(d.get("tele", 0.5)) + lag
	return d

func send_pvp_round_start(attacker_key: String) -> void:
	if _pvp_online():
		rpc_pvp_round_start.rpc(attacker_key)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_round_start(attacker_key: String) -> void:
	pvp_round_started.emit(attacker_key)

func send_pvp_hazard(data: Dictionary) -> void:
	if _pvp_online():
		rpc_pvp_hazard.rpc(data)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_hazard(data: Dictionary) -> void:
	pvp_hazard_spawned.emit(data)

func send_pvp_round_end() -> void:
	if _pvp_online():
		rpc_pvp_round_end.rpc()

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_round_end() -> void:
	pvp_round_ended.emit()

# Defender → attacker: "hit" / "miss" / "blink" / "dead" with the HP or stamina left.
func send_pvp_round_event(kind: String, value: float) -> void:
	if _pvp_online():
		rpc_pvp_round_event.rpc(kind, value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_pvp_round_event(kind: String, value: float) -> void:
	pvp_round_event.emit(kind, value)


# Attacker → defender: a hazard the attacker steers live (Jamal's car), ~30 times a second.
signal pvp_object_updated(id: String, pos: Vector2, rot: float)

func send_pvp_object(id: String, pos: Vector2, rot: float) -> void:
	if _pvp_online():
		rpc_pvp_object.rpc(id, pos, rot)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_pvp_object(id: String, pos: Vector2, rot: float) -> void:
	pvp_object_updated.emit(id, pos, rot)




# ════════════════════════════════════════
#  SAVE / RESET
# ════════════════════════════════════════
func save_game() -> void:
	# Heal human at savepoint according to determination siphon mechanics
	var h = world_state["human"]
	var heal_cap = get_human_save_heal_cap()
	h["hp"] = max(h["hp"], heal_cap)
	world_state["save_count"] = world_state.get("save_count", 0) + 1
	save_snapshot = world_state.duplicate(true)
	has_save = true
	# Online: the other player snapshots their own copy at the same moment,
	# so a rollback returns each machine to its own exact state.
	if _pvp_online():
		rpc_take_snapshot.rpc()
	emit_signal("game_saved")
	emit_signal("state_changed")
	print("[GameManager] Saved. Human HP restored to %d/%d (cap: %d)" % [h["hp"], h["hp_max"], heal_cap])


@rpc("any_peer", "call_remote", "reliable")
func rpc_take_snapshot() -> void:
	save_snapshot = world_state.duplicate(true)
	has_save = true


func reset_to_save() -> void:
	if not has_save:
		return
	world_state = save_snapshot.duplicate(true)
	emit_signal("game_reset")
	emit_signal("state_changed")
	print("[GameManager] Reset.")


# ── Rollback: the whole world returns to the last save — Sans included. ──
# Used by the Human's hold-] RESET, by death, and by BREAK SOUL.
# Online, the other player's world rolls back too (Sans remembers — that's the lore).
signal rolled_back(by_me: bool)

func rollback() -> bool:
	if not has_save:
		return false
	_apply_rollback()
	if _pvp_online():
		rpc_rollback.rpc()
	rolled_back.emit(true)
	return true


@rpc("any_peer", "call_remote", "reliable")
func rpc_rollback() -> void:
	if has_save:
		_apply_rollback()
		rolled_back.emit(false)


func _apply_rollback() -> void:
	reset_to_save()
	get_tree().call_group("world", "on_reset")


# ════════════════════════════════════════
#  PLAYER SWITCH
# ════════════════════════════════════════
func switch_controlled_player() -> void:
	controlled_player = PlayerType.SANS if controlled_player == PlayerType.HUMAN else PlayerType.HUMAN
	emit_signal("player_switched")
	emit_signal("state_changed")
	print("[GameManager] Controlling: ", get_controlled_name())

# "human" / "sans": who is played on this PC.
func local_key() -> String:
	return "human" if controlled_player == PlayerType.HUMAN else "sans"

func get_controlled_name() -> String:
	return "Human" if controlled_player == PlayerType.HUMAN else "Sans"

func get_controlled_player_name() -> String:
	return get_controlled_name()


# ════════════════════════════════════════
#  STATE ACCESSORS
# ════════════════════════════════════════
func get_human() -> Dictionary: return world_state["human"]
func get_sans()  -> Dictionary: return world_state["sans"]
func get_monsters() -> Dictionary: return world_state["monsters"]
func get_chests()   -> Dictionary: return world_state["chests"]

func update_player_pos(key: String, pos: Vector2) -> void:
	world_state[key]["pos"] = pos

func update_player_room(key: String, room: String) -> void:
	world_state[key]["room"] = room
	if key == "sans":
		reveal_room_for_sans(room)
	if is_multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		sync_player_room.rpc(key, room)

@rpc("any_peer", "call_remote", "reliable")
func sync_player_room(key: String, room: String) -> void:
	var old_room = world_state[key]["room"] if world_state.has(key) and world_state[key].has("room") else ""
	if world_state.has(key):
		world_state[key]["room"] = room
	emit_signal("state_changed")
	var world = get_tree().root.get_node_or_null("World")
	if world:
		if "last_room_entrant" in world:
			world.last_room_entrant = key
		if world.has_method("_load_room"):
			world._load_room(room)
		if world.has_method("_update_visibility"):
			world._update_visibility()
		if old_room != "" and old_room != room and world.has_method("_unload_if_empty"):
			world._unload_if_empty(old_room)


# ════════════════════════════════════════
#  INVENTORY
# ════════════════════════════════════════
# False if the item is unknown or the inventory is full (MAX_INVENTORY).
# ── How a player looks to the other one: LV (Sans wears the hood from LV 4) and whether
# the knife is on him (Sans draws it before a fight with the Human). Inventories are not
# shared online, so this little bit is sent on its own.
signal look_changed()

func share_look(player_key: String) -> void:
	look_changed.emit()
	if _pvp_online() and world_state.has(player_key):
		var p: Dictionary = world_state[player_key]
		rpc_look.rpc(player_key, int(p.get("lv", 1)), "knife" in p.get("inventory", []))


@rpc("any_peer", "call_remote", "reliable")
func rpc_look(player_key: String, lv: int, knife: bool) -> void:
	world_state[player_key]["lv"] = lv
	world_state[player_key]["shown_knife"] = knife
	look_changed.emit()


func carries_knife(player_key: String) -> bool:
	var p: Dictionary = world_state[player_key]
	return "knife" in p.get("inventory", []) or p.get("shown_knife", false)


func add_item(player_key: String, item_id: String) -> bool:
	if not ITEMS.has(item_id):
		push_error("[GameManager] Unknown item: " + item_id)
		return false
	var inv: Array = world_state[player_key]["inventory"]
	if inv.size() >= MAX_INVENTORY:
		return false
	inv.append(item_id)
	emit_signal("state_changed")
	print("[GameManager] %s got: %s" % [player_key, item_id])
	if item_id == "knife":
		share_look(player_key)
	return true


func is_inventory_full(player_key: String) -> bool:
	return world_state[player_key]["inventory"].size() >= MAX_INVENTORY


# ── Item pickups lying in rooms (scenes/objects/ItemPickup.tscn) ──
func is_pickup_taken(pickup_id: String) -> bool:
	return world_state.get_or_add("pickups", {}).has(pickup_id)


func take_pickup(pickup_id: String, taker_key: String) -> void:
	_apply_pickup_taken(pickup_id, taker_key)
	if _pvp_online():
		sync_pickup_taken.rpc(pickup_id, taker_key)


@rpc("any_peer", "call_remote", "reliable")
func sync_pickup_taken(pickup_id: String, taker_key: String) -> void:
	_apply_pickup_taken(pickup_id, taker_key)


func _apply_pickup_taken(pickup_id: String, taker_key: String) -> void:
	world_state.get_or_add("pickups", {})[pickup_id] = taker_key
	emit_signal("state_changed")


# ── The shared chest: an "ender chest" for both players (scripts/objects/chest.gd) ──
# Every chest in the game opens the same storage, world_state.chests.shared_chest.items.
# The Human and Sans both put things in and take them out.
# Online the HOST keeps the real list: every change goes through it and it sends the
# whole list back to both, so two players grabbing the last item can't both get it.
signal chest_changed()

func chest_items() -> Array:
	var chests: Dictionary = world_state["chests"]
	if not chests.has("shared_chest"):
		chests["shared_chest"] = {"items": [], "broken": false, "trapped": false, "trap_timer": 0.0}
	return chests["shared_chest"]["items"]


# From `player_key`'s inventory into the chest. True if it went in.
func chest_put(player_key: String, item_id: String) -> bool:
	if not world_state[player_key]["inventory"].has(item_id):
		return false
	remove_item(player_key, item_id)
	if _pvp_online() and not multiplayer.is_server():
		chest_items().append(item_id)          # show it at once; the host's list follows
		chest_changed.emit()
		rpc_chest_put.rpc_id(1, item_id)
	else:
		_host_chest_put(item_id)
	return true


# From the chest into `player_key`'s inventory. Offline / on the host: done now (true).
# On the client: asks the host; the item arrives a moment later if it is still there.
func chest_take(player_key: String, item_id: String) -> bool:
	if is_inventory_full(player_key) or not chest_items().has(item_id):
		return false
	if _pvp_online() and not multiplayer.is_server():
		rpc_chest_take.rpc_id(1, player_key, item_id)
		return true
	_host_chest_take(player_key, item_id, 0)
	return true


@rpc("any_peer", "call_remote", "reliable")
func rpc_chest_put(item_id: String) -> void:
	if multiplayer.is_server():
		_host_chest_put(item_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_chest_take(player_key: String, item_id: String) -> void:
	if multiplayer.is_server():
		_host_chest_take(player_key, item_id, multiplayer.get_remote_sender_id())


func _host_chest_put(item_id: String) -> void:
	chest_items().append(item_id)
	_chest_broadcast()


# `to_peer` 0 = the item goes to this computer's player.
func _host_chest_take(player_key: String, item_id: String, to_peer: int) -> void:
	var items := chest_items()
	var i := items.find(item_id)
	if i == -1:
		_chest_broadcast()                      # someone was faster: just resend the list
		return
	items.remove_at(i)
	if to_peer == 0:
		add_item(player_key, item_id)
	else:
		rpc_chest_give.rpc_id(to_peer, player_key, item_id)
	_chest_broadcast()


@rpc("authority", "call_remote", "reliable")
func rpc_chest_give(player_key: String, item_id: String) -> void:
	if not add_item(player_key, item_id):
		chest_put_back(item_id)                 # bag got full meanwhile: back into the chest


func chest_put_back(item_id: String) -> void:
	if _pvp_online() and not multiplayer.is_server():
		rpc_chest_put.rpc_id(1, item_id)
	else:
		_host_chest_put(item_id)


func _chest_broadcast() -> void:
	if _pvp_online():
		rpc_chest_list.rpc(chest_items().duplicate())
	chest_changed.emit()
	emit_signal("state_changed")


@rpc("authority", "call_remote", "reliable")
func rpc_chest_list(items: Array) -> void:
	var mine := chest_items()
	mine.clear()
	mine.append_array(items)
	chest_changed.emit()
	emit_signal("state_changed")


# ── Traps: spikes and the switches that lower them (scripts/objects/ruins_spikes.gd) ──
# One shared on/off per trap id ("<room>/<group>"): a switch one player presses lowers
# the spikes for both. Kept in world_state, so a rollback puts the spikes back up.
signal trap_changed(trap_id: String, raised: bool)

func is_trap_raised(trap_id: String, default_raised := true) -> bool:
	return world_state.get_or_add("traps", {}).get(trap_id, default_raised)


func set_trap_raised(trap_id: String, raised: bool) -> void:
	_apply_trap(trap_id, raised)
	if _pvp_online():
		sync_trap.rpc(trap_id, raised)


@rpc("any_peer", "call_remote", "reliable")
func sync_trap(trap_id: String, raised: bool) -> void:
	_apply_trap(trap_id, raised)


func _apply_trap(trap_id: String, raised: bool) -> void:
	world_state.get_or_add("traps", {})[trap_id] = raised
	trap_changed.emit(trap_id, raised)
	emit_signal("state_changed")

func remove_item(player_key: String, item_id: String) -> void:
	var inv: Array = world_state[player_key]["inventory"]
	var idx = inv.find(item_id)
	if idx != -1:
		inv.remove_at(idx)
		if world_state[player_key].get("weapon", "") == item_id and not inv.has(item_id):
			world_state[player_key]["weapon"] = ""
		if world_state[player_key].get("armor", "") == item_id and not inv.has(item_id):
			world_state[player_key]["armor"] = ""
		emit_signal("state_changed")
		print("[GameManager] %s dropped: %s" % [player_key, item_id])

# Eat / equip / unequip. Works on world_state and returns a line to show the player.
# Food: the Human gets hp_restore, Sans gets stamina_restore.
# Weapons and armor are for the Human; Sans keeps them only to carry or drop.
func use_item(player_key: String, item_id: String) -> String:
	if not ITEMS.has(item_id):
		return ""
	var item = ITEMS[item_id]
	var p = world_state[player_key]
	var text := ""

	match item["type"]:
		"consumable":
			remove_item(player_key, item_id)
			if player_key == "sans" and secret_jamal:
				# Jamal has real HP: food heals him.
				var j_before: int = p["hp"]
				p["hp"] = mini(p["hp"] + item.get("hp_restore", 0), p["hp_max"])
				text = "* Джамал съел: %s.\n* Восстановлено %d ОЗ." % [item["name"], p["hp"] - j_before]
			elif player_key == "sans":
				var before: float = p.get("stamina", 0.0)
				p["stamina"] = minf(p.get("stamina_max", 100.0), before + item.get("stamina_restore", 0))
				if p["stamina"] >= p.get("stamina_max", 100.0):
					p["exhausted"] = false
				text = "* Санс съел: %s.\n* Стамина +%d." % [item["name"], roundi(p["stamina"] - before)]
				var relief: float = item.get("stress_relief", 0.0)
				if relief > 0.0:
					p["stress"] = maxf(0.0, p.get("stress", 0.0) - relief)
					text = "* Санс достаёт: %s.\n* Долго смотрит. Стресс отступает." % item["name"]
			else:
				var hp_before: int = p["hp"]
				p["hp"] = mini(p["hp"] + item.get("hp_restore", 0), p["hp_max"])
				var healed: int = p["hp"] - hp_before
				text = "* Ты съел: %s.\n* %s" % [item["name"],
					"ОЗ полностью восстановлены." if p["hp"] >= p["hp_max"] else "Восстановлено %d ОЗ." % healed]
		"weapon", "armor":
			var slot: String = item["type"]
			if player_key == "sans" and secret_jamal:
				text = "* Джамалу это не нужно. У него есть кола."
			elif player_key == "sans":
				text = "* Санс вертит в руках: %s.\n* \"не, это не моё.\"" % item["name"]
			elif p.get(slot, "") == item_id:
				p[slot] = ""
				text = "* Ты снял: %s." % item["name"]
			else:
				p[slot] = item_id
				text = "* Ты экипировал: %s." % item["name"]
		"key":
			text = item_description(item_id, player_key)   # story things: only looked at

	print("[GameManager] %s: %s" % [player_key, text.replace("\n", " ")])
	emit_signal("state_changed")
	return text

func get_item_data(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


# 16×16 icon for an item: res://sprites/items/<id>.png (null if there is none yet).
func item_icon(item_id: String) -> Texture2D:
	var path := "res://sprites/items/%s.png" % item_id
	return load(path) if ResourceLoader.exists(path) else null

func get_equipped_at(player_key: String) -> int:
	var p      = world_state[player_key]
	var base   = p.get("at", 0)
	var weapon = p.get("weapon", "")
	if weapon != "" and ITEMS.has(weapon):
		base += ITEMS[weapon]["at_bonus"]
	return base

func get_equipped_df(player_key: String) -> int:
	var p     = world_state[player_key]
	var base  = p.get("df", 0)
	var armor = p.get("armor", "")
	if armor != "" and ITEMS.has(armor):
		base += ITEMS[armor]["df_bonus"]
	return base


# ════════════════════════════════════════
#  EXP / LV / STAT SCALING
# ════════════════════════════════════════
const EXP_THRESHOLDS: Array[int] = [
	0,      # LV 1
	10,     # LV 2
	30,     # LV 3
	70,     # LV 4
	120,    # LV 5
	200,    # LV 6
	300,    # LV 7
	500,    # LV 8
	800,    # LV 9
	1200,   # LV 10
	1700,   # LV 11
	2500,   # LV 12
	3500,   # LV 13
	5000,   # LV 14
	7000,   # LV 15
	10000,  # LV 16
	15000,  # LV 17
	25000,  # LV 18
	50000,  # LV 19
	99999   # LV 20
]

func add_exp(player_key: String, amount: int) -> bool:
	if not world_state.has(player_key):
		return false
	var p = world_state[player_key]
	p["exp"] += amount
	var leveled_up = false
	
	while p["lv"] < 20 and p["exp"] >= EXP_THRESHOLDS[p["lv"]]:
		p["lv"] += 1
		leveled_up = true
		_apply_level_up_stats(player_key)
		print("[GameManager] %s leveled up to LV %d!" % [player_key, p["lv"]])
		
	if p["lv"] >= 20:
		p["exp_next"] = 0
	else:
		p["exp_next"] = max(0, EXP_THRESHOLDS[p["lv"]] - p["exp"])
		
	emit_signal("state_changed")
	if leveled_up:
		share_look(player_key)
		if p["lv"] >= 5 and not secret_jamal and player_key == local_key():
			unlock_achievement("lv5_" + player_key)
	return leveled_up

func _apply_level_up_stats(player_key: String) -> void:
	var p = world_state[player_key]
	var lv: int = p["lv"]
	
	if player_key == "human":
		# Canonical Undertale scaling:
		# LV 1: HP 20, AT 10, DF 10
		# Each LV: HP +4, AT +2, DF +1 every 2 levels
		if lv >= 20:
			p["hp_max"] = 99
			p["at"] = 99
			p["df"] = 99
		else:
			p["hp_max"] = 20 + (lv - 1) * 4
			p["at"] = 10 + (lv - 1) * 2
			p["df"] = 10 + int((lv - 1) / 2)
		p["hp"] = p["hp_max"] # Fully restored on level up
	elif player_key == "sans":
		# Dusttale Sans scaling:
		# HP is always 1 (Glass cannon)
		p["hp_max"] = 1
		p["hp"] = 1
		# Stamina: +15 max stamina per LV (LV 1: 100, LV 2: 115, LV 3: 130...)
		p["stamina_max"] = 100.0 + (lv - 1) * 15.0
		p["stamina"] = p["stamina_max"] # Fully restored stamina
		p["exhausted"] = false
		p["stress"] = maxf(0.0, p.get("stress", 0.0) - 25.0)
		# AT: +2 per LV (boosts blasters and combat damage)
		p["at"] = 1 + (lv - 1) * 2
		# DF: +1 per 2 LVs (reduces stamina dodge cost)
		p["df"] = 1 + int((lv - 1) / 2)

func add_gold(player_key: String, amount: int) -> void:
	if world_state.has(player_key):
		world_state[player_key]["gold"] = world_state[player_key].get("gold", 0) + amount
		emit_signal("state_changed")

func record_kill(player_key: String) -> void:
	if world_state.has(player_key):
		world_state[player_key]["kills"] = world_state[player_key].get("kills", 0) + 1
		if player_key == "sans":
			# he does not want to: every kill weighs on him (Persistence: a little less)
			var s: Dictionary = world_state["sans"]
			var add := KILL_STRESS * (0.7 if sans_path == "persistence" else 1.0)
			s["stress"] = minf(s.get("stress_max", 100.0), s.get("stress", 0.0) + add)
		emit_signal("state_changed")


# ── Sans's breakdown (scripts/story/breakdown.gd) ──
# When his stress is full he breaks down once and chooses his path:
#   "persistence" — "I'll carry it": stress grows slower afterwards;
#   "determination" — "Doesn't matter": his hits are stronger, stamina goes faster.
# Outside world_state: a rollback does not undo it — Sans remembers.
signal sans_path_changed()
const KILL_STRESS := 12.0
var sans_path := ""

func sans_breakdown_due() -> bool:
	var s: Dictionary = world_state["sans"]
	return sans_path == "" and not secret_jamal and float(s.get("stress", 0.0)) >= float(s.get("stress_max", 100.0)) - 0.01


func set_sans_path(path: String) -> void:
	sans_path = path
	sans_path_changed.emit()
	if _pvp_online():
		rpc_sans_path.rpc(path)


@rpc("any_peer", "call_remote", "reliable")
func rpc_sans_path(path: String) -> void:
	sans_path = path
	sans_path_changed.emit()

func is_human_pacifist() -> bool:
	return world_state["human"].get("kills", 0) == 0

func is_human_genocide() -> bool:
	return world_state["human"].get("kills", 0) > 0

func is_sans_genocide() -> bool:
	return world_state["sans"].get("lv", 1) > 1 or world_state["sans"].get("kills", 0) > 0

func get_human_save_heal_cap() -> int:
	var h = world_state["human"]
	var max_hp = h.get("hp_max", 20)
	# If human is pacifist, no siphon penalty applies (determination intact)
	if is_human_pacifist():
		return max_hp
	# If both are killing, Sans siphons determination:
	var s_lv = world_state["sans"].get("lv", 1)
	if s_lv > 1:
		var penalty = (s_lv - 1) * 2
		return max(10, max_hp - penalty)
	return max_hp

# Marks a monster as dust for BOTH players. EXP and the kill counter are awarded
# by the battle itself (battle_core._win_battle), so this only records the death.
func kill_monster(monster_id: String, killer_key: String) -> void:
	_apply_monster_kill(monster_id, killer_key)
	if is_multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		sync_monster_killed.rpc(monster_id, killer_key)

@rpc("any_peer", "call_remote", "reliable")
func sync_monster_killed(monster_id: String, killer_key: String) -> void:
	_apply_monster_kill(monster_id, killer_key)

func _apply_monster_kill(monster_id: String, killer_key: String) -> void:
	if is_monster_dead(monster_id):
		return
	world_state["monsters"][monster_id] = {"alive": false, "killer": killer_key}
	monster_killed.emit(monster_id, killer_key)
	emit_signal("state_changed")

func is_monster_dead(monster_id: String) -> bool:
	var m = world_state["monsters"].get(monster_id)
	return m != null and not m.get("alive", true)

func open_chest(chest_id: String) -> void:
	if world_state["chests"].has(chest_id):
		world_state["chests"][chest_id]["open"] = true
		emit_signal("state_changed")


# ════════════════════════════════════════
#  SANS STAMINA / STRESS
# ════════════════════════════════════════
func use_stamina(amount: float) -> void:
	var s = world_state["sans"]
	if sans_path == "determination":
		amount *= 1.25                    # Determination: everything costs him more
	s["stamina"] = max(0.0, s["stamina"] - amount)
	s["stress"]  = min(s["stress_max"], s["stress"] + amount * (0.21 if sans_path == "persistence" else 0.3))
	if s["stamina"] <= 0.0:
		s["exhausted"] = true
	emit_signal("state_changed")

func rest_sans(amount: float) -> void:
	var s = world_state["sans"]
	s["stamina"] = min(s["stamina_max"], s["stamina"] + amount)
	if s["stamina"] >= s["stamina_max"]:
		s["exhausted"] = false
	emit_signal("state_changed")

func get_sans_speed_multiplier() -> float:
	var s = world_state.get("sans", {})
	var stam = s.get("stamina", 100.0)
	var exhausted = s.get("exhausted", false)
	if stam <= 0.0:
		return 0.5 # Deep exhaustion: 50% slow down
	elif exhausted:
		return 0.8 # Recovering: 20% slow down until 100% full
	return 1.0
