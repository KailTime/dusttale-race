# pvp_round.gd — one real-time attack round of the Human vs Sans battle.
#
# One player ATTACKS (Q W E R + mouse line, the Human also A / D stick swings;
# all paid from attack energy),
# the other DEFENDS with their soul inside the box.
#   Human soul: arrows to move, takes damage, short invulnerability after a hit.
#   Sans soul:  arrows to move, Shift = short teleport (costs stamina).
#               A hit becomes MISS and costs stamina; with too little stamina left
#               the hit lands and Sans (1 HP) dies.
#
# Local game: both roles on one keyboard (attacker: mouse + QWER, defender: arrows + Shift).
# Network game: each screen controls only its own role.
#   - The attacker sends every hazard as a Dictionary; the defender replays it.
#     The warning time (telegraph) covers the network delay.
#   - The DEFENDER decides hits: what the dodging player sees is what counts.
#     It reports hits back (for the attacker's display) and the final result.
#   - The attacker's own copy of each attack warns a round trip longer
#     (GameManager.attack_lag), so on his screen it strikes at the moment it strikes
#     on the defender's, against the soul position from that very moment.
#
# battle_core.gd creates the round, calls start(), and waits for `finished`.
class_name PvpRound
extends Node2D

signal finished(result: Dictionary)  # {defender, hp, stamina, dead}

# ── tuning ──
const ROUND_TIME := 7.0          # seconds the attacker can cast
const ENERGY_MAX := 100.0
const ENERGY_REGEN := 9.0        # per second
const CAST_COOLDOWN := 0.12
const SOUL_SPEED := 150.0
const SOUL_RADIUS := 5.0         # hitbox, smaller than the 16px sprite on purpose
const SOUL_MARGIN := 8.0         # keeps the sprite inside the box
const HUMAN_IFRAMES := 0.9
const TICK_IFRAMES := 0.06       # after a Sans hit (always 1): a beam keeps ticking 1, 1, 1...
const BLINK_DISTANCE := 52.0
const BLINK_COST := 6.0
const BLINK_COOLDOWN := 0.3
const BLINK_PHASE := 0.15        # untouchable for this long after a teleport
const MISS_COST := 12.0
const MISS_IFRAMES := 0.6
const DRAW_STEP := 10.0          # px between recorded points of the mouse line
const DRAW_MAX_POINTS := 64
const SOUL_SYNC_INTERVAL := 1.0 / 60.0
const SOUL_SMOOTHING := 35.0     # how fast the other player's soul catches up (higher = less lag)
# Screen shake when an attack lands: [seconds, pixels].
const SHAKE := {"slash": [0.12, 4.0], "blaster": [0.3, 6.0]}
# Optional sounds: drop e.g. sounds/sfx/pvp_slash.ogg (.wav / .mp3) and it plays.
const SFX := {"slash": "res://sounds/sfx/pvp_slash", "blaster": "res://sounds/sfx/pvp_blaster"}

# ── Jamal (secret mode: he takes Sans's place) ──
const JAMAL_SPEED_FACTOR := 0.75   # his soul moves a bit slower
const BELLY_COOLDOWN := 4.0        # Shift: belly block
const BELLY_TIME := 1.0
const BELLY_DAMAGE := 0.25         # damage taken while the belly is out (−75%)
const BELLY_TEX := "res://sprites/enemies/jamal/battle/jamal_belly.png"
const BELLY_WIDTH := 46.0
# Green soul (Jamal's T attack on the Human)
const SHIELD_DISTANCE := 20.0      # spears are stopped this far from the soul
const KNOCKBACK := 60.0            # px the Warden's blast throws the soul when it hits the shield
const GREEN_FRAME := 6             # green soul in the Human's soul sheet
const SHIELD_TEX := "res://sprites/enemies/jamal/attacks/mc_shield.png"
const SHIELD_DIRS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const JAMAL_SFX := {"car": "res://sounds/sfx/bmw_drift", "reaper": "res://sounds/sfx/reaper_ult",
	"bottle": "res://sounds/sfx/bottle_fall"}

const SOUL_TEXTURES := {
	"human": "res://sprites/player/Frisk/simple/soul_human.png",
	"sans": "res://sprites/player/Sans/simple/soul_sans.png",
}

