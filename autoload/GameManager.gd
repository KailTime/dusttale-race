# GameManager.gd — Autoload singleton, lives forever
extends Node

# ──────────────────────────────────────────
#  Player type enum
# ──────────────────────────────────────────
enum PlayerType { HUMAN, SANS }

# Admin panel: which character YOU are controlling locally
var controlled_player: PlayerType = PlayerType.HUMAN

# ──────────────────────────────────────────
#  World state — single source of truth
# ──────────────────────────────────────────
var world_state: Dictionary = {
	"human": {
		"room":    "Room_01",
		"pos":     Vector2(200, 200),
		"hp":      20,
		"hp_max":  20,
		"lv":      1,
		"exp":     0,
		"exp_next": 10,
		"inventory": []
	},
	"sans": {
		"room":    "Room_02",
		"pos":     Vector2(200, 200),
		"hp":      1,
		"hp_max":  1,
		"lv":      1,
		"exp":     0,
		"exp_next": 10,
		"stamina":  100.0,
		"stamina_max": 100.0,
		"stress":   0.0,
		"stress_max": 100.0
	},
	"monsters": {
		# "monster_id": { "alive": true, "room": "Room_01", "hp": 20, "exp_reward": 5 }
	},
	"chests": {
		# "chest_id": { "open": false, "room": "Room_01", "items": ["heal_small"] }
	},
	"traps": {
		# "trap_id": { "room": "Room_01", "pos": Vector2.ZERO, "triggered": false }
	}
}

# Save snapshot — deep copy at save moment
var save_snapshot: Dictionary = {}
var has_save: bool = false

# ──────────────────────────────────────────
#  Signals
# ──────────────────────────────────────────
signal state_changed()          # anything changed → UI updates
signal player_switched()        # admin switched control
signal game_saved()
signal game_reset()


# ──────────────────────────────────────────
#  Save / Reset
# ──────────────────────────────────────────
func save_game() -> void:
	save_snapshot = world_state.duplicate(true)
	has_save = true
	print("[GameManager] Game saved.")
	emit_signal("game_saved")
	emit_signal("state_changed")

func reset_to_save() -> void:
	if not has_save:
		print("[GameManager] No save to reset to.")
		return
	world_state = save_snapshot.duplicate(true)
	print("[GameManager] Reset to save.")
	emit_signal("game_reset")
	emit_signal("state_changed")


# ──────────────────────────────────────────
#  Admin helpers
# ──────────────────────────────────────────
func switch_controlled_player() -> void:
	if controlled_player == PlayerType.HUMAN:
		controlled_player = PlayerType.SANS
	else:
		controlled_player = PlayerType.HUMAN
	emit_signal("player_switched")
	emit_signal("state_changed")
	print("[GameManager] Now controlling: ", get_controlled_name())

func get_controlled_name() -> String:
	return "Human" if controlled_player == PlayerType.HUMAN else "Sans"


# ──────────────────────────────────────────
#  State helpers
# ──────────────────────────────────────────
func get_human() -> Dictionary:
	return world_state["human"]

func get_sans() -> Dictionary:
	return world_state["sans"]

func get_monsters() -> Dictionary:
	return world_state["monsters"]

func get_chests() -> Dictionary:
	return world_state["chests"]

func update_player_pos(player_key: String, pos: Vector2) -> void:
	world_state[player_key]["pos"] = pos

func update_player_room(player_key: String, room: String) -> void:
	world_state[player_key]["room"] = room

# EXP + LV up
func add_exp(player_key: String, amount: int) -> void:
	var p = world_state[player_key]
	p["exp"] += amount
	while p["exp"] >= p["exp_next"]:
		p["exp"] -= p["exp_next"]
		p["lv"] += 1
		p["exp_next"] = int(p["exp_next"] * 1.5)
		print("[GameManager] ", player_key, " leveled up to LV", p["lv"])
	emit_signal("state_changed")

# Kill monster globally
func kill_monster(monster_id: String, killer_key: String) -> void:
	if world_state["monsters"].has(monster_id):
		var exp = world_state["monsters"][monster_id].get("exp_reward", 5)
		world_state["monsters"][monster_id]["alive"] = false
		add_exp(killer_key, exp)
		print("[GameManager] ", killer_key, " killed ", monster_id, " (+", exp, " EXP)")
		emit_signal("state_changed")

# Open chest
func open_chest(chest_id: String) -> void:
	if world_state["chests"].has(chest_id):
		world_state["chests"][chest_id]["open"] = true
		emit_signal("state_changed")

# Sans stamina / stress
func use_stamina(amount: float) -> void:
	var s = world_state["sans"]
	s["stamina"] = max(0.0, s["stamina"] - amount)
	s["stress"]  = min(s["stress_max"], s["stress"] + amount * 0.3)
	emit_signal("state_changed")

func rest_sans(amount: float) -> void:
	var s = world_state["sans"]
	s["stamina"] = min(s["stamina_max"], s["stamina"] + amount)
	emit_signal("state_changed")
