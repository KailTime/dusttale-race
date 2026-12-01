# luche_round.gd — stage 2 of the Jamal fight: ЛУЧЕДЖАМАЛ. TUNE STAGE 2 HERE.
#
# When Jamal "dies" in the normal turn-based fight, he comes back as ЛучеДжамал
# and the fight turns real-time, until someone dies. Two parts:
#
# 1. THE CLIMB (phase "ascent"): no box. The Human's soul is BLUE and jumps up
#    over platforms that keep sliding down (↑ jump, ←/→ move, X dash, C eat).
#    Falling off the bottom hurts and puts you back on a platform.
#    The Jamal player harasses: LMB — a glowing ball from the mouse at the soul,
#    W — white lasers straight down, E — Radiance swords.
#    After ASCENT_TIME the climb is over: the box appears, part 2 starts.
#
# 2. THE SHOOT-OUT (phase "fight"): ЛучеДжамал floats above the box along a figure
#    eight (∞). The soul is YELLOW and fights back:
#      arrows — move;  Z — shoot (tap);  hold Z — charge, let go — a big shot (×10);
#      X — dash (short invulnerability);  C — eat the best food in the bag.
#    The Jamal player attacks all the time, paid from energy that refills:
#      LMB — knife at the mouse;  hold RMB — laser, follows the mouse;
#      Q — bottle rain;  W — BMW (A/D steer, S brake);  E — Radiance swords;
#      R — Reaper;  T — BLUE soul for a few seconds (no shooting, only jumping).
#
# Network: like the normal rounds, the Human's screen decides hits on the soul,
# the Human's shots on Jamal and the end of the climb, and reports them. Jamal's
# screen sends its attacks as hazard dictionaries (pvp_hazard.gd) and steers the
# car / laser live. Platforms and Jamal's path are computed on each screen from
# the clock (platforms from a fixed random seed), so they match.
#
# battle_core.gd creates it (JAMAL MODE, stage 2), shows the box on
# `ascent_finished` and waits for `finished`.
extends Node2D

signal finished(human_won: bool)
signal ascent_finished()

# ── the arena ──
const BOX := Rect2(386, 330, 380, 170)          # the shoot-out
const ASCENT_AREA := Rect2(336, 0, 480, 648)    # the climb: no box, a tall column
const JAMAL_TEX := "res://sprites/enemies/jamal/battle/jamal_radiance.png"
const JAMAL_HEIGHT := 190.0
const JAMAL_CENTER := Vector2(576, 165)
const JAMAL_SWING := Vector2(210, 70)   # half-width / height of the ∞
const JAMAL_LOOP_TIME := 7.0            # seconds for one ∞
const JAMAL_HIT_RADIUS := 52.0          # the Human's shots hit inside this circle
const SOUL_BLUE_TEX := "res://sprites/player/Frisk/simple/soul_human.png"   # 8 frames, 1 = blue
const SOUL_YELLOW_TEX := "res://sprites/player/Frisk/simple/soul_yellow.png" # 8 frames, see below
const YELLOW_NORMAL := 0
const YELLOW_CHARGE := [2, 3, 4]        # the heart lightens while Z is held
const YELLOW_FIRE := [5, 6, 7]          # the halo when a shot goes off
const BIGSHOT_TEX := "res://sprites/enemies/jamal/attacks/luche_bigshot.png" # 8 frames 40×30
const PLATFORM_TEX := "res://sprites/enemies/jamal/attacks/radiance_platform.png"

# ── the climb ──
const ASCENT_TIME := 26.0
const ASCENT_SPEED := 50.0              # px/s the platforms slide down
const ASCENT_GRACE := 1.5               # s before they start moving (look around first)
const START_ROW_Y := 150.0              # the start platform: this far above the bottom
const ASCENT_JUMP := 420.0              # ≈ 88 px high: a bit more than ROW_GAP
const ROW_GAP := 72.0                   # height between rows of platforms
const PLATFORM_W := 92.0
const ROW_STEP_MAX := 120.0             # how far sideways the next platform can be
const PLATFORM_SEED := 9817             # same platforms on both screens
const FALL_DMG := 5
const ORB_COST := 8.0
const ORB_SPEED := 300.0
const ORB_DMG := 4
const BEAM_COST := 25.0
const BEAMS := 3
const BEAM_EVERY := 0.25
const BEAM_DMG := 5
const ASCENT_SWORD_COST := 28.0

# ── the Human ──
const SOUL_SPEED := 160.0
const SOUL_RADIUS := 5.0
const SOUL_MARGIN := 8.0
const HIT_IFRAMES := 0.75
const SHOT_DAMAGE := 2
const BIG_SHOT_DAMAGE := SHOT_DAMAGE * 10
const SHOT_SPEED := 760.0               # he moves fast sideways: aim a little ahead of him
const SHOT_COOLDOWN := 0.15
const CHARGE_TIME := 0.9                # hold Z this long for the big shot
const DASH_SPEED := 560.0
const DASH_TIME := 0.11                 # ≈ 60 px
const DASH_IFRAMES := 0.25
const DASH_COOLDOWN := 0.5
const EAT_COOLDOWN := 1.2
const FOOD_ORDER := ["teriyaki", "kfc", "shafa", "heal_small", "hotdog", "candy", "cola", "ketchup"]