# ── setup ──
var attacker := "human"
var defender := "sans"
var control_attacker := true
var control_defender := true
var networked := false
var box := Rect2(406, 300, 340, 200)
var attacker_lv := 1
var attacker_weapon := ""        # the Human's weapon in hand (not used yet: GAME_DESIGN §4.7.1)
var font: Font

# ── defender state ──
var hp := 1
var hp_max := 1
var stamina := 100.0
var stamina_max := 100.0
var soul_pos := Vector2.ZERO
var last_dir := Vector2.UP
var soul_moving := false         # blue bones only hurt a moving soul
var iframes := 0.0
var blink_cd := 0.0
var blink_phase := 0.0
var dead := false
var belly_cd := 0.0
var belly_time := 0.0
var soul_mode := "normal"          # "green": pinned in the middle with a shield
var shield_dir := Vector2.UP
var shield_broken := false

# ── Jamal ──
var jamal := false                 # the "sans" role is played by Jamal
var jamal_attack: PvpJamal         # only on the screen that controls attacking Jamal
var mouse_hint: MouseHint          # "aim with the mouse", only on the attacker's screen
var _by_id := {}                   # hazards the network refers to (car, spears)
var _belly_sprite: Sprite2D
var _green_view: Node2D
var hint_label: Label

# ── attacker state ──
var energy := ENERGY_MAX
var cast_cd := 0.0
var time_left := ROUND_TIME
var drawing := false
var mouse_local := Vector2.ZERO  # last mouse position, in box coordinates
var draw_path := PackedVector2Array()
var _stick_up := {}              # stick: the next swing from this side goes up (they alternate)

# ── network state ──
var remote_soul_pos := Vector2.ZERO
var remote_ended := false
var sync_timer := 0.0

var hazards: Array[PvpHazard] = []
var _over := false

var arena: Control                # the box; clips bones to it
var fx: Node2D                    # same place, not clipped: blasters and slashes
var _sounds := {}
var _sound_last := {}
var soul: Sprite2D
var draw_preview: Line2D
var timer_bar: ColorRect
var energy_bar: ProgressBar
var defender_bar: ProgressBar
var defender_value: Label
var legend: Label


