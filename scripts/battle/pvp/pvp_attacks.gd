# pvp_attacks.gd — the attack list for the PvP battle. TUNE ATTACKS HERE.
#
# Each attack turns the attacker's input (aim point, the soul they see, a drawn
# line) into one or more hazard dictionaries. A hazard dictionary:
#   kind   "slash"    — Human blade along the polyline `pts`
#          "stick"    — Human stick swing through one wall, with sparks (see build_stick)
#          "bones"    — Sans bones: `pts` are pairs [a0, b0, a1, b1, ...] sliding by `move`
#          "bonepath" — Sans bones sprouting along the polyline `pts`
#          "blaster"  — Sans Gaster Blaster: beam from pts[0] (mouth) to pts[1]
#   pts    PackedVector2Array in box coordinates (0,0 = top-left inside the box)
#   w      thickness in px (slash: widest point; bones: shaft; bonepath: bone length; blaster: beam)
#   delay  seconds before the warning appears (for chained hits)
#   tele   seconds of harmless warning (also hides network lag)
#   dur    seconds the strike lasts / travels
#   draw   (slash) seconds the blade takes to cross its line
#   move   (bones) total offset over `dur`
#   blue   (bones) true = only hurts a soul that is moving
#   dmg    damage to a Human soul (Sans ignores it: any hit costs a MISS)
#   tick   true = short invulnerability after a hit (Sans's 1-damage streams)
#   col    colour
# Only plain values go in, so the dictionary can be sent over the network as is.
# How each kind looks is in pvp_hazard.gd.
class_name PvpAttacks
extends RefCounted

const HUMAN_COLOR := Color("ff1e1e")
const SANS_COLOR := Color("ffffff")

# Slot → [name, energy cost]. Slots are the keys Q W E R; "DRAW" is the mouse line.
const HUMAN_SLOTS := {
	"Q": ["Разрез →", 20.0],
	"W": ["Разрез ↓", 20.0],
	"E": ["Наискось ↗", 25.0],
	"R": ["Крест ✕", 40.0],
	"DRAW": ["Росчерк", 0.0],
}
const SANS_SLOTS := {
	"Q": ["Кости", 20.0],
	"W": ["Синие кости", 20.0],
	"E": ["Бластер", 30.0],
	"R": ["Два бластера", 45.0],
	"DRAW": ["Тропа костей", 0.0],
}

# Mouse line: fixed price plus a price per pixel of length.
const DRAW_BASE_COST := 8.0
const DRAW_COST_PER_PX := {"human": 0.045, "sans": 0.055}
const DRAW_MIN_LENGTH := 24.0

# ── Human slash feel ──
const SLASH_WIDTH := 24.0     # widest point of a key slash
const SLASH_TELE := 0.45      # warning before it lands
const SLASH_DRAW := 0.07      # how fast the blade crosses the box
const SLASH_BURN := 0.16      # how long the finished cut keeps hurting
const SLASH_BEND := 0.07      # how curved key slashes are (part of their length)
const SLASH_OVERSHOOT := 28.0 # px a key slash reaches past the box edges
const CROSS_DELAY := 0.16     # second blade of the cross
# Damage of a cut. Sans ignores it (any hit is a MISS), Jamal (30 HP) takes it.
const SLASH_DAMAGE := 4
const DRAWN_SLASH_DAMAGE := 3


# The Human cuts harder with every LV: +1 per level (LV 8 in the Jamal fight: 11 a cut).
static func human_bonus(lv: int) -> int:
	return maxi(0, lv - 1)

# ── Human: the STICK swings, A / D (on top of the cuts Q W E R and the mouse line) ──
# The Human, standing outside that wall, swings the stick down (or up) through
# the edge of the box. The stick reaches only a bit inside; 3–4 sparks fly off it,
# drift slowly and burn out after 3–4 s. Stick and sparks both hurt.
const STICK_SLOTS := {
	"A": ["Взмах слева", 22.0],
	"D": ["Взмах справа", 22.0],
}
const STICK_TELE := 0.35          # the wind-up: the raised stick blinks behind the wall
const STICK_SWING := 0.22         # the swing itself
const STICK_OUT := 36.0           # the pivot (the Human's hand) is this far outside the wall
const STICK_REACH := 95.0         # how far the stick reaches into the box
const STICK_SWEEP_DEG := 72.0     # the swing goes from -this to +this (0 = straight into the box)
const STICK_WIDTH := 9.0
const STICK_DAMAGE := 3
const STICK_SPARKS_MIN := 3
const STICK_SPARKS_MAX := 4
const STICK_SPARK_DAMAGE := 2
const STICK_SPARK_RADIUS := 5.0
const STICK_SPARK_LIFE_MIN := 3.0 # seconds until a spark burns out
const STICK_SPARK_LIFE_MAX := 4.0
const STICK_SPARK_SPEED := Vector2(60.0, 140.0)  # into the box: min, max
const STICK_SPARK_ALONG := Vector2(40.0, 130.0)  # along the swing: min, max
const STICK_SPARK_DRAG := 1.5     # how fast they slow down (they fly ~70–100 px, then drift)
const STICK_SPARK_RISE := 8.0     # px/s the embers float up while burning