# ── Jamal ──
const ENERGY_MAX := 100.0
const ENERGY_REGEN := 16.0
const KNIFE_COST := 7.0
const KNIFE_COOLDOWN := 0.15
const KNIFE_SPEED := 430.0
const KNIFE_DMG := 4
const LASER_START_COST := 10.0
const LASER_DRAIN := 28.0               # per second while held
const LASER_TELE := 0.35
const LASER_WIDTH := 12.0
const LASER_DMG := 2
const LASER_IFRAMES := 0.12             # a beam keeps hurting while you stand in it
const LASER_SYNC := 1.0 / 30.0
const ATTACKS := {                      # key → [name, cost]  (the shoot-out)
	"Q": ["Бутылки", 22.0], "W": ["BMW", 35.0], "E": ["Мечи Сияния", 28.0],
	"R": ["Жнец", 40.0], "T": ["Синяя душа", 30.0],
}
const BOTTLES := 8
const BOTTLE_EVERY := 0.16
const BOTTLE_DMG := 4
const CAR_TIME := 4.5
const CAR_SPEED := 200.0
const CAR_BRAKE_SPEED := 90.0
const CAR_TURN := 2.8
const CAR_DMG := 7
const SWORDS := 7
const SWORD_EVERY := 0.13
const SWORD_DMG := 5
const REAPER_TIME := 3.2
const REAPER_WAVE_EVERY := 0.24
const REAPER_BULLETS := 4
const REAPER_DMG := 3
const BLUE_TIME := 5.0
const BLUE_COOLDOWN := 10.0             # from the start of one blue soul to the next

# ── setup ──
var control_jamal := true
var control_human := true
var networked := false
var font: Font

# ── state ──
var phase := "ascent"                   # "ascent" → "fight"
var area := ASCENT_AREA                 # the play area right now (hazards use its coordinates)
var clock := 0.0                        # time in the current phase
var hp := 48
var hp_max := 48
var jamal_hp := 260
var jamal_hp_max := 260
var soul_pos := Vector2.ZERO
var remote_soul_pos := Vector2.ZERO
var soul_mode := "blue"                 # "blue" or "yellow"
var blue_left := 0.0
var blue_cd := 0.0
var blue := BlueSoul.new()
var iframes := 0.0
var shot_cd := 0.0
var charge := 0.0
var fire_flash := 0.0                   # >0: the halo frames after a shot
var z_held := false
var x_held := false
var c_held := false
var dash_left := 0.0
var dash_dir := Vector2.UP
var dash_cd := 0.0
var eat_cd := 0.0
var shots: Array = []                   # [screen pos, big, counts]
var energy := ENERGY_MAX
var knife_cd := 0.0
var mouse := Vector2.ZERO               # screen coordinates
var laser: PvpHazard
var _laser_sync := 0.0
var car: PvpHazard
var car_left := 0.0
var car_pos := Vector2.ZERO
var car_rot := 0.0
var car_speed := CAR_SPEED
var _car_sync := 0.0
var _queue: Array = []                  # [time, hazard data] for attacks spread over time
var reaper_left := 0.0
var _reaper_t := 0.0
var _reaper_angle := 0.0
var _n := 0                             # ids for hazards the network refers to
var _sync := 0.0
var _over := false
var _jamal_flash := 0.0
var rows: Array = []                    # the climb: each row is an Array of [centre x, width]

var hazards: Array[PvpHazard] = []
var _by_id := {}
var arena: Control
var fx: Node2D
var overlay: Node2D
var platform_layer: Node2D
var jamal_sprite: Sprite2D
var soul: Sprite2D
var boss_bar: ProgressBar
var climb_bar: ProgressBar
var human_bar: ProgressBar
var human_value: Label
var energy_bar: ProgressBar
var legend: Label
var mouse_hint: MouseHint      # Jamal's screen: what the mouse does in this phase
var food_label: Label
var _tex_blue: Texture2D
var _tex_yellow: Texture2D
var _tex_bigshot: Texture2D
var _tex_platform: Texture2D


func start(cfg: Dictionary) -> void:
	control_jamal = cfg.get("control_jamal", true)
	control_human = cfg.get("control_human", true)
	networked = cfg.get("networked", false)
	font = cfg.get("font")
	hp = cfg.get("hp", hp)
	hp_max = cfg.get("hp_max", hp_max)
	jamal_hp = cfg.get("jamal_hp", jamal_hp)
	jamal_hp_max = jamal_hp
	_build()
	if cfg.get("phase", "ascent") == "fight":
		_begin_fight()
	else:
		_begin_ascent()


# ════════════════════════════════════════
#  FRAME
# ════════════════════════════════════════
func _process(delta: float) -> void:
	if _over:
		return
	clock += delta
	jamal_sprite.position = jamal_pos()

	if phase == "fight" and soul_mode == "blue":
		blue_left -= delta
		if blue_left <= 0.0:
			_set_mode("yellow")
	blue_cd = maxf(0.0, blue_cd - delta)
	fire_flash = maxf(0.0, fire_flash - delta)

	if control_jamal:
		_jamal_frame(delta)
	if control_human:
		_human_frame(delta)
		if networked:
			_sync -= delta
			if _sync <= 0.0:
				_sync = PvpRound.SOUL_SYNC_INTERVAL
				GameManager.send_pvp_soul_position(soul_pos)
	else:
		soul_pos = soul_pos.lerp(remote_soul_pos, minf(1.0, delta * PvpRound.SOUL_SMOOTHING))
		iframes = maxf(0.0, iframes - delta)   # the blinking after a reported hit

	_move_shots(delta)
	soul.position = soul_pos
	_update_looks()
	for h in hazards.duplicate():
		if h.is_done():
			hazards.erase(h)
			h.queue_free()
	_refresh_hud()
	overlay.queue_redraw()
	if phase == "ascent":
		platform_layer.queue_redraw()
		if control_human and clock >= ASCENT_TIME:
			if networked:
				GameManager.send_pvp_round_event("ascent_done", 0)
			_begin_fight()