func start(cfg: Dictionary) -> void:
	attacker = cfg.attacker
	defender = "sans" if attacker == "human" else "human"
	control_attacker = cfg.get("control_attacker", true)
	control_defender = cfg.get("control_defender", true)
	networked = cfg.get("networked", false)
	box = cfg.get("box", box)
	attacker_lv = cfg.get("attacker_lv", 1)
	attacker_weapon = cfg.get("attacker_weapon", "")
	font = cfg.get("font")
	hp = cfg.get("hp", 1)
	hp_max = cfg.get("hp_max", hp)
	stamina = cfg.get("stamina", 100.0)
	stamina_max = cfg.get("stamina_max", 100.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	soul_pos = box.size / 2.0
	remote_soul_pos = soul_pos
	jamal = cfg.get("jamal", GameManager.secret_jamal)
	if jamal and attacker == "sans" and control_attacker:
		jamal_attack = PvpJamal.new(self)
	_build()
	mouse_local = arena.get_local_mouse_position()
	_refresh_hud()


# ════════════════════════════════════════
#  FRAME
# ════════════════════════════════════════
func _process(delta: float) -> void:
	if _over:
		return
	if jamal_attack and not jamal_attack.chosen():
		# The clock waits while Jamal picks his attack (a random one after a few seconds).
		jamal_attack.choose_time += delta
		if jamal_attack.choose_time >= PvpJamal.AUTO_PICK_AFTER:
			jamal_attack.auto_pick()
	else:
		time_left = maxf(0.0, time_left - delta)
	cast_cd = maxf(0.0, cast_cd - delta)
	if jamal_attack and jamal_attack.chosen():
		jamal_attack.process(delta)

	if control_attacker:
		if time_left > 0.0:
			energy = minf(ENERGY_MAX, energy + ENERGY_REGEN * delta)
		if drawing:
			_extend_drawing()

	if control_defender:
		_move_soul(delta)
		_check_hits()
		if networked:
			sync_timer -= delta
			if sync_timer <= 0.0:
				sync_timer = SOUL_SYNC_INTERVAL
				GameManager.send_pvp_soul_position(soul_pos)
	else:
		soul_pos = soul_pos.lerp(remote_soul_pos, minf(1.0, delta * SOUL_SMOOTHING))
		iframes = maxf(0.0, iframes - delta)        # the blinking after a reported hit
		blink_phase = maxf(0.0, blink_phase - delta)

	soul.position = soul_pos
	_update_soul_look()
	for h in hazards:
		if h.take_strike():
			_on_strike(h.kind)
	_cleanup_hazards()
	_refresh_hud()
	_check_end()


func _check_end() -> void:
	if dead:
		_finish()
		return
	var hazards_left := not hazards.is_empty()
	if networked and not control_attacker:
		# Defender over the network: wait for the attacker to say the round is over.
		if remote_ended and not hazards_left:
			_finish()
	elif time_left <= 0.0 and not drawing and not hazards_left:
		if networked:
			GameManager.send_pvp_round_end()
		_finish()


func _finish() -> void:
	if _over:
		return
	_over = true
	finished.emit({"defender": defender, "hp": hp, "stamina": stamina, "dead": dead})
	queue_free()


# ════════════════════════════════════════
#  ATTACKER
# ════════════════════════════════════════
# _input, not _unhandled_input: the battle screen's full-screen background
# would otherwise swallow mouse clicks before they get here.
func _input(event: InputEvent) -> void:
	if _over:
		return
	if control_attacker:
		if event is InputEventMouse:
			# Taken from the event itself: exact, and works however the window is scaled.
			mouse_local = arena.get_global_transform_with_canvas().affine_inverse() * event.position
		if jamal_attack:
			# Jamal: Q W E R T pick the attack for the round, then the keys steer / fire.
			if event is InputEventKey and event.pressed and not event.echo:
				if not jamal_attack.chosen():
					var pick := ""
					match event.physical_keycode:
						KEY_Q: pick = "Q"
						KEY_W: pick = "W"
						KEY_E: pick = "E"
						KEY_R: pick = "R"
						KEY_T: pick = "T"
					if pick != "":
						if not jamal_attack.choose(pick):
							_flash(legend)
						get_viewport().set_input_as_handled()
						return
				else:
					jamal_attack.key_pressed(event.physical_keycode)
			return  # the defending Human uses the arrow keys, read in _move_soul
		if event is InputEventKey and event.pressed and not event.echo:
			var slot := ""
			match event.physical_keycode:
				KEY_Q: slot = "Q"
				KEY_W: slot = "W"
				KEY_E: slot = "E"
				KEY_R: slot = "R"
				KEY_A: slot = "A"   # the Human's stick (cast() ignores it for Sans)
				KEY_D: slot = "D"
			if slot != "":
				cast(slot)
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_begin_drawing()
			else:
				_end_drawing()
			get_viewport().set_input_as_handled()
			return
	if control_defender and defender == "sans":
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SHIFT:
			if jamal:
				belly()
			else:
				blink()
			get_viewport().set_input_as_handled()


func aim_point() -> Vector2:
	return Vector2(clampf(mouse_local.x, 0.0, box.size.x), clampf(mouse_local.y, 0.0, box.size.y))


# The soul as the attacker sees it (exact locally, last received over the network).
func seen_soul() -> Vector2:
	return soul_pos


func cast(slot: String, aim := Vector2.INF) -> bool:
	if time_left <= 0.0 or cast_cd > 0.0:
		return false
	var set_slots := PvpAttacks.slots(attacker)
	if not set_slots.has(slot):
		return false
	var price: float = set_slots[slot][1]
	if energy < price:
		_flash(energy_bar)
		return false
	if aim == Vector2.INF:
		aim = aim_point()
	energy -= price
	cast_cd = CAST_COOLDOWN
	var list: Array
	if PvpAttacks.is_stick_slot(attacker, slot):
		var up: bool = _stick_up.get(slot, false)
		_stick_up[slot] = not up
		list = PvpAttacks.build_stick(slot, box.size, attacker_lv, randi(), not up)
	else:
		list = PvpAttacks.build(attacker, slot, aim, seen_soul(), box.size, attacker_lv)
	for data in list:
		_launch(data)
	return true


func cast_drawn(path: PackedVector2Array) -> bool:
	if time_left <= 0.0 or PvpAttacks._length(path) < PvpAttacks.DRAW_MIN_LENGTH:
		return false
	var price := PvpAttacks.drawn_cost(attacker, path)
	if energy < price:
		_flash(energy_bar)
		return false
	energy -= price
	for data in PvpAttacks.build_drawn(attacker, path, attacker_lv):
		_launch(data)
	return true


func _launch(data: Dictionary) -> PvpHazard:
	# Online my own copy strikes a round trip later: then it meets the soul on my
	# screen where it really is on the defender's (see GameManager.attack_lag).
	var h := _spawn_hazard(GameManager.local_attack_copy(data, GameManager.attack_lag()) if networked else data)
	if networked:
		GameManager.send_pvp_hazard(data)
	return h


func _begin_drawing() -> void:
	if time_left <= 0.0:
		return
	drawing = true
	draw_path = PackedVector2Array([aim_point()])
	draw_preview.points = draw_path
	draw_preview.visible = true


func _extend_drawing() -> void:
	var p := aim_point()
	if draw_path.size() < DRAW_MAX_POINTS and p.distance_to(draw_path[draw_path.size() - 1]) >= DRAW_STEP:
		draw_path.append(p)
		draw_preview.points = draw_path
	var affordable := energy >= PvpAttacks.drawn_cost(attacker, draw_path)
	var col := PvpAttacks.HUMAN_COLOR if attacker == "human" else PvpAttacks.SANS_COLOR
	draw_preview.default_color = Color(col, 0.55) if affordable else Color(0.5, 0.5, 0.5, 0.55)


func _end_drawing() -> void:
	if not drawing:
		return
	drawing = false
	draw_preview.visible = false
	var p := aim_point()
	if draw_path[draw_path.size() - 1].distance_to(p) > 2.0:
		draw_path.append(p)
	cast_drawn(draw_path)
	draw_path = PackedVector2Array()


# ════════════════════════════════════════
#  DEFENDER
# ════════════════════════════════════════
func _move_soul(delta: float) -> void:
	iframes = maxf(0.0, iframes - delta)
	blink_cd = maxf(0.0, blink_cd - delta)
	blink_phase = maxf(0.0, blink_phase - delta)
	belly_cd = maxf(0.0, belly_cd - delta)
	belly_time = maxf(0.0, belly_time - delta)
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if soul_mode == "green":
		# Pinned in the middle; the arrow keys turn the shield instead.
		soul_moving = false
		soul_pos = box.size / 2.0
		if dir != Vector2.ZERO and not shield_broken:
			var new_dir := Vector2(signf(dir.x), 0.0) if absf(dir.x) > absf(dir.y) else Vector2(0.0, signf(dir.y))
			if new_dir != shield_dir:
				shield_dir = new_dir
				if networked:
					GameManager.send_pvp_round_event("shield", SHIELD_DIRS.find(shield_dir))
		return
	soul_moving = dir != Vector2.ZERO
	if soul_moving:
		last_dir = dir.normalized()
	var speed := SOUL_SPEED * (JAMAL_SPEED_FACTOR if _jamal_defends() else 1.0)
	soul_pos = _clamp_to_box(soul_pos + dir * speed * delta)


# Key caps above the box that blink a few times and vanish (e.g. A S D for the car).
func flash_keys(keys: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.z_index = 40
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in keys:
		var cap := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color.BLACK
		style.border_color = Color.WHITE
		style.set_border_width_all(2)
		style.content_margin_left = 9
		style.content_margin_right = 9
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		cap.add_theme_stylebox_override("panel", style)
		var lbl := Label.new()
		lbl.text = k
		lbl.add_theme_font_size_override("font_size", 22)
		if font:
			lbl.add_theme_font_override("font", font)
		cap.add_child(lbl)
		row.add_child(cap)
	add_child(row)
	# High above the box, over the opponent's head, so they don't cover him.
	row.position = Vector2(box.position.x + (box.size.x - row.get_combined_minimum_size().x) / 2.0,
		box.position.y - 240.0)
	var tw := row.create_tween()
	for i in 3:
		tw.tween_property(row, "modulate:a", 1.0, 0.12)
		tw.tween_interval(0.28)
		tw.tween_property(row, "modulate:a", 0.15, 0.12)
	tw.tween_property(row, "modulate:a", 0.0, 0.2)
	tw.tween_callback(row.queue_free)


func _jamal_defends() -> bool:
	return jamal and defender == "sans"


# Jamal's Shift: a piece of belly over the soul for a second, −75% damage. Cooldown 4 s.
func belly() -> bool:
	if not _jamal_defends() or belly_cd > 0.0 or dead:
		return false
	belly_cd = BELLY_COOLDOWN
	belly_time = BELLY_TIME
	_show_belly()
	if networked:
		GameManager.send_pvp_round_event("belly", 0)
	return true


func _show_belly() -> void:
	if _belly_sprite == null:
		return
	_belly_sprite.visible = true
	var k := BELLY_WIDTH / _belly_sprite.texture.get_width()
	_belly_sprite.scale = Vector2(k, k) * 0.4
	var tw := _belly_sprite.create_tween()
	tw.tween_property(_belly_sprite, "scale", Vector2(k, k) * 1.15, 0.1).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_belly_sprite, "scale", Vector2(k, k), 0.08)
	tw.tween_interval(BELLY_TIME - 0.3)
	tw.tween_property(_belly_sprite, "scale", Vector2(k, k) * 0.3, 0.12)
	tw.tween_callback(func(): _belly_sprite.visible = false)


func blink() -> bool:
	if defender != "sans" or blink_cd > 0.0 or stamina < BLINK_COST or dead:
		return false
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	dir = last_dir if dir == Vector2.ZERO else dir.normalized()
	var from := soul_pos
	soul_pos = _clamp_to_box(soul_pos + dir * BLINK_DISTANCE)
	stamina -= BLINK_COST
	blink_cd = BLINK_COOLDOWN
	blink_phase = BLINK_PHASE
	_afterimage(from)
	if networked:
		GameManager.send_pvp_round_event("blink", stamina)
	return true


func _check_hits() -> void:
	if dead:
		return
	if soul_mode == "green":
		_check_shield()
	if iframes > 0.0 or blink_phase > 0.0:
		return
	for h in hazards:
		if h.hit_test(soul_pos, SOUL_RADIUS, soul_moving):
			_take_hit(h.hit_damage(), h.tick)
			return


# Green soul: a spear reaching the shield on its side is stopped.
# The heavy trident breaks the shield and still hurts a little.
func _check_shield() -> void:
	var center := box.size / 2.0
	for h in hazards:
		if h.kind != "spear" or h.blocked or not h.is_striking():
			continue
		if h.spear_pos().distance_to(center) > SHIELD_DISTANCE + h.width * 0.5:
			continue
		if shield_broken or h.spear_from().dot(shield_dir) < 0.9:
			continue  # wrong side: it flies on into the soul
		h.block()
		if networked:
			GameManager.send_pvp_round_event("block:" + h.hid, 0)
		if h.heavy:
			_break_shield(h.spear_from())
		else:
			_popup("БЛОК", Color(0.5, 1.0, 0.5))


# The Warden's blast hit the shield: it breaks, the soul is thrown back — no damage.
# The soul is red and free again for the rest of the round.
func _break_shield(blast_from: Vector2) -> void:
	shield_broken = true
	_popup("ЩИТ СЛОМАН", Color(1.0, 0.6, 0.2))
	if networked:
		GameManager.send_pvp_round_event("shieldbreak", SHIELD_DIRS.find(-blast_from))
	_set_soul_mode("normal")
	_knock_soul(-blast_from)


func _knock_soul(dir: Vector2) -> void:
	var target := _clamp_to_box(soul_pos + dir * KNOCKBACK)
	var tw := create_tween()
	tw.tween_property(self, "soul_pos", target, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _take_hit(damage: int, tick := false) -> void:
	if defender == "human" or _jamal_defends():
		if belly_time > 0.0:
			damage = maxi(1, roundi(damage * BELLY_DAMAGE))  # the belly takes most of it
		hp = maxi(0, hp - damage)
		iframes = TICK_IFRAMES if tick else HUMAN_IFRAMES
		_popup(str(damage), Color(1, 0.25, 0.25))
		if hp <= 0:
			dead = true
		if networked:
			GameManager.send_pvp_round_event("hit", hp)
	elif stamina >= MISS_COST:
		stamina -= MISS_COST
		iframes = MISS_IFRAMES
		_popup("MISS", Color(0.55, 0.85, 1.0))
		if networked:
			GameManager.send_pvp_round_event("miss", stamina)
	else:
		hp = 0
		dead = true
		_popup("...", Color.WHITE)
		if networked:
			GameManager.send_pvp_round_event("dead", 0)


func _clamp_to_box(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, SOUL_MARGIN, box.size.x - SOUL_MARGIN),
		clampf(p.y, SOUL_MARGIN, box.size.y - SOUL_MARGIN))


# ════════════════════════════════════════
#  NETWORK INPUT (called by battle_core.gd)
# ════════════════════════════════════════
func add_remote_hazard(data: Dictionary) -> void:
	_spawn_hazard(data)


func set_remote_soul(pos: Vector2) -> void:
	remote_soul_pos = pos


# Jamal's car, steered on the other screen.
func set_remote_object(id: String, pos: Vector2, rot: float) -> void:
	var h = _by_id.get(id)
	if h and is_instance_valid(h):
		h.pos = pos
		h.rot = rot


func remote_round_ended() -> void:
	remote_ended = true


# The defender's screen reports what happened; the attacker shows it.
func show_remote_event(kind: String, value: float) -> void:
	match kind:
		"hit":
			var lost := hp - int(value)
			hp = int(value)
			_popup(str(lost) if lost > 0 else "HIT", Color(1, 0.25, 0.25))
			# Blink like on the defender's screen: whatever flies through now really does nothing.
			# (a beam ticks 1, 1, 1 with almost no pause — see TICK_IFRAMES)
			iframes = TICK_IFRAMES if lost <= 1 else HUMAN_IFRAMES
		"miss":
			stamina = value
			iframes = MISS_IFRAMES
			_popup("MISS", Color(0.55, 0.85, 1.0))
		"blink":
			_afterimage(soul_pos)
			blink_phase = BLINK_PHASE
			stamina = value
		"dead":
			hp = 0
			_popup("...", Color.WHITE)
		"belly":
			_show_belly()
		"shield":
			shield_dir = SHIELD_DIRS[clampi(int(value), 0, 3)]
		"shieldbreak":
			shield_broken = true
			_popup("ЩИТ СЛОМАН", Color(1.0, 0.6, 0.2))
			_set_soul_mode("normal")   # the defender's soul position keeps coming in as usual
		_:
			if kind.begins_with("block:"):
				var h = _by_id.get(kind.trim_prefix("block:"))
				if h and is_instance_valid(h):
					h.block()
					if not h.heavy:
						_popup("БЛОК", Color(0.5, 1.0, 0.5))


# ════════════════════════════════════════
#  HAZARDS
# ════════════════════════════════════════
func _spawn_hazard(data: Dictionary) -> PvpHazard:
	if data.get("kind", "") == "mode":
		_set_soul_mode(data.get("mode", "normal"))  # not a hazard: Jamal switched the soul
		return null
	var h := PvpHazard.new()
	h.setup(data)
	(arena if h.needs_clip() else fx).add_child(h)
	hazards.append(h)
	if h.hid != "":
		_by_id[h.hid] = h
	return h


func _set_soul_mode(new_mode: String) -> void:
	soul_mode = new_mode
	if new_mode == "green":
		soul_pos = box.size / 2.0
		remote_soul_pos = soul_pos
		shield_dir = Vector2.UP
		shield_broken = false
		if defender == "human":
			soul.frame = GREEN_FRAME
		if hint_label and control_defender:
			hint_label.text = "ЗЕЛЁНАЯ ДУША\nСтрелки — повернуть щит.\nОтбивай стрелы!"
	else:
		if defender == "human":
			soul.frame = 0
		if hint_label and control_defender:
			hint_label.text = "Стрелки — движение\nЩит сломан — уворачивайся!"
	if _green_view:
		_green_view.visible = new_mode == "green"
		_green_view.queue_redraw()


# An attack just landed: shake the battle screen and play its sound.
func _on_strike(kind: String) -> void:
	if SHAKE.has(kind) and get_parent() and get_parent().has_method("_shake_screen"):
		get_parent()._shake_screen(SHAKE[kind][0], SHAKE[kind][1])
	var sfx_path: String = SFX.get(kind, JAMAL_SFX.get(kind, ""))
	if sfx_path == "":
		return
	var now := Time.get_ticks_msec()
	if now - int(_sound_last.get(kind, -100000)) < 500:
		return  # e.g. a rain of bottles: one sound every half second is enough
	_sound_last[kind] = now
	if not _sounds.has(kind):
		_sounds[kind] = null
		for ext in [".ogg", ".wav", ".mp3"]:
			if ResourceLoader.exists(sfx_path + ext):
				_sounds[kind] = load(sfx_path + ext)
				break
	if _sounds[kind]:
		var player := AudioStreamPlayer.new()
		player.stream = _sounds[kind]
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()


func _cleanup_hazards() -> void:
	for h in hazards.duplicate():
		if h.is_done():
			hazards.erase(h)
			h.queue_free()


# ════════════════════════════════════════
#  VISUALS & HUD
# ════════════════════════════════════════
func _build() -> void:
	arena = Control.new()
	arena.position = box.position
	arena.size = box.size
	arena.clip_contents = true
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.z_index = 18
	add_child(arena)

	fx = Node2D.new()
	fx.position = box.position
	fx.z_index = 19
	add_child(fx)

	soul = Sprite2D.new()
	soul.z_index = 2
	var path: String = SOUL_TEXTURES[defender]
	if ResourceLoader.exists(path):
		soul.texture = load(path)
		if defender == "human":
			soul.hframes = 8  # sheet of soul states; frame 0 is the plain heart
	arena.add_child(soul)

	draw_preview = Line2D.new()
	draw_preview.width = 2.0
	draw_preview.visible = false
	draw_preview.z_index = 3
	arena.add_child(draw_preview)

	# Jamal's belly block: a piece of belly over the soul.
	if jamal and defender == "sans" and ResourceLoader.exists(BELLY_TEX):
		_belly_sprite = Sprite2D.new()
		_belly_sprite.texture = load(BELLY_TEX)
		_belly_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_belly_sprite.z_index = 4
		_belly_sprite.visible = false
		arena.add_child(_belly_sprite)

	# Green soul: a ring around the pinned soul and the shield.
	_green_view = GreenView.new()
	_green_view.round = self
	_green_view.z_index = 4
	_green_view.visible = false
	_green_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	arena.add_child(_green_view)

	# Time left: a thin bar just above the box.
	timer_bar = ColorRect.new()
	timer_bar.color = Color(1, 1, 1, 0.8)
	timer_bar.position = box.position + Vector2(0, -12)
	timer_bar.size = Vector2(box.size.x, 4)
	timer_bar.z_index = 18
	timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(timer_bar)

	var second: String = GameManager.second_player_title()  # САНС, or ДЖАМАЛ in the secret mode
	var att_title := "АТАКУЕТ: " + ("ЧЕЛОВЕК" if attacker == "human" else second)
	var def_title := "ЗАЩИЩАЕТСЯ: " + ("ЧЕЛОВЕК" if defender == "human" else second)
	var att_color := PvpAttacks.HUMAN_COLOR if attacker == "human" else Color("9fd8ff")

	# Attacker panel — left of the box.
	var left := box.position.x - 330.0
	_label(att_title, Vector2(left, box.position.y), 18, att_color)
	if jamal_attack:
		# Jamal has no energy: one attack for the whole round.
		legend = _label(jamal_attack.legend(), Vector2(left, box.position.y + 30), 15, Color(0.85, 0.85, 0.85))
	elif control_attacker:
		energy_bar = _bar(Vector2(left, box.position.y + 28), Vector2(300, 14), att_color, ENERGY_MAX)
		legend = _label("", Vector2(left, box.position.y + 50), 15, Color(0.85, 0.85, 0.85))
		var lines := []
		for slot in ["Q", "W", "E", "R"]:
			lines.append("%s  %s  (%d)" % [slot, PvpAttacks.slot_name(attacker, slot), PvpAttacks.cost(attacker, slot)])
		lines.append("ЛКМ  %s — зажми и веди" % PvpAttacks.slot_name(attacker, "DRAW"))
		lines.append("Q W E R бьют туда, где МЫШЬ")
		if attacker == "human":
			for slot in ["A", "D"]:
				lines.append("%s  Палка: %s  (%d)" % [slot, PvpAttacks.slot_name(attacker, slot).to_lower(),
					PvpAttacks.cost(attacker, slot)])
		legend.text = "\n".join(lines)
	else:
		_label("* Уворачивайся!", Vector2(left, box.position.y + 28), 16, Color(0.85, 0.85, 0.85))

	if control_attacker:
		mouse_hint = MouseHint.new()
		mouse_hint.font = font
		add_child(mouse_hint)
		_update_mouse_hint()

	# Defender panel — right of the box.
	var right := box.end.x + 30.0
	_label(def_title, Vector2(right, box.position.y), 18, Color.WHITE)
	var shows_hp := defender == "human" or _jamal_defends()
	var bar_col := Color("ffe24a") if shows_hp else Color("4fb3ff")
	defender_bar = _bar(Vector2(right, box.position.y + 28), Vector2(220, 14), bar_col,
		hp_max if shows_hp else stamina_max)
	defender_value = _label("", Vector2(right, box.position.y + 46), 15, Color(0.85, 0.85, 0.85))
	if control_defender:
		var hint := "Стрелки — движение"
		if _jamal_defends():
			hint += " (помедленнее)\nShift — пузо: −75%% урона\n(перезарядка %d с)" % int(BELLY_COOLDOWN)
		elif defender == "sans":
			hint += "\nShift — телепорт (%d)\nПромах по тебе: −%d стамины" % [BLINK_COST, MISS_COST]
		elif jamal:
			hint += "\nСпасайся от Джамала!"
		else:
			hint += "\nГолубые кости — замри:\nони бьют только в движении"
		hint_label = _label(hint, Vector2(right, box.position.y + 72), 15, Color(0.7, 0.7, 0.7))


func _refresh_hud() -> void:
	timer_bar.size.x = box.size.x * (time_left / ROUND_TIME)
	_update_mouse_hint()
	if energy_bar:
		energy_bar.value = energy
	if jamal_attack and legend:
		var text := jamal_attack.legend()
		if legend.text != text:
			legend.text = text
	if defender == "human" or _jamal_defends():
		defender_bar.value = hp
		defender_value.text = "HP  %d / %d" % [hp, hp_max]
	else:
		defender_bar.value = stamina
		defender_value.text = "СТАМИНА  %d / %d" % [roundi(stamina), roundi(stamina_max)]


# What the mouse does right now for the attacker (see mouse_hint.gd).
func _update_mouse_hint() -> void:
	if mouse_hint == null:
		return
	if time_left <= 0.0:
		mouse_hint.hide_hint()
		return
	if jamal_attack == null:
		mouse_hint.set_hint("L", "Q W E R — бьют сюда\nЛКМ — зажми и рисуй", box)
		return
	match jamal_attack.mode:
		"bottles": mouse_hint.set_hint("", "Веди мышью —\nбутылки падают сюда", box)
		_: mouse_hint.hide_hint()   # picking, or an attack without the mouse


func _update_soul_look() -> void:
	var a := 1.0
	if blink_phase > 0.0:
		a = 0.45
	elif iframes > 0.0:
		a = 0.35 if fmod(iframes * 12.0, 2.0) > 1.0 else 1.0
	soul.modulate.a = a
	if _belly_sprite and _belly_sprite.visible:
		_belly_sprite.position = soul_pos + Vector2(0, -2)
	if _green_view and _green_view.visible:
		_green_view.queue_redraw()


func _afterimage(at: Vector2) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = soul.texture
	ghost.hframes = soul.hframes
	ghost.position = at
	ghost.modulate = Color(0.55, 0.85, 1.0, 0.7)
	arena.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ghost.queue_free)


