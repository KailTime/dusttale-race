# pvp_hazard.gd — one attack inside the PvP battle box.
#
# A hazard is built from a plain Dictionary (see PvpAttacks for the format).
# The attacker's screen builds the dictionary, plays it, and sends the very same
# dictionary over the network, so both screens show the identical attack.
#
# Life of a hazard:  [delay] → [telegraph: harmless warning] → [strike: hurts] → [fade]
#
# Kinds:
#   "slash"    — Human. A red blade cuts along `pts` in `draw` seconds, then the
#                whole cut burns for the rest of `dur` and thins out.
#   "stick"    — Human with the stick: swings through one wall (`side`, `down`) in
#                `draw` seconds; seeded sparks (`seed`) fly off and burn for 3–4 s.
#   "bones"    — Sans. `pts` are pairs [a0, b0, a1, b1, ...]; each pair is a bone.
#                All bones slide by `move` over `dur`. `blue` bones only hurt a moving soul.
#   "bonepath" — Sans. Bones sprout across `pts` behind a running head (mouse line).
#   "blaster"  — Sans. A Gaster Blaster flies in, opens its mouth and fires a beam
#                from pts[0] (mouth) to pts[1].
#  Jamal (secret mode):
#   "bottle"   — a cola bottle falls from pts[0] by `move`, smashes at the bottom.
#   "rbullet"  — a Reaper bullet flies from pts[0] by `move`.
#   "reaper"   — Reaper standing at pts[0]; touching him hurts, his bullets do the rest.
#   "car"      — the BMW; Jamal steers it, so its `pos`/`rot` are set from outside.
#   "spear"    — green-soul mode: a projectile flies from pts[0] to pts[1] (the soul);
#                the Human's shield can block it. `shooter` stands outside the box:
#                skeleton → arrow, drowned → trident, warden → sonic blast (`heavy`).
#  ЛучеДжамал (stage 2, luche_round.gd):
#   "knife"    — a thrown knife flies from pts[0] by `move`.
#   "sword"    — a Radiance sword falls from pts[0] by `move`, point first.
#   "laser"    — a beam from `pos` along `rot`; Jamal steers it, `end_now()` stops it.
#   "orb"      — a glowing ball: swells at pts[0], then flies by `move` (the climb, LMB).
#   "beam"     — a white laser straight down at pts[0].x, `move.y` long (the climb, W).
class_name PvpHazard
extends Node2D

const FADE_TIME := 0.25          # afterglow once the strike is over
const RESAMPLE_STEP := 6.0       # px between points of slashes and bone paths
const BLUE := Color("14a9ff")

const BLASTER_FRAMES := [
	preload("res://sprites/player/Sans/battle/sans_blaster_0.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_1.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_2.png"),
	preload("res://sprites/player/Sans/battle/sans_blaster_3.png"),
]
const BLASTER_SCALE := 1.25
const BLASTER_ARRIVE := 0.3      # fly-in time
const BLASTER_CHARGE := 0.18     # mouth opening right before the shot

const BOTTLE_TEX := preload("res://sprites/enemies/jamal/attacks/coke_bottle.png")
const SPLASH_TEX := preload("res://sprites/enemies/jamal/attacks/coke_splash.png")
const CAR_TEX := preload("res://sprites/enemies/jamal/attacks/bmw_car_fixed.png")
const REAPER_TEX := preload("res://sprites/enemies/jamal/attacks/reaper_idle_clean.png")
const RBULLET_TEX := preload("res://sprites/enemies/jamal/attacks/reaper_bullet.png")
const ARROW_TEX := preload("res://sprites/enemies/jamal/attacks/mc_arrow.png")
const TRIDENT_TEX := preload("res://sprites/enemies/jamal/attacks/mc_trident.png")
const SONIC_TEX := preload("res://sprites/enemies/jamal/attacks/mc_sonic_wave.png")
const SKELETON_TEX := preload("res://sprites/enemies/jamal/attacks/mc_skeleton.png")
const DROWNED_TEX := preload("res://sprites/enemies/jamal/attacks/mc_drowned.png")
const WARDEN_STAND_TEX := preload("res://sprites/enemies/jamal/attacks/mc_warden_stand.png")
const WARDEN_BLAST_TEX := preload("res://sprites/enemies/jamal/attacks/mc_warden_blast.png")
const SWORD_TEX := preload("res://sprites/enemies/jamal/attacks/radiance_sword.png")
const BEAM_TEX := preload("res://sprites/enemies/jamal/attacks/luche_beam.png")
const BEAM_FRAME := Vector2(64, 372)       # 7 frames: 0-4 the beam (thin→wide→thin), 5-6 warning lines
const BEAM_WIDTHS := [11.0, 61.0, 59.0, 48.0, 17.0]   # beam width in each frame (px of the picture)
const BEAM_SCALE := 0.8                    # beam frames drawn this wide
const JAMAL_KINDS := ["bottle", "rbullet", "reaper", "car", "spear", "knife", "sword", "laser", "orb", "beam"]
const KNIFE_LENGTH := 22.0
const SWORD_LENGTH := 56.0
const LASER_REACH := 1200.0
# Green soul shooters, standing just outside the box (heights on screen).
const SHOOTER_HEIGHT := {"skeleton": 46.0, "drowned": 56.0, "warden": 66.0}
const SONIC_SIZE := 30.0
const BOTTLE_HEIGHT := 30.0      # on-screen sizes of the (large) source pictures
const RBULLET_LENGTH := 18.0
const REAPER_HEIGHT := 64.0
const REAPER_BODY_RADIUS := 16.0
const CAR_LENGTH := 72.0
const CAR_WIDTH := 34.0
const ARROW_LENGTH := 30.0
const TRIDENT_LENGTH := 42.0

