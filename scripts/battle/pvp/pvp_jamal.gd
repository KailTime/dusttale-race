# pvp_jamal.gd — Jamal's attack round (secret mode). TUNE JAMAL'S ATTACKS HERE.
#
# Sans throws whatever he likes; Jamal picks ONE attack for the whole round:
#   Q  Бутылки      — bottles fly down by themselves from where the mouse points at the top
#   W  BMW          — the car always drives forward; A / D steer, S brakes. Run the soul over!
#   E  Пузыри       — off for now
#   R  Жнец         — Reaper appears in the middle and shoots all around, no control
#   T  Зелёная душа — the Human's soul is pinned and gets a shield (arrow keys).
#                     A / D: a skeleton on that side shoots an arrow;
#                     W / S: a drowned above / below throws a trident.
#                     At the end the Warden blasts from a random side: if it hits the
#                     shield, the shield breaks and the soul is knocked back (no damage)
#
# PvpRound creates this only on the screen of the player who controls Jamal and
# forwards input / frames to it. Everything Jamal spawns goes through
# round._launch(), so the other screen gets the same hazards over the network.
class_name PvpJamal
extends RefCounted

const MODES := {"Q": "bottles", "W": "car", "E": "", "R": "reaper", "T": "green"}
const NAMES := {"Q": "Бутылки", "W": "BMW", "E": "Пузыри (скоро)", "R": "Жнец", "T": "Зелёная душа"}
const MOUSE_SLOTS := ["Q"]          # attacks aimed with the mouse (marked in the legend)
const AUTO_PICK_AFTER := 4.0       # no choice in time → a random attack

# Q — bottles
const BOTTLE_EVERY := 0.32
const BOTTLE_TELE := 0.35
const BOTTLE_FALL := 0.7
const BOTTLE_DMG := 3
# W — car
const CAR_SPEED := 190.0
const CAR_BRAKE_SPEED := 85.0
const CAR_TURN := 2.8              # radians per second
const CAR_TELE := 0.6
const CAR_DMG := 5
const CAR_SYNC := 1.0 / 30.0
# R — Reaper
const REAPER_START := 0.6
const REAPER_WAVE_EVERY := 0.22
const REAPER_BULLETS := 3          # per wave, spread evenly
const REAPER_SPIN := 0.33          # radians the pattern turns each wave
const REAPER_BULLET_SPEED := 170.0
const REAPER_DMG := 2
# T — green soul
const SPEAR_EVERY := 0.35
const SPEAR_TELE := 0.3
const SPEAR_TRAVEL := 0.8
const SPEAR_DMG := 3
const WARDEN_AT := 1.6             # seconds left in the round when the Warden comes
const WARDEN_TELE := 1.0           # he stands there charging up
const WARDEN_TRAVEL := 0.5
const WARDEN_DMG := 6              # only if the shield is NOT facing him

# Which key calls whom, from which side.
const SIDES := {KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT}
const SHOOTERS := {KEY_W: "drowned", KEY_S: "drowned", KEY_A: "skeleton", KEY_D: "skeleton"}
const PROJECTILES := {"drowned": "trident", "skeleton": "arrow", "warden": "sonic"}

var round: PvpRound
var mode := ""
var choose_time := 0.0
var _timer := 0.0
var _elapsed := 0.0
# car
var car: PvpHazard
var car_pos := Vector2.ZERO
var car_rot := 0.0
var car_speed := CAR_SPEED
var _car_sync := 0.0
# reaper
var _reaper_angle := 0.0
# green
var _spear_cd := 0.0
var _spear_n := 0
var _warden_sent := false


func _init(r: PvpRound) -> void:
	round = r


func chosen() -> bool:
	return mode != ""


# Q/W/E/R/T at the start of the round. Returns true if the key was used.
func choose(slot: String) -> bool:
	if chosen() or not MODES.has(slot) or MODES[slot] == "":
		return false
	mode = MODES[slot]
	var size := round.box.size
	match mode:
		"car":
			car_pos = Vector2(44.0, clampf(round.aim_point().y, 30.0, size.y - 30.0))
			car_rot = 0.0
			car_speed = CAR_SPEED
			car = round._launch({"kind": "car", "id": "car", "pts": PackedVector2Array([car_pos]),
				"rot": car_rot, "tele": CAR_TELE, "dur": PvpRound.ROUND_TIME, "w": 0.0, "dmg": CAR_DMG})
			round.flash_keys(["A", "S", "D"])   # reminder of the controls, only on Jamal's screen
		"reaper":
			round._launch({"kind": "reaper", "pts": PackedVector2Array([size / 2.0]), "tele": 0.4,
				"dur": PvpRound.ROUND_TIME - 0.4, "dmg": REAPER_DMG})  # touching him hurts too
			_timer = REAPER_START
		"green":
			round._launch({"kind": "mode", "mode": "green"})
	return true


func auto_pick() -> void:
	var slots := ["Q", "W", "R", "T"]
	choose(slots[randi() % slots.size()])