func _popup(text: String, color: Color) -> void:
	var lbl := _label(text, box.position + soul_pos + Vector2(-16, -30), 18, color)
	lbl.z_index = 40
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 18, 0.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.25)
	tw.tween_callback(lbl.queue_free)


func _flash(node: CanvasItem) -> void:
	if node == null:
		return
	node.modulate = Color(1, 0.3, 0.3)
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color.WHITE, 0.3)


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
	# Percentage off BEFORE sizing: its text would otherwise stretch the bar to ~30 px
	# and cover the labels under it.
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


# Green soul: a ring around the pinned soul, and the shield on the chosen side.
class GreenView extends Node2D:
	const SHIELD_HEIGHT := 26.0
	var round: PvpRound
	var _shield: Texture2D

	func _draw() -> void:
		var c := round.box.size / 2.0
		draw_arc(c, 24.0, 0.0, TAU, 40, Color(0.25, 1.0, 0.35, 0.8), 2.0)
		if round.shield_broken:
			return
		if _shield == null and ResourceLoader.exists(PvpRound.SHIELD_TEX):
			_shield = load(PvpRound.SHIELD_TEX)
		var at := c + round.shield_dir * PvpRound.SHIELD_DISTANCE
		if _shield:
			var k := SHIELD_HEIGHT / _shield.get_height()
			draw_set_transform(at, round.shield_dir.angle(), Vector2(k, k))
			draw_texture(_shield, -_shield.get_size() / 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var side := round.shield_dir.orthogonal() * 13.0
			draw_line(at - side, at + side, Color(0.4, 0.8, 1.0), 4.0)