# The stick swing from slot "A" (left wall) or "D" (right wall).
# seed — the sparks' randomness, the same on both screens; down — swing top → bottom.
static func build_stick(slot: String, box: Vector2, lv: int, seed: int, down: bool) -> Array:
	return [{"kind": "stick", "side": 1.0 if slot == "A" else -1.0, "down": down, "seed": seed,
		"box": box, "w": STICK_WIDTH, "tele": STICK_TELE, "draw": STICK_SWING,
		"dur": STICK_SWING + STICK_SPARK_LIFE_MAX + 0.1,
		"dmg": STICK_DAMAGE + human_bonus(lv), "sdmg": STICK_SPARK_DAMAGE + human_bonus(lv) / 2,
		"col": Color("ff9a2e")}]

# ── Sans ──
const BONE_SHAFT := 8.0
const BONE_GAP := 26.0        # half-height of the hole in a bone gate
const BLASTER_BEAM := 30.0
const BLASTER_OUTSIDE := 16.0 # how far outside the box the blaster's mouth sits
const BLASTER_REACH := 1000.0 # beam length (crosses the whole screen)
# Sans always hits for 1. His hazards are "tick" hazards: after a hit the soul is safe
# only for a moment (PvpRound.TICK_IFRAMES), so staying in a beam piles up 1s.
const SANS_HIT := 1


# The Human has the cuts (Q W E R + mouse line) AND the stick (A / D).
static func slots(attacker: String) -> Dictionary:
	if attacker != "human":
		return SANS_SLOTS
	return HUMAN_SLOTS.merged(STICK_SLOTS)


static func is_stick_slot(attacker: String, slot: String) -> bool:
	return attacker == "human" and STICK_SLOTS.has(slot)


static func slot_name(attacker: String, slot: String) -> String:
	return slots(attacker)[slot][0]


static func cost(attacker: String, slot: String) -> float:
	return slots(attacker)[slot][1]


static func drawn_cost(attacker: String, path: PackedVector2Array) -> float:
	return DRAW_BASE_COST + _length(path) * DRAW_COST_PER_PX[attacker]


# aim  — mouse point inside the box; soul — where the attacker sees the soul;
# box  — box size; lv — attacker's LV (not used for now: Sans always hits for 1).
static func build(attacker: String, slot: String, aim: Vector2, soul: Vector2, box: Vector2, lv: int) -> Array:
	return _build_human(slot, aim, box, lv) if attacker == "human" else _build_sans(slot, aim, soul, box, lv)


static func build_drawn(attacker: String, path: PackedVector2Array, lv: int) -> Array:
	var length := _length(path)
	if attacker == "human":
		var draw := clampf(length / 1600.0, 0.06, 0.25)
		return [_slash(path, 18.0, 0.5, draw, DRAWN_SLASH_DAMAGE + human_bonus(lv))]
	return [{"kind": "bonepath", "pts": path, "w": 24.0, "tele": 0.55,
		"dur": clampf(length / 400.0, 0.3, 1.0), "dmg": SANS_HIT, "tick": true, "col": SANS_COLOR}]


# ── Human: heavy red cuts through the aim point ──

static func _build_human(slot: String, aim: Vector2, box: Vector2, lv := 1) -> Array:
	var dmg := SLASH_DAMAGE + human_bonus(lv)
	match slot:
		"Q":
			return [_slash(_bowed(aim, Vector2.RIGHT, box, SLASH_BEND), SLASH_WIDTH, SLASH_TELE, SLASH_DRAW, dmg)]
		"W":
			return [_slash(_bowed(aim, Vector2.DOWN, box, -SLASH_BEND), SLASH_WIDTH, SLASH_TELE, SLASH_DRAW, dmg)]
		"E":
			return [_slash(_bowed(aim, Vector2(1, -1), box, SLASH_BEND), SLASH_WIDTH, SLASH_TELE, SLASH_DRAW, dmg)]
		"R":
			var first := _slash(_bowed(aim, Vector2(1, -1), box, SLASH_BEND), SLASH_WIDTH, SLASH_TELE, SLASH_DRAW, dmg)
			var second := _slash(_bowed(aim, Vector2(-1, -1), box, -SLASH_BEND), SLASH_WIDTH, SLASH_TELE, SLASH_DRAW, dmg)
			second["delay"] = CROSS_DELAY
			return [first, second]
	return []