func key_pressed(key: Key) -> void:
	if mode == "green" and SIDES.has(key) and _spear_cd <= 0.0 and round.time_left > WARDEN_AT:
		_spear(SIDES[key], SHOOTERS[key])
		_spear_cd = SPEAR_EVERY


func process(delta: float) -> void:
	_elapsed += delta
	_spear_cd = maxf(0.0, _spear_cd - delta)
	if round.time_left <= 0.0:
		return
	match mode:
		"bottles":
			_timer -= delta
			if _timer <= 0.0:
				_timer = BOTTLE_EVERY
				var x := clampf(round.aim_point().x, 10.0, round.box.size.x - 10.0)
				round._launch({"kind": "bottle", "pts": PackedVector2Array([Vector2(x, -24.0)]),
					"move": Vector2(0.0, round.box.size.y + 18.0), "w": 16.0,
					"tele": BOTTLE_TELE, "dur": BOTTLE_FALL, "dmg": BOTTLE_DMG})
		"car":
			_drive(delta)
		"reaper":
			_timer -= delta
			if _timer <= 0.0:
				_timer = REAPER_WAVE_EVERY
				_reaper_wave()
		"green":
			if not _warden_sent and round.time_left <= WARDEN_AT:
				_warden_sent = true
				var sides := SIDES.values()
				_spear(sides[randi() % sides.size()], "warden")


# ── W: the car ──
func _drive(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	if car.t >= car.strike_start():
		if Input.is_physical_key_pressed(KEY_A):
			car_rot -= CAR_TURN * delta
		if Input.is_physical_key_pressed(KEY_D):
			car_rot += CAR_TURN * delta
		var target := CAR_BRAKE_SPEED if Input.is_physical_key_pressed(KEY_S) else CAR_SPEED
		car_speed = move_toward(car_speed, target, 400.0 * delta)
		car_pos += Vector2.RIGHT.rotated(car_rot) * car_speed * delta
		# Off one side of the box → back in from the opposite side.
		var size := round.box.size
		var m := PvpHazard.CAR_LENGTH * 0.6
		if car_pos.x > size.x + m: car_pos.x = -m
		elif car_pos.x < -m: car_pos.x = size.x + m
		if car_pos.y > size.y + m: car_pos.y = -m
		elif car_pos.y < -m: car_pos.y = size.y + m
	car.pos = car_pos
	car.rot = car_rot
	if round.networked:
		_car_sync -= delta
		if _car_sync <= 0.0:
			_car_sync = CAR_SYNC
			GameManager.send_pvp_object("car", car_pos, car_rot)


# ── R: Reaper's bullets fly out of the middle in a turning pattern ──
func _reaper_wave() -> void:
	var center := round.box.size / 2.0
	for i in REAPER_BULLETS:
		var dir := Vector2.RIGHT.rotated(_reaper_angle + TAU * i / REAPER_BULLETS)
		var travel := round.box.size.length()
		round._launch({"kind": "rbullet", "pts": PackedVector2Array([center + dir * 22.0]),
			"move": dir * travel, "w": 9.0, "tele": 0.12,
			"dur": travel / REAPER_BULLET_SPEED, "dmg": REAPER_DMG})
	_reaper_angle += REAPER_SPIN


# ── T: skeletons / drowned (and the Warden at the end) shoot at the pinned soul ──
func _spear(from_side: Vector2, who: String) -> void:
	var heavy := who == "warden"
	var center := round.box.size / 2.0
	var reach := (round.box.size.y if from_side.y != 0.0 else round.box.size.x) / 2.0 + 34.0
	_spear_n += 1
	round._launch({"kind": "spear", "id": "spear%d" % _spear_n, "heavy": heavy,
		"shooter": who, "proj": PROJECTILES[who],
		"pts": PackedVector2Array([center + from_side * reach, center]),
		"w": 16.0 if heavy else 7.0,
		"tele": WARDEN_TELE if heavy else SPEAR_TELE,
		"dur": WARDEN_TRAVEL if heavy else SPEAR_TRAVEL,
		"dmg": WARDEN_DMG if heavy else SPEAR_DMG})


func legend() -> String:
	if not chosen():
		var lines := ["Выбери атаку на весь раунд:"]
		for slot in ["Q", "W", "E", "R", "T"]:
			lines.append("%s  %s%s" % [slot, NAMES[slot], "  — МЫШЬЮ" if MOUSE_SLOTS.has(slot) else ""])
		lines.append("(через %d с — случайная)" % ceili(maxf(0.0, AUTO_PICK_AFTER - choose_time)))
		return "\n".join(lines)
	match mode:
		"bottles": return "БУТЫЛКИ\nВеди МЫШЬЮ — куда кидать сверху.\nБутылки летят сами."
		"car": return "BMW\nA / D — руль, S — тормоз.\nСбей душу!"
		"reaper": return "ЖНЕЦ\nСтреляет сам. Смотри."
		"green": return "ЗЕЛЁНАЯ ДУША\nA / D — скелеты: стрелы с боков.\nW / S — утопленники: трезубцы.\nВ конце — Варден ломает щит."
	return ""