const BONE_PATH_SPACING := 12.0  # px between bones of a bone path
const BONE_PATH_TRAIL := 0.5     # part of a bone path standing at once (min 60px)

var kind: String = "bones"
var points := PackedVector2Array()
var width: float = 10.0
var delay: float = 0.0
var telegraph: float = 0.5
var duration: float = 0.3
var draw_time: float = 0.08
var move := Vector2.ZERO
var damage: int = 1
var tick := false                # Sans: short invulnerability after a hit, so hits stream as 1s
var ifr := -1.0                  # ЛучеДжамал: invulnerability after this hits (-1 = the round's default)
var color := Color.WHITE
var blue := false
var hid := ""                    # id, for hazards the network refers to later (car, spears)
var pos := Vector2.ZERO          # car: steered from outside
var rot := 0.0                   # car: heading (radians, 0 = driving right)
var heavy := false               # spear: the Warden's shield-breaking blast
var proj := "arrow"              # spear: "arrow" | "trident" | "sonic"
var shooter := ""                # spear: "skeleton" | "drowned" | "warden" (who throws it)
var blocked := false             # spear: stopped by the shield
var _blocked_t := 0.0
var _blocked_at := Vector2.ZERO

var t: float = 0.0
var _strike_pending := true      # read once by the round (screen shake, sound)
var _arc := PackedFloat32Array() # cumulative length at each point
var _total: float = 0.0
var _sparks: Array = []          # slash sparks: [pos, vel, life, max_life]
# stick (PvpAttacks.build_stick)
var side := 1.0                  # 1 = swings in from the left wall, -1 = from the right
var swing_down := true           # top → bottom (else bottom → top)
var box_size := Vector2(340, 200)
var spark_damage := 1
var _embers: Array = []          # its sparks: [born (s after the strike), start, velocity, life, phase]
var _hit_damage := 0             # what the last hit_test() hit with (stick or spark)


func setup(data: Dictionary) -> void:
	kind = data.get("kind", "bones")
	points = data.get("pts", PackedVector2Array())
	width = data.get("w", 10.0)
	delay = data.get("delay", 0.0)
	telegraph = data.get("tele", 0.5)
	duration = maxf(0.05, data.get("dur", 0.3))
	draw_time = maxf(0.01, data.get("draw", 0.08))
	move = data.get("move", Vector2.ZERO)
	damage = data.get("dmg", 1)
	tick = data.get("tick", false)
	ifr = data.get("ifr", -1.0)
	blue = data.get("blue", false)
	color = BLUE if blue else data.get("col", Color.WHITE)
	hid = data.get("id", "")
	rot = data.get("rot", 0.0)
	heavy = data.get("heavy", false)
	proj = data.get("proj", "arrow")
	shooter = data.get("shooter", "")
	if kind in JAMAL_KINDS:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # big pictures drawn small
		if not points.is_empty():
			pos = points[0]
	if kind == "slash" or kind == "bonepath":
		# Same maths on both screens, so the network only carries the raw line.
		points = _resample(_smooth(points), RESAMPLE_STEP)
	_hit_damage = damage
	if kind == "stick":
		side = data.get("side", 1.0)
		swing_down = data.get("down", true)
		box_size = data.get("box", box_size)
		spark_damage = data.get("sdmg", 1)
		_plan_embers(data.get("seed", 0))
	_measure()


# Bones get cut by the box edges like in the original; blasters, slashes,
# Jamal's car and the green-soul shooters are allowed to reach outside it.
func needs_clip() -> bool:
	return kind in ["bones", "bonepath", "bottle", "rbullet", "reaper", "sword"]


# Laser: Jamal let go of the mouse — the beam fades out now.
func end_now() -> void:
	if t < strike_start():
		telegraph = maxf(0.0, t - delay)
	duration = maxf(0.05, t - strike_start())


func _process(delta: float) -> void:
	var was_striking := t >= strike_start()
	t += delta
	if kind == "slash" and not was_striking and t >= strike_start():
		_spawn_sparks()
	for s in _sparks:
		s[0] += s[1] * delta
		s[1] *= 0.86
		s[2] -= delta
	queue_redraw()


func strike_start() -> float:
	return delay + telegraph


func is_striking() -> bool:
	return t >= strike_start() and t < strike_start() + duration


func is_done() -> bool:
	if blocked:
		return t >= _blocked_t + FADE_TIME
	return t >= strike_start() + duration + FADE_TIME


# Where a falling / flying thing (bottle, Reaper bullet) is right now.
func mover_pos() -> Vector2:
	return points[0] + move * _progress()


# Where a spear is right now (it waits at its start during the warning).
func spear_pos() -> Vector2:
	if blocked:
		return _blocked_at
	return points[0].lerp(points[1], _progress())


# Direction a spear comes FROM, seen from the soul (e.g. UP for one falling from above).
func spear_from() -> Vector2:
	return (points[0] - points[1]).normalized()


# The shield stopped it: freeze where it is and fade out.
func block() -> void:
	if blocked:
		return
	_blocked_at = spear_pos()
	blocked = true
	_blocked_t = t


