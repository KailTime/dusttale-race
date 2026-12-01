# z_prompt.gd — the "press Z" circle of Sans's bone attack.
#
# An outer ring shrinks onto the button; press Z when they meet.
# The battle asks `result_for_press()` when Z is pressed, and checks `expired()`.
extends Node2D

const RADIUS := 16.0          # the button
const RING_START := 44.0      # where the shrinking ring starts
const WINDOW := 0.13          # seconds around the perfect moment that still count

var duration := 0.55          # time for the ring to reach the button
var t := 0.0
var font: Font
var state := ""               # "" while waiting, then "hit" or "miss"
var _done_t := 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


# Pressed now: did it land?
func result_for_press() -> String:
	return "hit" if absf(t - duration) <= WINDOW else "miss"


# Too late: the moment has passed.
func expired() -> bool:
	return t > duration + WINDOW


func finish(result: String) -> void:
	state = result
	_done_t = t


func _draw() -> void:
	var col := Color.WHITE
	if state == "hit":
		col = Color(0.4, 1.0, 0.5)
	elif state == "miss":
		col = Color(1.0, 0.35, 0.35)
	var fade := 1.0 if state == "" else clampf(1.0 - (t - _done_t) / 0.25, 0.0, 1.0)
	draw_circle(Vector2.ZERO, RADIUS, Color(0, 0, 0, 0.85 * fade))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(col, fade), 2.0)
	if state == "":
		var k := clampf(t / duration, 0.0, 1.2)
		var r := lerpf(RING_START, RADIUS, minf(k, 1.0))
		var ring_col := Color(1.0, 0.92, 0.2) if absf(t - duration) <= WINDOW else Color(1, 1, 1, 0.7)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, ring_col, 2.0)
	if font:
		draw_string(font, Vector2(-6, 7), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(col, fade))