static func _slash(pts: PackedVector2Array, w: float, tele: float, draw: float, dmg := SLASH_DAMAGE) -> Dictionary:
	return {"kind": "slash", "pts": pts, "w": w, "tele": tele, "draw": draw,
		"dur": draw + SLASH_BURN, "dmg": dmg, "col": HUMAN_COLOR}


# A slightly curved cut through p in direction dir, running past the box edges.
# The curve is shifted so it still passes exactly through p.
static func _bowed(p: Vector2, dir: Vector2, box: Vector2, bend: float) -> PackedVector2Array:
	var line := _across(p, dir, box, SLASH_OVERSHOOT)
	var a := line[0]
	var b := line[1]
	var length := a.distance_to(b)
	var normal := (b - a).normalized().orthogonal()
	var s_aim := clampf((p - a).dot(b - a) / maxf(1.0, length * length), 0.0, 1.0)
	var shift := normal * bend * length * sin(PI * s_aim)
	var out := PackedVector2Array()
	const N := 16
	for i in N + 1:
		var s := float(i) / N
		out.append(a.lerp(b, s) + normal * bend * length * sin(PI * s) - shift)
	return out


# ── Sans: bones and Gaster Blasters; every hit is 1 ──

static func _build_sans(slot: String, aim: Vector2, soul: Vector2, box: Vector2, _lv: int) -> Array:
	match slot:
		"Q":
			# A bone gate slides in from the left; the only way through is the hole at the aim height.
			var gy := clampf(aim.y, BONE_GAP, box.y - BONE_GAP)
			var x := -10.0
			var pts := PackedVector2Array([
				Vector2(x, -12), Vector2(x, gy - BONE_GAP),
				Vector2(x, gy + BONE_GAP), Vector2(x, box.y + 12),
			])
			return [{"kind": "bones", "pts": pts, "move": Vector2(box.x + 20, 0), "w": BONE_SHAFT,
				"tele": 0.5, "dur": 1.2, "dmg": SANS_HIT, "tick": true, "col": SANS_COLOR}]
		"W":
			# A full-height blue bone wall from the side nearer the mouse: stand still to survive.
			var from_left := aim.x < box.x / 2.0
			var x := -10.0 if from_left else box.x + 10.0
			var pts := PackedVector2Array([Vector2(x, -12), Vector2(x, box.y + 12)])
			var step := box.x + 20.0
			return [{"kind": "bones", "pts": pts, "move": Vector2(step if from_left else -step, 0),
				"w": BONE_SHAFT, "blue": true, "tele": 0.5, "dur": 1.1, "dmg": SANS_HIT, "tick": true, "col": SANS_COLOR}]
		"E":
			# One blaster: its beam goes through the aim point toward where the soul is now.
			var dir := soul - aim
			if dir.length() < 4.0:
				dir = Vector2.RIGHT if aim.x < box.x / 2.0 else Vector2.LEFT
			return [_blaster(aim, dir, box, BLASTER_BEAM, 0.7)]
		"R":
			# Two blasters crossing at the aim point: across, then down.
			var side := Vector2.RIGHT if aim.x < box.x / 2.0 else Vector2.LEFT
			var across := _blaster(aim, side, box, BLASTER_BEAM - 4.0, 0.7)
			var down := _blaster(aim, Vector2.DOWN, box, BLASTER_BEAM - 4.0, 0.7)
			down["delay"] = 0.3
			return [across, down]
	return []


# Blaster outside the box behind `through`, firing along `dir`.
static func _blaster(through: Vector2, dir: Vector2, box: Vector2, beam: float, tele: float) -> Dictionary:
	dir = dir.normalized()
	var entry := _across(through, dir, box, 0.0)[0]
	var mouth := entry - dir * BLASTER_OUTSIDE
	return {"kind": "blaster", "pts": PackedVector2Array([mouth, mouth + dir * BLASTER_REACH]),
		"w": beam, "tele": tele, "dur": 0.5, "dmg": SANS_HIT, "tick": true, "col": SANS_COLOR}


# ── geometry ──

# The line through point p in direction dir, cut to the box grown by `pad`.
static func _across(p: Vector2, dir: Vector2, box: Vector2, pad := 12.0) -> PackedVector2Array:
	dir = dir.normalized()
	var t0 := -INF
	var t1 := INF
	for axis in 2:
		if absf(dir[axis]) < 0.0001:
			continue
		var a := (-pad - p[axis]) / dir[axis]
		var b := (box[axis] + pad - p[axis]) / dir[axis]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	return PackedVector2Array([p + dir * t0, p + dir * t1])


static func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total