# True once, on the first frame the strike is live (for shake and sound).
func take_strike() -> bool:
	if _strike_pending and t >= strike_start():
		_strike_pending = false
		return true
	return false


func _progress() -> float:
	return clampf((t - strike_start()) / duration, 0.0, 1.0)


# Damage of the thing the last true hit_test() touched (a stick hits harder than its sparks).
func hit_damage() -> int:
	return _hit_damage


# True if a soul at point p with radius r is touching the hot part right now.
# `moving` matters only for blue bones: standing still makes them harmless.
func hit_test(p: Vector2, r: float, moving := true) -> bool:
	if not is_striking():
		return false
	if blue and not moving:
		return false
	match kind:
		"slash":
			var head := _slash_head()
			var life := _slash_life()
			for i in range(1, points.size()):
				if _arc[i - 1] >= head:
					break
				var s := (_arc[i - 1] + _arc[i]) * 0.5 / maxf(1.0, _total)
				if _dist_to_seg(p, points[i - 1], points[i]) <= _taper(s) * width * 0.5 * life + r:
					return true
		"stick":
			var u := t - strike_start()
			if u <= draw_time:
				var piv := _stick_pivot()
				if _dist_to_seg(p, piv, _stick_tip(_stick_k())) <= width * 0.5 + r:
					_hit_damage = damage
					return true
			for e in _embers:
				var s: float = u - e[0]
				if s >= 0.0 and s < e[3] * 0.92 and p.distance_to(_ember_pos(e, s)) <= _ember_radius(e, s) + r:
					_hit_damage = spark_damage
					return true
		"bones":
			for seg in _pairs(points, move * _progress()):
				if _dist_to_seg(p, seg[0], seg[1]) <= width * 0.5 + r:
					return true
		"bonepath":
			var head := _progress() * _total
			var path := _sub_path(head - _bone_trail(), head)
			for i in range(1, path.size()):
				if _dist_to_seg(p, path[i - 1], path[i]) <= width * 0.5 - 2.0 + r:
					return true
		"blaster":
			if points.size() >= 2:
				return _dist_to_seg(p, points[0], points[1]) <= width * 0.42 * _beam_factor() + r
		"bottle", "rbullet", "knife", "orb":
			return p.distance_to(mover_pos()) <= width * 0.5 + r
		"beam":
			var half: float = BEAM_WIDTHS[_beam_frame()] * BEAM_SCALE * 0.5 * 0.8
			return absf(p.x - points[0].x) <= half + r and p.y >= points[0].y and p.y <= points[0].y + move.y
		"sword":
			# the whole blade above the falling point hurts, not just the tip
			var tip := mover_pos()
			return _dist_to_seg(p, tip, tip - move.normalized() * SWORD_LENGTH * 0.85) <= width * 0.5 + r
		"laser":
			var dir := Vector2.RIGHT.rotated(rot)
			return _dist_to_seg(p, pos, pos + dir * LASER_REACH) <= width * 0.5 * _laser_factor() + r
		"car":
			# The soul against the car's rotated rectangle.
			var local := (p - pos).rotated(-rot)
			return absf(local.x) <= CAR_LENGTH * 0.5 + r - 4.0 and absf(local.y) <= CAR_WIDTH * 0.5 + r - 4.0
		"spear":
			return not blocked and p.distance_to(spear_pos()) <= width * 0.5 + r
		"reaper":
			# Touching Reaper himself hurts too, so the middle is not a safe spot.
			return p.distance_to(pos) <= REAPER_BODY_RADIUS + r
	return false


# ════════════════════════════════════════
#  DRAWING
# ════════════════════════════════════════
func _draw() -> void:
	if t < delay:
		return
	match kind:
		"slash": _draw_slash()
		"stick": _draw_stick()
		"bones": _draw_bones()
		"bonepath": _draw_bonepath()
		"blaster": _draw_blaster()
		"bottle": _draw_bottle()
		"rbullet": _draw_rbullet()
		"reaper": _draw_reaper()
		"car": _draw_car()
		"spear": _draw_spear()
		"knife": _draw_knife()
		"sword": _draw_sword()
		"laser": _draw_laser()
		"orb": _draw_orb()
		"beam": _draw_beam()


func _blink() -> float:
	return 0.45 + 0.35 * absf(sin(t * 18.0))


func _fade() -> float:
	var over := t - (strike_start() + duration)
	return 1.0 if over <= 0.0 else clampf(1.0 - over / FADE_TIME, 0.0, 1.0)


# ── Human slash ──

# Thick in the middle, pointed at both ends.
static func _taper(s: float) -> float:
	return pow(sin(PI * clampf(s, 0.0, 1.0)), 0.6)


func _slash_head() -> float:
	return clampf((t - strike_start()) / draw_time, 0.0, 1.0) * _total


# Width multiplier over the strike: a fat hit that thins out, then vanishes.
func _slash_life() -> float:
	var u := t - strike_start()
	if u < draw_time:
		return 1.15
	var k := clampf((u - draw_time) / maxf(0.01, duration - draw_time), 0.0, 1.0)
	return lerpf(1.0, 0.45, k) * _fade()