# Where ЛучеДжамал is now (screen coordinates): during the climb he hovers above
# it; in the shoot-out he floats along a figure eight around JAMAL_CENTER.
func jamal_pos() -> Vector2:
	if phase == "ascent":
		return Vector2(576 + 70.0 * sin(clock * 0.8), 70.0 + 8.0 * sin(clock * 2.1))
	var a := clock * TAU / JAMAL_LOOP_TIME
	return JAMAL_CENTER + Vector2(JAMAL_SWING.x * sin(a), JAMAL_SWING.y * sin(a) * cos(a) * 2.0)


func jamal_area_pos() -> Vector2:
	return jamal_pos() - area.position


func iframes_jamal() -> bool:
	return _jamal_flash > clock


# ════════════════════════════════════════
#  PHASES
# ════════════════════════════════════════
func _begin_ascent() -> void:
	phase = "ascent"
	clock = 0.0
	_set_area(ASCENT_AREA)
	_build_rows()
	blue.jump_speed = ASCENT_JUMP
	blue.set_gravity(Vector2.DOWN)
	blue.on_floor = true
	soul_pos = Vector2(area.size.x / 2.0, _row_y(0) - SOUL_MARGIN)
	remote_soul_pos = soul_pos
	_set_mode("blue")
	_refresh_legend()


func _begin_fight() -> void:
	if phase == "fight" and clock > 0.0:
		return
	phase = "fight"
	clock = 0.0
	_clear_hazards()
	if is_instance_valid(laser):
		laser = null
	_queue.clear()
	_set_area(BOX)
	platform_layer.visible = false
	climb_bar.visible = false
	blue.jump_speed = 330.0
	soul_pos = BOX.size * Vector2(0.5, 0.75)
	remote_soul_pos = soul_pos
	_set_mode("yellow")
	_refresh_legend()
	ascent_finished.emit()


func _set_area(r: Rect2) -> void:
	area = r
	arena.position = r.position
	arena.size = r.size
	fx.position = r.position
	platform_layer.position = r.position


func _clear_hazards() -> void:
	for h in hazards:
		h.queue_free()
	hazards.clear()
	_by_id.clear()
	car = null


# ── the platforms of the climb ──
# Row 0 is the floor the soul starts on. Rows go up ROW_GAP apart; each next
# platform is within jumping reach of the one before. Same seed → same rows on
# both screens.
func _build_rows() -> void:
	rows.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = PLATFORM_SEED
	var count := int((ASCENT_TIME * ASCENT_SPEED + area.size.y) / ROW_GAP) + 3
	var x := area.size.x / 2.0
	rows.append([[x, 220.0]])
	for i in range(1, count):
		x = clampf(x + rng.randf_range(-ROW_STEP_MAX, ROW_STEP_MAX), PLATFORM_W * 0.6, area.size.x - PLATFORM_W * 0.6)
		var row := [[x, PLATFORM_W]]
		if rng.randf() < 0.4:   # a second platform somewhere else on the row
			var x2 := area.size.x - x + rng.randf_range(-40.0, 40.0)
			if absf(x2 - x) > PLATFORM_W * 1.3:
				row.append([clampf(x2, PLATFORM_W * 0.6, area.size.x - PLATFORM_W * 0.6), PLATFORM_W * 0.85])
		rows.append(row)


func _scroll() -> float:
	return clampf(clock - ASCENT_GRACE, 0.0, ASCENT_TIME - ASCENT_GRACE) * ASCENT_SPEED


# Are the platforms sliding right now?
func _scrolling() -> bool:
	return clock > ASCENT_GRACE and clock < ASCENT_TIME


# Top of row i, in area coordinates.
func _row_y(i: int) -> float:
	return area.size.y - START_ROW_Y - i * ROW_GAP + _scroll()


# Platform tops visible now, as Rect2 (for landing).
func platform_tops() -> Array:
	var out := []
	for i in rows.size():
		var y := _row_y(i)
		if y < -40.0 or y > area.size.y + 40.0:
			continue
		for p in rows[i]:
			out.append(Rect2(p[0] - p[1] / 2.0, y, p[1], 10.0))
	return out


func _draw_platforms(o: Node2D) -> void:
	for r in platform_tops():
		if _tex_platform:
			var k: float = r.size.x / _tex_platform.get_width()
			# the slab's top edge sits on the platform line
			o.draw_texture_rect(_tex_platform, Rect2(r.position.x, r.position.y - 4.0, r.size.x, _tex_platform.get_height() * k), false)
		else:
			o.draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color(1, 1, 0.85))


