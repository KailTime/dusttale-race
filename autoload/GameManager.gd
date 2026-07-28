# GameManager.gd — Autoload singleton
extends Node

enum PlayerType { HUMAN, SANS }
var controlled_player: PlayerType = PlayerType.HUMAN

# ── Item database ──
# All items defined here. Referenced by id string everywhere.
const ITEMS: Dictionary = {
	"stick": {
		"name":        "Stick",
		"type":        "weapon",       # weapon / armor / consumable
		"description": "A wooden stick.\nAT 0 (3)\nKind of flimsy.",
		"at_bonus":    3,
		"df_bonus":    0,
		"hp_restore":  0,
		"droppable":   true,
	},
	"bandage": {
		"name":        "Bandage",
		"type":        "armor",
		"description": "A plain bandage.\nDF 0 (0)\nWorn with care.",
		"at_bonus":    0,
		"df_bonus":    0,
		"hp_restore":  0,
		"droppable":   true,
	},
	"heal_small": {
		"name":        "Butterscotch Pie",
		"type":        "consumable",
		"description": "Toriel's pie.\nRestores 20 HP.",
		"at_bonus":    0,
		"df_bonus":    0,
		"hp_restore":  20,
		"droppable":   true,
	},
}

# ── World state ──
var world_state: Dictionary = {
	"human": {
		"room":       "Room_01",
		"pos":        Vector2(200, 200),
		"hp":         20,
		"hp_max":     20,
		"lv":         1,
		"exp":        0,
		"exp_next":   10,
		"at":         10,
		"df":         10,
		"weapon":     "stick",    # item id, or "" for none
		"armor":      "bandage",  # item id, or "" for none
		"inventory":  ["stick", "bandage"],  # starting items
		"name":       "Chara",
	},
	"sans": {
		"room":       "Room_02",
		"pos":        Vector2(200, 200),
		"hp":         1,
		"hp_max":     1,
		"lv":         1,
		"exp":        0,
		"exp_next":   10,
		"at":         5,
		"df":         5,
		"weapon":     "",
		"armor":      "",
		"inventory":  [],
		"name":       "Sans",
		"stamina":    100.0,
		"stamina_max":100.0,
		"stress":     0.0,
		"stress_max": 100.0,
	},
	"monsters": {},
	"chests":   {},
	"traps":    {},
}

var save_snapshot: Dictionary = {}
var has_save: bool = false

signal state_changed()
signal player_switched()
signal game_saved()
signal game_reset()


# ════════════════════════════════════════
#  SAVE / RESET
# ════════════════════════════════════════
func save_game() -> void:
	save_snapshot = world_state.duplicate(true)
	has_save = true
	emit_signal("game_saved")
	emit_signal("state_changed")
	print("[GameManager] Saved.")

func reset_to_save() -> void:
	if not has_save:
		return
	world_state = save_snapshot.duplicate(true)
	emit_signal("game_reset")
	emit_signal("state_changed")
	print("[GameManager] Reset.")


# ════════════════════════════════════════
#  PLAYER SWITCH
# ════════════════════════════════════════
func switch_controlled_player() -> void:
	controlled_player = PlayerType.SANS if controlled_player == PlayerType.HUMAN else PlayerType.HUMAN
	emit_signal("player_switched")
	emit_signal("state_changed")
	print("[GameManager] Controlling: ", get_controlled_name())

func get_controlled_name() -> String:
	return "Human" if controlled_player == PlayerType.HUMAN else "Sans"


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


# ════════════════════════════════════════
#  INVENTORY
# ════════════════════════════════════════
func add_item(player_key: String, item_id: String) -> void:
	if not ITEMS.has(item_id):
		push_error("[GameManager] Unknown item: " + item_id)
		return
	world_state[player_key]["inventory"].append(item_id)
	emit_signal("state_changed")
	print("[GameManager] %s got: %s" % [player_key, item_id])

func remove_item(player_key: String, item_id: String) -> void:
	var inv: Array = world_state[player_key]["inventory"]
	var idx = inv.find(item_id)
	if idx != -1:
		inv.remove_at(idx)
		emit_signal("state_changed")
		print("[GameManager] %s dropped: %s" % [player_key, item_id])

func use_item(player_key: String, item_id: String) -> void:
	if not ITEMS.has(item_id):
		return
	var item  = ITEMS[item_id]
	var p     = world_state[player_key]

	match item["type"]:
		"consumable":
			p["hp"] = min(p["hp"] + item["hp_restore"], p["hp_max"])
			remove_item(player_key, item_id)
			print("[GameManager] %s used %s (+%d HP)" % [player_key, item["name"], item["hp_restore"]])
		"weapon":
			# Equip — swap with current weapon back to inventory
			if p["weapon"] != "" and p["weapon"] != item_id:
				add_item(player_key, p["weapon"])
			p["weapon"] = item_id
			remove_item(player_key, item_id)
			print("[GameManager] %s equipped weapon: %s" % [player_key, item["name"]])
		"armor":
			if p["armor"] != "" and p["armor"] != item_id:
				add_item(player_key, p["armor"])
			p["armor"] = item_id
			remove_item(player_key, item_id)
			print("[GameManager] %s equipped armor: %s" % [player_key, item["name"]])

	emit_signal("state_changed")

func get_item_data(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})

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
#  EXP / LV
# ════════════════════════════════════════
func add_exp(player_key: String, amount: int) -> void:
	var p = world_state[player_key]
	p["exp"] += amount
	while p["exp"] >= p["exp_next"]:
		p["exp"]      -= p["exp_next"]
		p["lv"]       += 1
		p["exp_next"]  = int(p["exp_next"] * 1.5)
		print("[GameManager] %s → LV%d" % [player_key, p["lv"]])
	emit_signal("state_changed")

func kill_monster(monster_id: String, killer_key: String) -> void:
	if world_state["monsters"].has(monster_id):
		var exp = world_state["monsters"][monster_id].get("exp_reward", 5)
		world_state["monsters"][monster_id]["alive"] = false
		add_exp(killer_key, exp)

func open_chest(chest_id: String) -> void:
	if world_state["chests"].has(chest_id):
		world_state["chests"][chest_id]["open"] = true
		emit_signal("state_changed")


# ════════════════════════════════════════
#  SANS STAMINA / STRESS
# ════════════════════════════════════════
func use_stamina(amount: float) -> void:
	var s = world_state["sans"]
	s["stamina"] = max(0.0, s["stamina"] - amount)
	s["stress"]  = min(s["stress_max"], s["stress"] + amount * 0.3)
	emit_signal("state_changed")

func rest_sans(amount: float) -> void:
	var s = world_state["sans"]
	s["stamina"] = min(s["stamina_max"], s["stamina"] + amount)
	emit_signal("state_changed")