func _draw_slash() -> void:
	if t < strike_start():
		# Warning: a ghost of the cut, and a thin flickering line.
		var k := (t - delay) / maxf(0.01, telegraph)
		_draw_taper(_total, width * (0.25 + 0.35 * k), Color(color, 0.10 + 0.15 * k))
		if points.size() >= 2:
			draw_polyline(points, Color(color, _blink()), 1.5)
	else:
		var fade := _fade()
		var u := t - strike_start()
		var head := _slash_head()
		var life := _slash_life()
		if fade > 0.0:
			# Dark-red glow, red blade, hot white-pink core.
			_draw_taper(head, width * life * 1.7, Color(0.55, 0.0, 0.0, 0.45 * fade))
			_draw_taper(head, width * life, Color(color, fade))
			_draw_taper(head, width * life * 0.45, Color(1.0, 0.86, 0.86, fade))
			if u < 0.06:  # impact flash
				_draw_taper(head, width * 1.3, Color(1, 1, 1, 0.8 * (1.0 - u / 0.06)))
			if head < _total:  # the blade tip still cutting
				draw_circle(_point_at(head), width * 0.35, Color.WHITE)
	for s in _sparks:
		if s[2] > 0.0:
			var a: float = s[2] / s[3]
			var col := Color.WHITE.lerp(color, 1.0 - a)
			draw_line(s[0], s[0] - s[1] * 0.035, Color(col, a), 2.0)


# Ribbon along the line up to `upto` px, `full_w` wide at its thickest point.
func _draw_taper(upto: float, full_w: float, col: Color) -> void:
	if full_w <= 0.1 or col.a <= 0.0:
		return
	var cols := PackedColorArray([col, col, col, col])
	for i in range(1, points.size()):
		var l0 := _arc[i - 1]
		if l0 >= upto:
			break
		var a := points[i - 1]
		var b := points[i] if _arc[i] <= upto else _point_at(upto)
		var l1 := minf(_arc[i], upto)
		if a.distance_to(b) < 0.3:
			continue
		var n := (b - a).normalized().orthogonal()
		var ha := maxf(0.4, _taper(l0 / _total) * full_w * 0.5)
		var hb := maxf(0.4, _taper(l1 / _total) * full_w * 0.5)
		draw_primitive(PackedVector2Array([a + n * ha, b + n * hb, b - n * hb, a - n * ha]),
			cols, PackedVector2Array())


func _spawn_sparks() -> void:
	if _total <= 0.0:
		return
	var count := clampi(int(_total / 18.0), 8, 22)
	for i in count:
		var d := randf() * _total
		var p := _point_at(d)
		var tangent := (_point_at(minf(_total, d + 2.0)) - _point_at(maxf(0.0, d - 2.0))).normalized()
		var vel := tangent.orthogonal() * randf_range(-260.0, 260.0) + tangent * randf_range(60.0, 220.0)
		var life := randf_range(0.18, 0.38)
		_sparks.append([p, vel, life, life])


# ── Human stick ──
# The Human stands outside one wall; the stick turns around his hand (the pivot)
# and its end cuts through the edge of the box. Sparks fly off the end and burn out.

func _stick_pivot() -> Vector2:
	var x := -PvpAttacks.STICK_OUT if side > 0.0 else box_size.x + PvpAttacks.STICK_OUT
	return Vector2(x, box_size.y * 0.5)


# Screen angle of the stick at swing progress k (0..1); extra — turned further back (wind-up).
func _stick_angle(k: float, extra := 0.0) -> float:
	var s := deg_to_rad(PvpAttacks.STICK_SWEEP_DEG)
	var th := lerpf(-s, s, k) - extra
	if not swing_down:
		th = -th
	return th if side > 0.0 else PI - th


func _stick_tip(k: float, extra := 0.0) -> Vector2:
	return _stick_pivot() + Vector2.RIGHT.rotated(_stick_angle(k, extra)) * (PvpAttacks.STICK_OUT + PvpAttacks.STICK_REACH)


