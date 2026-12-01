# dust_pile.gd — the small grey pile left where a monster was killed.
# Created by world.gd; drawn in code so it needs no texture.
extends Node2D

const LIGHT := Color("c9c9c9")
const MID := Color("9f9f9f")
const DARK := Color("6f6f6f")

# One entry per 1px row, top to bottom: [left edge, width, colour].
const ROWS := [
	[-2, 4, LIGHT],
	[-4, 8, LIGHT],
	[-6, 11, MID],
	[-7, 14, MID],
	[-8, 16, MID],
	[-9, 18, DARK],
]


func _draw() -> void:
	var y := -ROWS.size()
	for row in ROWS:
		draw_rect(Rect2(row[0], y, row[1], 1), row[2])
		y += 1
	# A few loose specks around the pile.
	draw_rect(Rect2(-12, -1, 1, 1), DARK)
	draw_rect(Rect2(11, -2, 1, 1), MID)
	draw_rect(Rect2(3, -7, 1, 1), LIGHT)
