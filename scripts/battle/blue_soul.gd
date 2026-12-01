# blue_soul.gd — the blue soul's movement: gravity and jumping, in any of 4 directions.
#
# One piece of code for every gravity direction: the maths works along `down`,
# so there are no four copies to keep in sync. Used by the NPC battles
# (battle_core.gd) and by ЛучеДжамал (luche_round.gd), which also uses
# step_platforms() for the climb over falling platforms.
#
#   - The arrow pointing away from the floor jumps. Hold it for a high jump,
#     let go early for a short hop (the rise is cut once).
#   - A jump pressed a moment before landing still counts (JUMP_BUFFER),
#     and one pressed just after walking off an edge too (COYOTE).
#   - No invisible ceiling in the air: the soul flies a normal arc and only
#     stops at the box wall.
#   - The other arrows move along the floor (left/right for up/down gravity,
#     up/down for left/right gravity) — always in screen directions.
class_name BlueSoul
extends RefCounted

const GRAVITY := 1000.0       # px/s²
const JUMP_CUT := 0.4         # letting go while rising keeps this much of the speed
const MAX_FALL := 480.0
const COYOTE := 0.08          # s after leaving the floor when a jump still works
const JUMP_BUFFER := 0.12     # s a jump pressed in the air is remembered
const SLAM_SPEED := 900.0     # a slam throws the soul at the floor this fast

var jump_speed := 330.0       # px/s at take-off: 330 ≈ 55 px high with the key held
var down := Vector2.DOWN      # gravity direction: DOWN, UP, LEFT or RIGHT
var fall_speed := 0.0         # speed along `down` (negative = going up)
var on_floor := false
var _coyote := 0.0
var _buffer := 0.0
var _jump_was_held := false
var _cut_done := true


func set_gravity(dir: Vector2) -> void:
	down = dir
	fall_speed = 0.0
	on_floor = false


# Thrown at the floor (a monster's slam attack).
func slam() -> void:
	fall_speed = SLAM_SPEED


# Jump start / short-hop cut / gravity, the same for every kind of floor.
func _vertical(jump_held: bool, delta: float) -> void:
	if jump_held and not _jump_was_held:
		_buffer = JUMP_BUFFER
	_jump_was_held = jump_held
	_buffer = maxf(0.0, _buffer - delta)
	_coyote = COYOTE if on_floor else maxf(0.0, _coyote - delta)
	if _buffer > 0.0 and _coyote > 0.0:
		fall_speed = -jump_speed
		_buffer = 0.0
		_coyote = 0.0
		_cut_done = false
		on_floor = false
	if fall_speed < 0.0 and not jump_held and not _cut_done:
		fall_speed *= JUMP_CUT          # short hop
		_cut_done = true
	fall_speed = minf(fall_speed + GRAVITY * delta, MAX_FALL)


# One frame inside a box. `p` is the soul centre, kept inside [lo, hi]. `input` is
# the arrow keys as a vector (x: left/right, y: up/down). Returns the new position.
func step(p: Vector2, lo: Vector2, hi: Vector2, input: Vector2, side_speed: float, delta: float) -> Vector2:
	_vertical(input.dot(-down) > 0.5, delta)

	# Along gravity: from the ceiling (smallest) to the floor (largest).
	var floor_at := maxf(lo.dot(down), hi.dot(down))
	var ceil_at := minf(lo.dot(down), hi.dot(down))
	var along := p.dot(down) + fall_speed * delta
	on_floor = false
	if along >= floor_at:
		along = floor_at
		fall_speed = 0.0
		on_floor = true
	elif along <= ceil_at:
		along = ceil_at
		fall_speed = maxf(fall_speed, 0.0)  # bumped the top: start falling

	# Across gravity: the other arrows, in screen directions.
	var vertical := absf(down.y) > 0.5
	var side_dir := Vector2.RIGHT if vertical else Vector2.DOWN
	var side_input := input.x if vertical else input.y
	var across := p.dot(side_dir) + side_input * side_speed * delta

	var out := down * along + side_dir * across
	return Vector2(clampf(out.x, lo.x, hi.x), clampf(out.y, lo.y, hi.y))


# One frame on one-way platforms (gravity down; no floor under them — you can fall).
# `tops`: Array of Rect2, each platform's top surface (position.y = where feet stand).
# `carry`: how far the platforms moved down this frame; standing on one rides along.
# `feet`: distance from the soul centre to its feet. Falling through the bottom is
# up to the caller to notice.
func step_platforms(p: Vector2, lo_x: float, hi_x: float, tops: Array, input: Vector2,
		side_speed: float, delta: float, carry: float, feet: float) -> Vector2:
	if on_floor:
		p.y += carry
	_vertical(input.y < -0.5, delta)
	var prev_feet := p.y + feet
	p.y += fall_speed * delta
	p.x = clampf(p.x + input.x * side_speed * delta, lo_x, hi_x)
	on_floor = false
	if fall_speed >= 0.0:
		for r in tops:
			var top: float = r.position.y
			if p.x >= r.position.x - feet * 0.5 and p.x <= r.end.x + feet * 0.5 \
					and prev_feet <= top + carry + 1.0 and p.y + feet >= top:
				p.y = top - feet
				fall_speed = 0.0
				on_floor = true
				break
	return p