# Swing progress right now: slow start, fast middle, slow end.
func _stick_k() -> float:
	var u := clampf((t - strike_start()) / draw_time, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


# Seeded, so both screens get the very same sparks.
func _plan_embers(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := rng.randi_range(PvpAttacks.STICK_SPARKS_MIN, PvpAttacks.STICK_SPARKS_MAX)
	var inward := Vector2(side, 0.0)
	var along := Vector2.DOWN if swing_down else Vector2.UP
	var m := PvpAttacks.STICK_SPARK_RADIUS
	for i in n:
		var u := 0.2 + 0.65 * (i + rng.randf_range(0.2, 0.8)) / n   # when along the swing it flies off
		var k := u * u * (3.0 - 2.0 * u)
		var at := _stick_tip(k)
		at = Vector2(clampf(at.x, m, box_size.x - m), clampf(at.y, m, box_size.y - m))
		var vel := inward * rng.randf_range(PvpAttacks.STICK_SPARK_SPEED.x, PvpAttacks.STICK_SPARK_SPEED.y) \
			+ along * rng.randf_range(PvpAttacks.STICK_SPARK_ALONG.x, PvpAttacks.STICK_SPARK_ALONG.y)
		var life := rng.randf_range(PvpAttacks.STICK_SPARK_LIFE_MIN, PvpAttacks.STICK_SPARK_LIFE_MAX)
		_embers.append([u * draw_time, at, vel, life, rng.randf() * TAU])


# Where spark e is s seconds after it flew off: it slows down, then drifts up and
# sways; it bounces off the box walls instead of leaving the box.
func _ember_pos(e: Array, s: float) -> Vector2:
	var drag := PvpAttacks.STICK_SPARK_DRAG
	var p: Vector2 = e[1] + e[2] * (1.0 - exp(-drag * s)) / drag
	p += Vector2(5.0 * sin(2.4 * s + e[4]), -PvpAttacks.STICK_SPARK_RISE * s)
	var m := PvpAttacks.STICK_SPARK_RADIUS
	return Vector2(_fold(p.x, m, box_size.x - m), _fold(p.y, m, box_size.y - m))


# Shrinks as it burns out.
func _ember_radius(e: Array, s: float) -> float:
	return PvpAttacks.STICK_SPARK_RADIUS * sqrt(clampf(1.0 - s / e[3], 0.0, 1.0))


# v folded back into [lo, hi], like a ball bouncing between two walls.
static func _fold(v: float, lo: float, hi: float) -> float:
	var span := hi - lo
	if span <= 0.0:
		return lo
	var x := fposmod(v - lo, 2.0 * span)
	return lo + (x if x <= span else 2.0 * span - x)


func _draw_stick() -> void:
	var piv := _stick_pivot()
	var u := t - strike_start()
	if u < 0.0:
		# Wind-up: the stick is raised behind the start of the swing and blinks;
		# a thin arc shows how far into the box it will reach.
		var k := clampf((t - delay) / maxf(0.01, telegraph), 0.0, 1.0)
		var reach := PvpAttacks.STICK_OUT + PvpAttacks.STICK_REACH
		var a0 := _stick_angle(0.0)
		var a1 := _stick_angle(1.0)
		draw_arc(piv, reach, minf(a0, a1), maxf(a0, a1), 32, Color(color, 0.12 + 0.25 * k * _blink()), 2.0)
		_draw_stick_body(piv, _stick_tip(0.0, 0.45 * k), _blink())
	else:
		var fade := 1.0 if u <= draw_time else clampf(1.0 - (u - draw_time) / 0.3, 0.0, 1.0)
		if fade > 0.0:
			var k := _stick_k()
			if u <= draw_time:
				for j in range(3, 0, -1):   # smear behind the moving stick
					_draw_stick_body(piv, _stick_tip(maxf(0.0, k - j * 0.09)), 0.18 * (4 - j) / 3.0, true)
			_draw_stick_body(piv, _stick_tip(k), fade)
	for e in _embers:
		var s: float = u - e[0]
		if s < 0.0 or s >= e[3]:
			continue
		var p := _ember_pos(e, s)
		var r := _ember_radius(e, s)
		var a := clampf(1.0 - s / e[3], 0.0, 1.0) * (0.8 + 0.2 * sin(t * 30.0 + e[4]))
		if s > 0.04:
			draw_line(_ember_pos(e, s - 0.04), p, Color(1.0, 0.55, 0.15, 0.6 * a), maxf(1.0, r * 0.8))
		draw_circle(p, r * 2.6, Color(1.0, 0.45, 0.05, 0.35 * a))
		draw_circle(p, r * 1.15, Color(1.0, 0.75, 0.2, a))
		draw_circle(p, r * 0.55, Color(1.0, 1.0, 0.85, a))


# A crooked brown stick from the hand (a bit behind the pivot) to the tip.
func _draw_stick_body(piv: Vector2, tip: Vector2, alpha: float, ghost := false) -> void:
	var dir := (tip - piv).normalized()
	var start := piv - dir * 12.0
	var n := dir.orthogonal()
	var mid := start.lerp(tip, 0.55) + n * 3.0 * side   # a slight bend
	var pts := PackedVector2Array([start, mid, tip])
	if ghost:
		draw_polyline(pts, Color(1.0, 0.8, 0.5, alpha), width, true)
		return
	draw_polyline(pts, Color(0.22, 0.12, 0.04, alpha), width + 4.0, true)
	draw_polyline(pts, Color(0.62, 0.4, 0.18, alpha), width, true)
	draw_polyline(PackedVector2Array([start + n * 2.0, mid + n * 2.0, tip + n * 1.5]),
		Color(0.82, 0.6, 0.34, alpha), 2.0, true)
	for f in [0.4, 0.72]:   # knots
		draw_circle(start.lerp(tip, f) - n * 2.5, 2.5, Color(0.35, 0.2, 0.08, alpha))
	draw_circle(tip, width * 0.55, Color(0.62, 0.4, 0.18, alpha))


# ── Sans bones ──

func _draw_bone(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	if a.distance_to(b) < 0.5 or w <= 0.2:
		return
	var n := (b - a).normalized().orthogonal()
	draw_line(a, b, col, w)
	var knob := w * 0.62
	for end in [a, b]:
		draw_circle(end + n * w * 0.42, knob, col)
		draw_circle(end - n * w * 0.42, knob, col)


func _draw_bones() -> void:
	if t < strike_start():
		# Ghost bones just inside the box show where the wall comes in (and its gap).
		var inward := move.normalized() * 18.0
		for seg in _pairs(points, inward):
			_draw_bone(seg[0], seg[1], width, Color(color, 0.25 + 0.3 * _blink()))
		for seg in _pairs(points, move):
			draw_line(seg[0], seg[1], Color(color, 0.10), 2.0)
		return
	var col := Color(color, _fade())
	for seg in _pairs(points, move * _progress()):
		_draw_bone(seg[0], seg[1], width, col)


func _bone_trail() -> float:
	return maxf(60.0, _total * BONE_PATH_TRAIL)


func _draw_bonepath() -> void:
	if t < strike_start():
		var k := (t - delay) / maxf(0.01, telegraph)
		if points.size() >= 2:
			draw_polyline(points, Color(color, 0.08 + 0.12 * k), width)
			draw_polyline(points, Color(color, _blink()), 1.5)
		return
	var head := _progress() * _total
	var trail := _bone_trail()
	var fade := _fade()
	var d := fmod(head, BONE_PATH_SPACING)
	while d <= head:
		var behind := head - d
		if behind <= trail:
			# Bones grow just behind the head and sink back near the tail.
			var g := clampf(behind / 14.0, 0.0, 1.0) * clampf((trail - behind) / 14.0, 0.0, 1.0) * fade
			if g > 0.0:
				var p := _point_at(d)
				var tangent := (_point_at(minf(_total, d + 2.0)) - _point_at(maxf(0.0, d - 2.0))).normalized()
				var n := tangent.orthogonal() * width * 0.5 * g
				_draw_bone(p - n, p + n, 5.0, color)
		d += BONE_PATH_SPACING


# ── Sans Gaster Blaster ──

func _beam_dir() -> Vector2:
	if points.size() < 2:
		return Vector2.RIGHT
	return (points[1] - points[0]).normalized()


# Beam thickness multiplier: snaps open, flickers, shrinks away.
func _beam_factor() -> float:
	var u := t - strike_start()
	if u < 0.0:
		return 0.0
	var grow := clampf(u / 0.05, 0.3, 1.0)
	return grow * (1.0 + 0.06 * sin(t * 70.0)) * _fade()


func _draw_blaster() -> void:
	if points.size() < 2:
		return
	var dir := _beam_dir()
	var lt := t - delay
	var tex: Texture2D = BLASTER_FRAMES[0]
	var rest := points[0] - dir * (tex.get_size().y * BLASTER_SCALE * 0.5 - 6.0)
	var pos := rest
	var rot := dir.angle() - PI / 2.0
	var alpha := 1.0
	var arrive := minf(BLASTER_ARRIVE, telegraph * 0.6)

	if t < strike_start():
		# Fly in with a spin, then open the mouth just before firing.
		var e := _ease_out_back(clampf(lt / arrive, 0.0, 1.0))
		pos = (rest - dir * 90.0).lerp(rest, e)
		rot += (1.0 - e) * PI * 0.8
		var charge := clampf((lt - (telegraph - BLASTER_CHARGE)) / BLASTER_CHARGE, 0.0, 1.0)
		tex = BLASTER_FRAMES[mini(2, int(charge * 3.0))] if charge > 0.0 else BLASTER_FRAMES[0]
		if lt > arrive * 0.5:
			var k := clampf((lt - arrive * 0.5) / maxf(0.01, telegraph - arrive * 0.5), 0.0, 1.0)
			draw_line(points[0], points[1], Color(1, 1, 1, 0.06 + 0.10 * k), width)
			draw_line(points[0], points[1], Color(1, 1, 1, _blink() * 0.8), 1.5)
	else:
		tex = BLASTER_FRAMES[3]
		pos = rest - dir * 8.0 * clampf((t - strike_start()) / 0.08, 0.0, 1.0)  # recoil
		alpha = _fade()
		var bw := width * _beam_factor()
		if bw > 0.2:
			draw_line(points[0], points[1], Color(1, 1, 1, 0.35 * alpha), bw * 1.4)
			draw_line(points[0], points[1], Color(1, 1, 1, alpha), bw)

	draw_set_transform(pos, rot, Vector2(BLASTER_SCALE, BLASTER_SCALE))
	draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ── Jamal ──

# Draws a picture centred at `at`, turned by `angle`, `size_px` long along its longest side.
func _draw_pic(tex: Texture2D, at: Vector2, angle: float, size_px: float, alpha: float, by_height := false) -> void:
	var src := float(tex.get_height() if by_height else maxi(tex.get_width(), tex.get_height()))
	var k := size_px / src
	draw_set_transform(at, angle, Vector2(k, k))
	draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bottle() -> void:
	if t < strike_start():
		# Warning: the column it will fall down, and the bottle shaking at the top.
		var k := (t - delay) / maxf(0.01, telegraph)
		var bottom := points[0] + move
		draw_line(Vector2(points[0].x, 0), Vector2(bottom.x, bottom.y), Color(1, 1, 1, 0.05 + 0.08 * k), width + 6.0)
		draw_line(Vector2(points[0].x, 0), Vector2(bottom.x, bottom.y), Color(1, 1, 1, _blink() * 0.5), 1.0)
		_draw_pic(BOTTLE_TEX, Vector2(points[0].x + sin(t * 40.0) * 2.0, 14.0), 0.0, BOTTLE_HEIGHT * 0.7, 0.4 + 0.5 * k, true)
	elif t < strike_start() + duration:
		_draw_pic(BOTTLE_TEX, mover_pos(), t * 9.0, BOTTLE_HEIGHT, 1.0, true)
	else:
		_draw_pic(SPLASH_TEX, points[0] + move, 0.0, 34.0, _fade())   # smash!


func _draw_rbullet() -> void:
	if t < strike_start():
		draw_circle(points[0], 2.0, Color(1, 1, 1, _blink()))
		return
	if t < strike_start() + duration:
		_draw_pic(RBULLET_TEX, mover_pos(), move.angle(), RBULLET_LENGTH, 1.0)


func _draw_reaper() -> void:
	var a := clampf((t - delay) / maxf(0.01, telegraph), 0.0, 1.0) * _fade()
	# Spins by flipping left/right — "Death Blossom".
	var flip := 1.0 if int(t * 6.0) % 2 == 0 else -1.0
	var k := REAPER_HEIGHT / REAPER_TEX.get_height()
	draw_set_transform(pos, 0.0, Vector2(k * flip, k))
	draw_texture(REAPER_TEX, -REAPER_TEX.get_size() / 2.0, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_car() -> void:
	var a := 1.0
	if t < strike_start():
		a = 0.35 + 0.5 * absf(sin(t * 12.0))   # blinking while it revs up
		var nose := pos + Vector2.RIGHT.rotated(rot) * (CAR_LENGTH * 0.5 + 18.0)
		draw_line(pos, nose, Color(1, 1, 1, _blink() * 0.6), 2.0)
	else:
		a = _fade()
	# The picture faces left; the car drives along `rot`.
	_draw_pic(CAR_TEX, pos, rot + PI, CAR_LENGTH, a)


func _draw_spear() -> void:
	var dir := (points[1] - points[0]).normalized()
	_draw_shooter(dir)
	var tex: Texture2D = ARROW_TEX
	var length := ARROW_LENGTH
	var angle := dir.angle()             # the arrow picture points right
	match proj:
		"trident":
			tex = TRIDENT_TEX
			length = TRIDENT_LENGTH
			angle = dir.angle() - PI / 2.0   # the trident picture points down
		"sonic":
			tex = SONIC_TEX
			length = SONIC_SIZE * (1.0 + 0.25 * sin(t * 30.0))   # throbbing rings
			angle = 0.0
	if t < strike_start():
		var k := (t - delay) / maxf(0.01, telegraph)
		draw_line(points[0], points[0].lerp(points[1], 0.35), Color(1, 1, 1, _blink() * 0.5), 3.0 if heavy else 1.0)
		if proj != "sonic":   # the Warden's wave only appears when he fires
			_draw_pic(tex, points[0], angle, length, 0.3 + 0.6 * k)
	elif blocked:
		_draw_pic(tex, _blocked_at - dir * 6.0 * (t - _blocked_t) / FADE_TIME, angle, length,
			1.0 - (t - _blocked_t) / FADE_TIME)
	elif t < strike_start() + duration:
		_draw_pic(tex, spear_pos(), angle, length, 1.0)


# The mob throwing it, just outside the box: skeletons on the sides, drowned
# above/below, the Warden for the final blast. All the pictures face right.
func _draw_shooter(dir: Vector2) -> void:
	if shooter == "":
		return
	var a := clampf((t - delay) / 0.15, 0.0, 1.0)          # pops in
	var gone := t - (strike_start() + 0.25)
	if gone > 0.0:
		a *= clampf(1.0 - gone / 0.3, 0.0, 1.0)             # leaves after throwing
	if a <= 0.0:
		return
	var from := -dir
	var at := points[0] + from * 14.0
	var tex: Texture2D = SKELETON_TEX
	match shooter:
		"drowned": tex = DROWNED_TEX
		"warden": tex = WARDEN_BLAST_TEX if (absf(from.x) > 0.5 and t >= strike_start() - 0.3) else WARDEN_STAND_TEX
	var k: float = SHOOTER_HEIGHT[shooter] / tex.get_height()
	var flip := -1.0 if from.x > 0.5 else 1.0              # on the right side: face left
	# A dark plate behind the white line art, so the mob reads over anything
	# (the opponent's picture above the box, the HP bar below it).
	var half := tex.get_size() * k * 0.5 + Vector2(4, 4)
	draw_rect(Rect2(at - half, half * 2.0), Color(0, 0, 0, 0.85 * a))
	draw_rect(Rect2(at - half, half * 2.0), Color(1, 1, 1, 0.35 * a), false, 1.0)
	draw_set_transform(at, 0.0, Vector2(k * flip, k))
	draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ── ЛучеДжамал ──

func _draw_knife() -> void:
	var dir := move.normalized()
	if t < strike_start():
		# where it will fly: a thin flickering line
		draw_line(points[0], points[0] + move, Color(1, 1, 1, _blink() * 0.35), 1.0)
		_draw_knife_at(points[0], dir, 0.4 + 0.5 * (t - delay) / maxf(0.01, telegraph))
	elif t < strike_start() + duration:
		_draw_knife_at(mover_pos(), dir, 1.0)


# A small kitchen knife pointing along `dir`: silver blade, dark handle.
func _draw_knife_at(at: Vector2, dir: Vector2, alpha: float) -> void:
	var n := dir.orthogonal()
	var tip := at + dir * KNIFE_LENGTH * 0.5
	var guard := at - dir * KNIFE_LENGTH * 0.05
	var back := at - dir * KNIFE_LENGTH * 0.5
	draw_colored_polygon(PackedVector2Array([tip, guard + n * 3.5, guard - n * 2.0]), Color(0.92, 0.94, 1.0, alpha))
	draw_line(guard + n * 4.0, guard - n * 3.0, Color(0.6, 0.6, 0.65, alpha), 2.0)
	draw_line(guard, back, Color(0.35, 0.2, 0.12, alpha), 4.0)


func _draw_sword() -> void:
	var dir := move.normalized()
	var angle := dir.angle() - PI / 2.0   # the picture points down
	if t < strike_start():
		var k := (t - delay) / maxf(0.01, telegraph)
		var bottom := points[0] + move
		draw_line(Vector2(points[0].x, 0), bottom, Color(1, 0.95, 0.7, 0.05 + 0.1 * k), width + 4.0)
		draw_line(Vector2(points[0].x, 0), bottom, Color(1, 1, 1, _blink() * 0.5), 1.0)
		_draw_pic(SWORD_TEX, Vector2(points[0].x, 12.0 + 6.0 * k), angle, SWORD_LENGTH * 0.6, 0.3 + 0.6 * k, true)
	elif t < strike_start() + duration:
		_draw_pic(SWORD_TEX, mover_pos() - dir * SWORD_LENGTH * 0.5, angle, SWORD_LENGTH, 1.0, true)
	else:
		_draw_pic(SWORD_TEX, points[0] + move - dir * SWORD_LENGTH * 0.5, angle, SWORD_LENGTH, _fade(), true)


# Beam thickness over time: thin warning → fat beam that flickers → gone.
func _laser_factor() -> float:
	var u := t - strike_start()
	if u < 0.0:
		return 0.0
	return clampf(u / 0.06, 0.3, 1.0) * (1.0 + 0.08 * sin(t * 60.0)) * _fade()


func _draw_laser() -> void:
	var dir := Vector2.RIGHT.rotated(rot)
	var end := pos + dir * LASER_REACH
	if t < strike_start():
		draw_line(pos, end, Color(1.0, 0.85, 0.3, 0.08), width)
		draw_line(pos, end, Color(1.0, 0.9, 0.5, _blink()), 1.5)
		return
	var w := width * _laser_factor()
	if w <= 0.2:
		return
	draw_line(pos, end, Color(1.0, 0.75, 0.2, 0.35), w * 1.8)
	draw_line(pos, end, Color(1.0, 0.92, 0.55), w)
	draw_line(pos, end, Color(1, 1, 1), w * 0.4)
	draw_circle(pos, w * 0.9, Color(1, 1, 0.85))


func _draw_orb() -> void:
	if t < strike_start():
		# swelling where it appears
		var k := clampf((t - delay) / maxf(0.01, telegraph), 0.0, 1.0)
		draw_circle(points[0], width * 0.5 * k, Color(1, 1, 0.85, 0.5 + 0.4 * k))
		draw_arc(points[0], width * (1.4 - 0.6 * k), 0.0, TAU, 24, Color(1, 0.9, 0.3, _blink()), 1.5)
	elif t < strike_start() + duration:
		var at := mover_pos()
		draw_circle(at, width * 0.75, Color(1, 0.85, 0.2, 0.3))
		draw_circle(at, width * 0.5, Color(1, 1, 0.8))
		draw_circle(at, width * 0.25, Color.WHITE)


# Which beam frame is showing now (warning frames are 5 and 6).
func _beam_frame() -> int:
	if t < strike_start():
		return 5 if int(t * 16.0) % 2 == 0 else 6
	return clampi(int(_progress() * 5.0), 0, 4)


func _draw_beam() -> void:
	var f := _beam_frame()
	var w := BEAM_FRAME.x * BEAM_SCALE
	var a := 0.7 if t < strike_start() else _fade()
	draw_texture_rect_region(BEAM_TEX, Rect2(points[0].x - w * 0.5, points[0].y, w, move.y),
		Rect2(f * BEAM_FRAME.x, 0, BEAM_FRAME.x, BEAM_FRAME.y), Color(1, 1, 1, a))


static func _ease_out_back(x: float) -> float:
	const C1 := 1.70158
	const C3 := C1 + 1.0
	return 1.0 + C3 * pow(x - 1.0, 3.0) + C1 * pow(x - 1.0, 2.0)


# ════════════════════════════════════════
#  GEOMETRY
# ════════════════════════════════════════
static func _dist_to_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _pairs(pts: PackedVector2Array, offset: Vector2) -> Array:
	var out := []
	for i in range(0, pts.size() - 1, 2):
		out.append([pts[i] + offset, pts[i + 1] + offset])
	return out


# One round of corner cutting (Chaikin): softens a hand-drawn line, keeps its ends.
static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(pts.size() - 1):
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out


# Evenly spaced points along the line.
static func _resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	if pts.size() < 2:
		return pts
	var out := PackedVector2Array([pts[0]])
	var carry := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := a.distance_to(pts[i])
		var d := step - carry
		while d <= seg:
			out.append(a.lerp(pts[i], d / seg))
			d += step
		carry = seg - (d - step)
	if out[out.size() - 1].distance_to(pts[pts.size() - 1]) > 0.5:
		out.append(pts[pts.size() - 1])
	return out


func _measure() -> void:
	_arc.resize(points.size())
	_total = 0.0
	for i in points.size():
		if i > 0:
			_total += points[i].distance_to(points[i - 1])
		_arc[i] = _total


# Part of the polyline between two distances measured along it.
func _sub_path(from_len: float, to_len: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	from_len = clampf(from_len, 0.0, _total)
	to_len = clampf(to_len, 0.0, _total)
	if points.size() < 2 or to_len <= from_len:
		return out
	out.append(_point_at(from_len))
	for i in points.size():
		if _arc[i] > from_len and _arc[i] < to_len:
			out.append(points[i])
	out.append(_point_at(to_len))
	return out


func _point_at(dist: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	for i in range(1, points.size()):
		if _arc[i] >= dist:
			var seg_len := _arc[i] - _arc[i - 1]
			var k := 0.0 if seg_len <= 0.0 else (dist - _arc[i - 1]) / seg_len
			return points[i - 1].lerp(points[i], k)
	return points[points.size() - 1]