# ════════════════════════════════════════
#  THE HUMAN
# ════════════════════════════════════════
func _human_frame(delta: float) -> void:
	iframes = maxf(0.0, iframes - delta)
	shot_cd = maxf(0.0, shot_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	eat_cd = maxf(0.0, eat_cd - delta)
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var lo := Vector2(SOUL_MARGIN, SOUL_MARGIN)
	var hi := area.size - lo

	# X — dash
	var x_now := Input.is_physical_key_pressed(KEY_X)
	if x_now and not x_held and dash_cd <= 0.0:
		if soul_mode == "blue":
			dash_dir = Vector2(signf(input.x), 0.0) if absf(input.x) > 0.1 else Vector2.RIGHT
		else:
			dash_dir = input.normalized() if input != Vector2.ZERO else Vector2.UP
		dash_left = DASH_TIME
		dash_cd = DASH_COOLDOWN
		iframes = maxf(iframes, DASH_IFRAMES)
		if networked:
			GameManager.send_pvp_round_event("dash", 0)
	x_held = x_now

	if dash_left > 0.0:
		dash_left -= delta
		_afterimage(soul_pos)
		soul_pos += dash_dir * DASH_SPEED * delta
		soul_pos.x = clampf(soul_pos.x, lo.x, hi.x)
		if phase == "fight":
			soul_pos.y = clampf(soul_pos.y, lo.y, hi.y)
		if soul_mode == "blue":
			blue.fall_speed = 0.0   # a dash in the air hangs for a moment
	elif phase == "ascent":
		var carry := ASCENT_SPEED * delta if _scrolling() else 0.0
		soul_pos = blue.step_platforms(soul_pos, lo.x, hi.x, platform_tops(), input, SOUL_SPEED, delta, carry, SOUL_MARGIN)
		if soul_pos.y > area.size.y + 16.0:
			_fell()
	elif soul_mode == "blue":
		soul_pos = blue.step(soul_pos, lo, hi, input, SOUL_SPEED * 0.9, delta)
	else:
		soul_pos += input * SOUL_SPEED * delta
		soul_pos = Vector2(clampf(soul_pos.x, lo.x, hi.x), clampf(soul_pos.y, lo.y, hi.y))

	# Z — shoot / charge (yellow only)
	var z_now := Input.is_physical_key_pressed(KEY_Z)
	if soul_mode == "yellow":
		if z_now and not z_held and shot_cd <= 0.0:
			fire(false)
		if z_now:
			charge += delta
		elif z_held and charge >= CHARGE_TIME:
			fire(true)
		if not z_now:
			charge = 0.0
	else:
		charge = 0.0
	z_held = z_now

	# C — eat
	var c_now := Input.is_physical_key_pressed(KEY_C)
	if c_now and not c_held:
		eat()
	c_held = c_now

	_check_hits()


# Fell off the bottom of the climb: it hurts, and you're put back on a platform.
func _fell() -> void:
	var best := Rect2()
	var best_d := INF
	for r in platform_tops():
		if r.position.y < area.size.y * 0.35 or r.position.y > area.size.y - 90.0:
			continue
		var d := absf(r.get_center().x - area.size.x / 2.0) + absf(r.position.y - area.size.y * 0.6)
		if d < best_d:
			best_d = d
			best = r
	if best_d == INF:
		best = Rect2(area.size.x / 2.0 - 40.0, area.size.y * 0.6, 80.0, 10.0)
	soul_pos = Vector2(best.get_center().x, best.position.y - SOUL_MARGIN)
	blue.fall_speed = 0.0
	blue.on_floor = true
	_take_hit(FALL_DMG, 1.2)


func fire(big: bool) -> void:
	shot_cd = SHOT_COOLDOWN
	fire_flash = 0.3 if big else 0.08
	_spawn_shot(big, true)
	if networked:
		# where it starts goes along: the other screen's copy of the soul lags behind
		GameManager.send_pvp_round_event("shot:%.1f,%.1f" % [soul_pos.x, soul_pos.y], 1.0 if big else 0.0)


func _spawn_shot(big: bool, counts: bool, from := Vector2.INF) -> void:
	if from == Vector2.INF:
		from = soul_pos
	shots.append([area.position + from + Vector2(0, -10), big, counts])


func _move_shots(delta: float) -> void:
	var target := jamal_pos()
	for s in shots.duplicate():
		var p: Vector2 = s[0]
		p.y -= SHOT_SPEED * delta * (0.8 if s[1] else 1.0)
		s[0] = p
		var r := 14.0 if s[1] else 3.0
		if s[2] and p.distance_to(target) <= JAMAL_HIT_RADIUS + r and clock > 1.0:
			shots.erase(s)
			_hurt_jamal(BIG_SHOT_DAMAGE if s[1] else SHOT_DAMAGE)
			# A copy of the Human's shot (on Jamal's screen) does not decide anything:
			# it flies on until the Human's screen reports the hit ("jhp").
		elif p.y < -30.0:
			shots.erase(s)


func _hurt_jamal(dmg: int) -> void:
	jamal_hp = maxi(0, jamal_hp - dmg)
	_jamal_flash = clock + (0.15 if dmg >= BIG_SHOT_DAMAGE else 0.06)
	_popup_at(str(dmg), jamal_pos() + Vector2(randf_range(-30, 30), -40), Color(1, 0.9, 0.2), 26 if dmg >= BIG_SHOT_DAMAGE else 16)
	if dmg >= BIG_SHOT_DAMAGE and get_parent() and get_parent().has_method("_shake_screen"):
		get_parent()._shake_screen(0.2, 6.0)
	if networked:
		GameManager.send_pvp_round_event("jhp", jamal_hp)
	if jamal_hp <= 0:
		if networked:
			GameManager.send_pvp_round_event("jdead", 0)
		_finish(true)


func eat() -> bool:
	if eat_cd > 0.0 or hp >= hp_max:
		return false
	var inv: Array = GameManager.world_state["human"].get("inventory", [])
	for id in FOOD_ORDER:
		if inv.has(id):
			var me: Dictionary = GameManager.world_state["human"]
			me["hp"] = hp
			GameManager.use_item("human", id)
			var healed: int = me["hp"] - hp
			hp = me["hp"]
			eat_cd = EAT_COOLDOWN
			_popup("+%d" % healed, Color(0.4, 1.0, 0.5))
			if networked:
				GameManager.send_pvp_round_event("heal", hp)
			return true
	_popup("НЕТ ЕДЫ", Color(0.7, 0.7, 0.7))
	eat_cd = 0.5
	return false


func food_left() -> int:
	var n := 0
	for id in GameManager.world_state["human"].get("inventory", []):
		if id in FOOD_ORDER:
			n += 1
	return n


func _check_hits() -> void:
	if iframes > 0.0:
		return
	for h in hazards:
		if h.hit_test(soul_pos, SOUL_RADIUS, true):
			_take_hit(h.damage, h.ifr)
			return


func _take_hit(dmg: int, ifr: float) -> void:
	hp = maxi(0, hp - dmg)
	iframes = ifr if ifr >= 0.0 else HIT_IFRAMES
	charge = 0.0
	_popup(str(dmg), Color(1, 0.25, 0.25))
	if networked:
		GameManager.send_pvp_round_event("hit", hp)
	if hp <= 0:
		if networked:
			GameManager.send_pvp_round_event("dead", 0)
		_finish(false)


func _set_mode(mode: String) -> void:
	soul_mode = mode
	charge = 0.0
	if mode == "blue":
		soul.texture = _tex_blue
		soul.hframes = 8
		soul.frame = 1
		soul.offset = Vector2.ZERO
		if phase == "fight":
			blue_left = BLUE_TIME
			blue.set_gravity(Vector2.DOWN)
			_popup("СИНЯЯ ДУША", Color(0.3, 0.55, 1.0))
	else:
		soul.texture = _tex_yellow
		soul.hframes = 8
		soul.frame = YELLOW_NORMAL
		soul.offset = Vector2(0, -3)   # the heart sits low in its 40×32 frame


# ════════════════════════════════════════
#  JAMAL
# ════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if _over or not control_jamal:
		return
	if event is InputEventMouse:
		mouse = get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if phase == "ascent":
				throw_orb(mouse)
			else:
				throw_knife(mouse)
		elif event.button_index == MOUSE_BUTTON_RIGHT and phase == "fight":
			if event.pressed:
				laser_on()
			else:
				laser_off()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := ""
		match event.physical_keycode:
			KEY_Q: key = "Q"
			KEY_W: key = "W"
			KEY_E: key = "E"
			KEY_R: key = "R"
			KEY_T: key = "T"
		if key != "":
			attack(key)
			get_viewport().set_input_as_handled()


func _jamal_frame(delta: float) -> void:
	energy = minf(ENERGY_MAX, energy + ENERGY_REGEN * delta * (0.0 if is_instance_valid(laser) else 1.0))
	knife_cd = maxf(0.0, knife_cd - delta)
	# queued parts of attacks (bottle rain, swords, beams)
	for q in _queue.duplicate():
		if clock >= q[0]:
			_queue.erase(q)
			_launch(q[1])
	# laser: drains energy, follows the mouse, starts where Jamal is
	if is_instance_valid(laser):
		energy -= LASER_DRAIN * delta
		if energy <= 0.0:
			energy = 0.0
			laser_off()
		else:
			laser.pos = jamal_area_pos()
			laser.rot = (mouse - jamal_pos()).angle()
			if networked:
				_laser_sync -= delta
				if _laser_sync <= 0.0:
					_laser_sync = LASER_SYNC
					GameManager.send_pvp_object(laser.hid, laser.pos, laser.rot)
	if is_instance_valid(car):
		car_left -= delta
		_drive(delta)
	if reaper_left > 0.0:
		reaper_left -= delta
		_reaper_t -= delta
		if _reaper_t <= 0.0 and reaper_left < REAPER_TIME - 0.5:
			_reaper_t = REAPER_WAVE_EVERY
			_reaper_wave()


func _launch(data: Dictionary) -> PvpHazard:
	# online my own copy strikes a round trip later (see GameManager.attack_lag)
	var h := _spawn(GameManager.local_attack_copy(data, GameManager.attack_lag()) if networked else data)
	if networked:
		GameManager.send_pvp_hazard(data)
	return h


func _pay(cost: float) -> bool:
	if energy < cost:
		_flash(energy_bar)
		return false
	energy -= cost
	return true


# The climb, LMB: a glowing ball swells at the mouse and flies at the soul.
func throw_orb(at: Vector2) -> bool:
	if phase != "ascent" or knife_cd > 0.0 or not _pay(ORB_COST):
		return false
	knife_cd = 0.2
	var from := at - area.position
	from = Vector2(clampf(from.x, -30.0, area.size.x + 30.0), clampf(from.y, -30.0, area.size.y + 30.0))
	# aim where the soul will be if it stays on its platform (they slide down)
	var target := soul_pos
	for i in 3:   # the lead changes the distance, which changes the lead: settle it
		var eta := 0.45 + from.distance_to(target) / ORB_SPEED
		target = soul_pos + Vector2(0, ASCENT_SPEED * eta if _scrolling() else 0.0)
	var dir := (target - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var travel := 900.0
	_launch({"kind": "orb", "pts": PackedVector2Array([from]), "move": dir * travel,
		"w": 14.0, "tele": 0.45, "dur": travel / ORB_SPEED, "dmg": ORB_DMG})
	return true


# The shoot-out, LMB: a knife from ЛучеДжамал at the mouse, flying on past it.
func throw_knife(at: Vector2) -> bool:
	if phase != "fight" or knife_cd > 0.0 or not _pay(KNIFE_COST):
		return false
	knife_cd = KNIFE_COOLDOWN
	var from := jamal_area_pos()
	var dir := (at - area.position - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var travel := 700.0
	_launch({"kind": "knife", "pts": PackedVector2Array([from]), "move": dir * travel,
		"w": 8.0, "tele": 0.12, "dur": travel / KNIFE_SPEED, "dmg": KNIFE_DMG})
	return true


# RMB held: the laser (shoot-out only).
func laser_on() -> bool:
	if phase != "fight" or is_instance_valid(laser) or not _pay(LASER_START_COST):
		return false
	_n += 1
	laser = _launch({"kind": "laser", "id": "laser%d" % _n, "pts": PackedVector2Array([jamal_area_pos()]),
		"rot": (mouse - jamal_pos()).angle(), "w": LASER_WIDTH, "tele": LASER_TELE, "dur": 30.0,
		"dmg": LASER_DMG, "ifr": LASER_IFRAMES})
	return true


func laser_off() -> void:
	if not is_instance_valid(laser):
		return
	laser.end_now()
	if networked:
		GameManager.send_pvp_round_event("loff:" + laser.hid, 0)
	laser = null


func attack(key: String) -> bool:
	if phase == "ascent":
		return _ascent_attack(key)
	if not ATTACKS.has(key):
		return false
	if key == "T" and (soul_mode == "blue" or blue_cd > 0.0):
		_flash(legend)
		return false
	if key == "W" and is_instance_valid(car):
		return false
	if not _pay(ATTACKS[key][1]):
		return false
	var size := area.size
	match key:
		"Q":
			for i in BOTTLES:
				var x := clampf(mouse.x - area.position.x + randf_range(-40, 40), 10.0, size.x - 10.0)
				_queue.append([clock + i * BOTTLE_EVERY, {"kind": "bottle", "pts": PackedVector2Array([Vector2(x, -24.0)]),
					"move": Vector2(0.0, size.y + 18.0), "w": 16.0, "tele": 0.35, "dur": 0.6, "dmg": BOTTLE_DMG}])
		"W":
			_n += 1
			car_pos = Vector2(-30.0, clampf(mouse.y - area.position.y, 30.0, size.y - 30.0))
			car_rot = 0.0
			car_speed = CAR_SPEED
			car_left = CAR_TIME
			car = _launch({"kind": "car", "id": "car%d" % _n, "pts": PackedVector2Array([car_pos]),
				"rot": car_rot, "tele": 0.5, "dur": CAR_TIME, "w": 0.0, "dmg": CAR_DMG})
		"E":
			_queue_swords()
		"R":
			_launch({"kind": "reaper", "pts": PackedVector2Array([size / 2.0]), "tele": 0.4,
				"dur": REAPER_TIME - 0.4, "dmg": REAPER_DMG})
			reaper_left = REAPER_TIME
			_reaper_t = 0.0
		"T":
			blue_cd = BLUE_COOLDOWN
			_launch({"kind": "mode", "mode": "blue"})
	return true


# The climb: W — white lasers straight down (near the mouse first), E — swords.
func _ascent_attack(key: String) -> bool:
	match key:
		"W":
			if not _pay(BEAM_COST):
				return false
			var x0 := clampf(mouse.x - area.position.x, 20.0, area.size.x - 20.0)
			for i in BEAMS:
				var x := x0 if i == 0 else clampf(x0 + randf_range(-160.0, 160.0), 20.0, area.size.x - 20.0)
				_queue.append([clock + i * BEAM_EVERY, {"kind": "beam", "pts": PackedVector2Array([Vector2(x, 0.0)]),
					"move": Vector2(0.0, area.size.y), "tele": 0.55, "dur": 0.4, "dmg": BEAM_DMG}])
			return true
		"E":
			if not _pay(ASCENT_SWORD_COST):
				return false
			_queue_swords()
			return true
	_flash(legend)
	return false


func _queue_swords() -> void:
	for i in SWORDS:
		var x := randf_range(14.0, area.size.x - 14.0)
		_queue.append([clock + i * SWORD_EVERY, {"kind": "sword", "pts": PackedVector2Array([Vector2(x, -40.0)]),
			"move": Vector2(0.0, area.size.y + 50.0), "w": 9.0, "tele": 0.45,
			"dur": 0.45 * area.size.y / BOX.size.y if phase == "ascent" else 0.45, "dmg": SWORD_DMG}])


func _drive(delta: float) -> void:
	if car.t >= car.strike_start():
		if Input.is_physical_key_pressed(KEY_A):
			car_rot -= CAR_TURN * delta
		if Input.is_physical_key_pressed(KEY_D):
			car_rot += CAR_TURN * delta
		var target := CAR_BRAKE_SPEED if Input.is_physical_key_pressed(KEY_S) else CAR_SPEED
		car_speed = move_toward(car_speed, target, 400.0 * delta)
		car_pos += Vector2.RIGHT.rotated(car_rot) * car_speed * delta
		var m := PvpHazard.CAR_LENGTH * 0.6
		var size := area.size
		if car_pos.x > size.x + m: car_pos.x = -m
		elif car_pos.x < -m: car_pos.x = size.x + m
		if car_pos.y > size.y + m: car_pos.y = -m
		elif car_pos.y < -m: car_pos.y = size.y + m
	car.pos = car_pos
	car.rot = car_rot
	if networked:
		_car_sync -= delta
		if _car_sync <= 0.0:
			_car_sync = 1.0 / 30.0
			GameManager.send_pvp_object(car.hid, car_pos, car_rot)


func _reaper_wave() -> void:
	var center := area.size / 2.0
	for i in REAPER_BULLETS:
		var dir := Vector2.RIGHT.rotated(_reaper_angle + TAU * i / REAPER_BULLETS)
		var travel := area.size.length()
		_launch({"kind": "rbullet", "pts": PackedVector2Array([center + dir * 22.0]),
			"move": dir * travel, "w": 9.0, "tele": 0.12, "dur": travel / 170.0, "dmg": REAPER_DMG})
	_reaper_angle += 0.33


# ════════════════════════════════════════
#  HAZARDS & NETWORK
# ════════════════════════════════════════
func _spawn(data: Dictionary) -> PvpHazard:
	if data.get("kind", "") == "mode":
		_set_mode(data.get("mode", "yellow"))
		return null
	var h := PvpHazard.new()
	h.setup(data)
	(arena if h.needs_clip() else fx).add_child(h)
	hazards.append(h)
	if h.hid != "":
		_by_id[h.hid] = h
	return h


func add_remote_hazard(data: Dictionary) -> void:
	_spawn(data)


func set_remote_soul(p: Vector2) -> void:
	remote_soul_pos = p


# The Human's screen says a shot hit: the copy of it nearest to Jamal disappears there.
func _drop_shot_copy() -> void:
	var target := jamal_pos()
	var best = null
	for s in shots:
		if not s[2] and (best == null or s[0].distance_to(target) < best[0].distance_to(target)):
			best = s
	if best != null and best[0].distance_to(target) < JAMAL_HIT_RADIUS + 120.0:
		shots.erase(best)


func set_remote_object(id: String, p: Vector2, r: float) -> void:
	var h = _by_id.get(id)
	if h and is_instance_valid(h):
		h.pos = p
		h.rot = r


func remote_round_ended() -> void:
	pass


# What the other screen reports.
func show_remote_event(kind: String, value: float) -> void:
	match kind:
		"hit":
			var lost := hp - int(value)
			hp = int(value)
			_popup(str(lost) if lost > 0 else "HIT", Color(1, 0.25, 0.25))
			iframes = LASER_IFRAMES if lost <= LASER_DMG else HIT_IFRAMES   # blink as over there
		"heal":
			_popup("+%d" % (int(value) - hp), Color(0.4, 1.0, 0.5))
			hp = int(value)
		"dash":
			_afterimage(soul_pos)
		"ascent_done":
			_begin_fight()
		"jhp":
			var before := jamal_hp
			jamal_hp = int(value)
			if before > jamal_hp:
				_drop_shot_copy()
				_popup_at(str(before - jamal_hp), jamal_pos() + Vector2(randf_range(-30, 30), -40), Color(1, 0.9, 0.2), 16)
				_jamal_flash = clock + 0.06
		"dead":
			hp = 0
			_finish(false)
		"jdead":
			jamal_hp = 0
			_finish(true)
		_:
			if kind.begins_with("shot:"):
				var xy := kind.trim_prefix("shot:").split(",")
				_spawn_shot(value > 0.5, false, Vector2(float(xy[0]), float(xy[1])) if xy.size() == 2 else Vector2.INF)
				fire_flash = 0.3 if value > 0.5 else 0.08
			elif kind.begins_with("loff:"):
				var h = _by_id.get(kind.trim_prefix("loff:"))
				if h and is_instance_valid(h):
					h.end_now()


func _finish(human_won: bool) -> void:
	if _over:
		return
	_over = true
	if is_instance_valid(laser):
		laser.end_now()
	if mouse_hint:
		mouse_hint.hide_hint()
	finished.emit(human_won)


# ════════════════════════════════════════
#  VISUALS & HUD
# ════════════════════════════════════════
func _build() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_blue = _load(SOUL_BLUE_TEX)
	_tex_yellow = _load(SOUL_YELLOW_TEX)
	_tex_bigshot = _load(BIGSHOT_TEX)
	_tex_platform = _load(PLATFORM_TEX)

	jamal_sprite = Sprite2D.new()
	jamal_sprite.texture = _load(JAMAL_TEX)
	if jamal_sprite.texture:
		jamal_sprite.scale = Vector2.ONE * (JAMAL_HEIGHT / jamal_sprite.texture.get_height())
	jamal_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	jamal_sprite.z_index = 5
	jamal_sprite.modulate.a = 0.0
	add_child(jamal_sprite)

	platform_layer = Platforms.new()
	platform_layer.round = self
	platform_layer.z_index = 15
	platform_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(platform_layer)

	arena = Control.new()
	arena.clip_contents = true
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.z_index = 18
	add_child(arena)
	fx = Node2D.new()
	fx.z_index = 19
	add_child(fx)

	soul = Sprite2D.new()
	soul.z_index = 2
	arena.add_child(soul)

	overlay = Overlay.new()
	overlay.round = self
	overlay.z_index = 25
	add_child(overlay)

	# Boss bar on top.
	_label("ЛУЧЕДЖАМАЛ", Vector2(BOX.position.x, 6), 20, Color(1.0, 0.92, 0.5))
	boss_bar = _bar(Vector2(BOX.position.x, 34), Vector2(BOX.size.x, 12), Color(1.0, 0.85, 0.3), jamal_hp_max)

	# The Human: HP on the right.
	var right := ASCENT_AREA.end.x + 20.0
	var top := BOX.position.y
	_label("ЧЕЛОВЕК", Vector2(right, top), 18, Color.WHITE)
	human_bar = _bar(Vector2(right, top + 28), Vector2(200, 14), Color("ffe24a"), hp_max)
	human_value = _label("", Vector2(right, top + 46), 15, Color(0.85, 0.85, 0.85))
	if control_human:
		food_label = _label("", Vector2(right, top + 70), 15, Color(0.7, 0.7, 0.7))
	# The climb's progress: a thin bar right of the column, filling upwards.
	climb_bar = _bar(Vector2(right, 80), Vector2(200, 10), Color(0.6, 0.85, 1.0), ASCENT_TIME)
	_label("ПОДЪЁМ", Vector2(right, 56), 15, Color(0.6, 0.85, 1.0)).set_meta("climb", true)

	# Jamal's controls on the left.
	if control_jamal:
		var left := 16.0
		_label("ЛУЧЕДЖАМАЛ — АТАКУЙ!", Vector2(left, top), 18, Color(1.0, 0.92, 0.5))
		energy_bar = _bar(Vector2(left, top + 28), Vector2(300, 14), Color(1.0, 0.85, 0.3), ENERGY_MAX)
		legend = _label("", Vector2(left, top + 50), 15, Color(0.85, 0.85, 0.85))
		mouse_hint = MouseHint.new()
		mouse_hint.font = font
		add_child(mouse_hint)
	elif control_human:
		_label("* Сбей ЛучеДжамала!", Vector2(16.0, top), 18, Color(1.0, 0.92, 0.3))


func _refresh_legend() -> void:
	if legend == null:
		return
	var lines := []
	if phase == "ascent":
		lines = ["ПОДЪЁМ — не дай ему забраться!", "АТАКУЙ МЫШЬЮ:", "ЛКМ  Шар в душу (%d)" % ORB_COST,
			"W  Белые лазеры (%d)" % BEAM_COST, "E  Мечи Сияния (%d)" % ASCENT_SWORD_COST]
	else:
		lines = ["АТАКУЙ МЫШЬЮ:", "ЛКМ  Нож (%d)" % KNIFE_COST, "ПКМ  Лазер — держи, веди мышью",
			"Q бутылки и W BMW — туда, где мышь"]
		for k in ["Q", "W", "E", "R", "T"]:
			lines.append("%s  %s (%d)" % [k, ATTACKS[k][0], ATTACKS[k][1]])
	legend.text = "\n".join(lines)
	if mouse_hint:
		if phase == "ascent":
			mouse_hint.set_hint("L", "ЛКМ — шар в душу\nW — лазеры сюда", area)
		else:
			mouse_hint.set_hint("LR", "ЛКМ — нож\nзажми ПКМ — лазер", area)
	for c in get_children():
		if c.has_meta("climb"):
			c.visible = phase == "ascent"


func _refresh_hud() -> void:
	boss_bar.value = jamal_hp
	human_bar.value = hp
	human_value.text = "HP  %d / %d" % [hp, hp_max]
	climb_bar.value = minf(clock, ASCENT_TIME) if phase == "ascent" else ASCENT_TIME
	if energy_bar:
		energy_bar.value = energy
	if food_label:
		var mode_line := "Z — стрелять, держи — заряд"
		if phase == "ascent":
			mode_line = "↑ — прыжок, ←/→ — движение"
		elif soul_mode == "blue":
			mode_line = "СИНЯЯ ДУША: ↑ — прыжок (%.0f)" % ceilf(blue_left)
		food_label.text = "%s\nX — рывок\nC — съесть (еды: %d)" % [mode_line, food_left()]


func _update_looks() -> void:
	# ЛучеДжамал: fades in, flashes red when hit, faint during the climb
	var a := clampf(clock / 1.0, 0.0, 1.0) * (0.75 if phase == "ascent" else 1.0)
	jamal_sprite.modulate = Color(1, 0.55, 0.55, a) if iframes_jamal() else Color(1, 1, 1, a)
	jamal_sprite.scale = Vector2.ONE * ((JAMAL_HEIGHT * (0.75 if phase == "ascent" else 1.0)) / maxf(1.0, jamal_sprite.texture.get_height() if jamal_sprite.texture else 1.0))
	# the soul
	var sa := 1.0
	if iframes > 0.0:
		sa = 0.35 if fmod(iframes * 12.0, 2.0) > 1.0 else 1.0
	soul.modulate = Color(1, 1, 1, sa)
	if soul_mode == "yellow":
		if fire_flash > 0.0:
			soul.frame = YELLOW_FIRE[clampi(int((0.3 - fire_flash) / 0.1), 0, 2)]
		elif charge >= CHARGE_TIME:
			soul.frame = YELLOW_CHARGE[1 + int(clock * 12.0) % 2]   # full: flickers bright
		elif charge > 0.15:
			soul.frame = YELLOW_CHARGE[clampi(int(charge / CHARGE_TIME * 3.0), 0, 2)]
		else:
			soul.frame = YELLOW_NORMAL


# Shots and the charge ring are drawn by the overlay (above the box and Jamal).
func _draw_overlay(o: Node2D) -> void:
	for s in shots:
		if s[1]:
			if _tex_bigshot:
				var f := int(clock * 16.0) % 8
				o.draw_texture_rect_region(_tex_bigshot, Rect2(s[0] - Vector2(24, 14), Vector2(48, 36)),
					Rect2(f * 40, 0, 40, 30))
			else:
				o.draw_circle(s[0], 9.0, Color(1.0, 0.95, 0.3))
		else:
			o.draw_rect(Rect2(s[0] - Vector2(2, 6), Vector2(4, 12)), Color(1.0, 0.95, 0.2))
	if control_human and charge > 0.15 and soul_mode == "yellow":
		var k := clampf(charge / CHARGE_TIME, 0.0, 1.0)
		var c := area.position + soul_pos
		var col := Color(1.0, 0.95, 0.3) if k >= 1.0 else Color(1, 1, 1, 0.6)
		o.draw_arc(c, 14.0, -PI / 2.0, -PI / 2.0 + TAU * k, 32, col, 2.0)


func _afterimage(at: Vector2) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = soul.texture
	ghost.hframes = soul.hframes
	ghost.frame = soul.frame
	ghost.offset = soul.offset
	ghost.position = at
	ghost.modulate = Color(1, 1, 1, 0.5)
	arena.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tw.tween_callback(ghost.queue_free)


func _popup(text: String, color: Color) -> void:
	_popup_at(text, area.position + soul_pos + Vector2(-16, -30), color, 18)


func _popup_at(text: String, at: Vector2, color: Color, size: int) -> void:
	var lbl := _label(text, at, size, color)
	lbl.z_index = 40
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 18, 0.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.25)
	tw.tween_callback(lbl.queue_free)


func _flash(node: CanvasItem) -> void:
	if node == null:
		return
	node.modulate = Color(1, 0.3, 0.3)
	node.create_tween().tween_property(node, "modulate", Color.WHITE, 0.3)


func _load(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _label(text: String, pos: Vector2, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.z_index = 30
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", size)
	if font:
		lbl.add_theme_font_override("font", font)
	add_child(lbl)
	return lbl


func _bar(pos: Vector2, size: Vector2, color: Color, max_value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.position = pos
	bar.size = size
	bar.max_value = max_value
	bar.z_index = 30
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.25, 0.05, 0.05)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	return bar


class Overlay extends Node2D:
	var round: Node

	func _draw() -> void:
		round._draw_overlay(self)


class Platforms extends Node2D:
	var round: Node

	func _draw() -> void:
		round._draw_platforms(self)
