# attack_target.gd — the target board behind the FIGHT timing bar.
#
# Nested lens shapes around the centre line: the closer the bar stops to the centre,
# the brighter the zone and the bigger the hit. The zone widths match the damage
# thresholds in battle_core.gd (_execute_attack_hit): 16 / 45 / 100 px from the centre.
extends Node2D

const ZONES := [            # [half width px, colour] — outermost first
	[-1.0, Color(0.16, 0.16, 0.18)],    # -1 = fills the whole board: weak hit
	[100.0, Color(0.22, 0.34, 0.24)],   # ok
	[45.0, Color(0.36, 0.58, 0.38)],    # good
	[16.0, Color(0.92, 0.9, 0.55)],     # critical
]
const SEGMENTS := 40

var rect := Rect2()          # the board, in the parent's coordinates
var center_x := 0.0


func setup(board: Rect2, centre: float) -> void:
	rect = board
	center_x = centre
	queue_redraw()


func _draw() -> void:
	if rect.size == Vector2.ZERO:
		return
	var cy := rect.get_center().y
	var half_h := rect.size.y * 0.5
	for zone in ZONES:
		var half_w: float = zone[0]
		if half_w < 0.0:
			half_w = maxf(center_x - rect.position.x, rect.end.x - center_x)
		draw_colored_polygon(_lens(center_x, cy, half_w, half_h), zone[1])
	draw_polyline(_lens(center_x, cy, maxf(center_x - rect.position.x, rect.end.x - center_x), half_h, true),
		Color(1, 1, 1, 0.5), 2.0)


# A lens (pointed ellipse) centred on (cx, cy).
static func _lens(cx: float, cy: float, half_w: float, half_h: float, closed := false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in SEGMENTS + 1:
		var a := PI * i / SEGMENTS
		pts.append(Vector2(cx - cos(a) * half_w, cy - sin(a) * half_h))
	for i in range(1, SEGMENTS):
		var a := PI * i / SEGMENTS
		pts.append(Vector2(cx + cos(a) * half_w, cy + sin(a) * half_h))
	if closed:
		pts.append(pts[0])
	return pts
