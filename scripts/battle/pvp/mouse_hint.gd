# mouse_hint.gd — "this attack is aimed with the MOUSE" hint, on the attacker's screen only.
#
# A crosshair under the cursor (only inside the box), a small drawn mouse next to
# it with the button to press blinking, and a short caption. Whenever the hint
# changes (a new attack was picked, a new phase began) it first plays big under
# the box for PULSE_TIME seconds, so the player can't miss it.
#
#   set_hint("L", "ЛКМ — нож", box_rect)    buttons: "L", "R", "LR", or "" (just move the mouse)
#   hide_hint()
class_name MouseHint
extends Node2D

const PULSE_TIME := 2.6
const COLOR_LIT := Color(1.0, 0.9, 0.2)
const COLOR_BODY := Color(0.08, 0.08, 0.1, 0.92)
const COLOR_LINE := Color(1, 1, 1, 0.95)
const ICON := Vector2(14, 20)            # the mouse's size at scale 1

var font: Font
var area := Rect2()                      # in the parent's coordinates
var buttons := ""
var caption := ""
var reticle := true
var shown := false
var _pulse := 0.0
var _t := 0.0


func _ready() -> void:
	z_index = 40
	if font == null:
		font = ThemeDB.fallback_font


func set_hint(btns: String, text: String, rect: Rect2, with_reticle := true) -> void:
	area = rect
	reticle = with_reticle
	if shown and btns == buttons and text == caption:
		return
	buttons = btns
	caption = text
	shown = true
	_pulse = PULSE_TIME
	queue_redraw()


func hide_hint() -> void:
	if shown:
		shown = false
		queue_redraw()


func pulsing() -> bool:
	return shown and _pulse > 0.0


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta)
	if shown:
		queue_redraw()


func _draw() -> void:
	if not shown:
		return
	var m := get_local_mouse_position()
	var inside := area.has_point(m)
	if reticle and inside:
		var c := Color(1.0, 0.35, 0.3, 0.9)
		draw_arc(m, 9.0, 0.0, TAU, 24, c, 1.5)
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(m + d * 5.0, m + d * 13.0, c, 1.5)

	# Big version in the middle of the box right after the hint changes.
	if _pulse > 0.0:
		var a := clampf(_pulse / 0.5, 0.0, 1.0)     # fades out over the last half second
		var s := 3.0
		var size := ICON * s
		var text_w := _text_width(caption, 22)
		var total_w := size.x + 16.0 + text_w
		# Under the box (so it never hides the soul); a tall area has no room there → near its top.
		var y := area.end.y + 24.0
		if y + size.y + 12.0 > get_viewport_rect().size.y:
			y = area.position.y + 96.0
		var o := Vector2(area.get_center().x - total_w / 2.0, y)
		draw_rect(Rect2(o - Vector2(14, 12), Vector2(total_w + 28, size.y + 24)), Color(0, 0, 0, 0.75 * a))
		_draw_mouse(o, s, a)
		_draw_text(o + Vector2(size.x + 16.0, size.y / 2.0 - _text_height(caption, 22) / 2.0), caption, 22, Color(1, 1, 1, a))

	# Small version that follows the cursor.
	var small_a := 0.95 if inside else 0.6
	var o2 := m + Vector2(16, 14)
	_draw_mouse(o2, 1.2, small_a)
	var tp := o2 + Vector2(ICON.x * 1.2 + 6.0, 0.0)
	var w := _text_width(caption, 13)
	var h := _text_height(caption, 13)
	draw_rect(Rect2(tp - Vector2(3, 2), Vector2(w + 6, h + 4)), Color(0, 0, 0, 0.55 * small_a))
	_draw_text(tp, caption, 13, Color(1, 1, 1, small_a))


# o — top-left corner, s — scale, a — alpha.
func _draw_mouse(o: Vector2, s: float, a: float) -> void:
	var size := ICON * s
	var r := int(round(6.0 * s))
	var body := StyleBoxFlat.new()
	body.bg_color = Color(COLOR_BODY, COLOR_BODY.a * a)
	body.border_color = Color(COLOR_LINE, a)
	body.set_border_width_all(maxi(1, int(round(1.2 * s))))
	body.set_corner_radius_all(r)
	draw_style_box(body, Rect2(o, size))

	var blink := fmod(_t * 3.0, 1.0) < 0.6
	var bw := maxf(1.0, 1.2 * s)
	var btn_h := size.y * 0.42
	for side in ["L", "R"]:
		if side in buttons and blink:
			var lit := StyleBoxFlat.new()
			lit.bg_color = Color(COLOR_LIT, a)
			if side == "L":
				lit.corner_radius_top_left = r
				draw_style_box(lit, Rect2(o + Vector2(bw, bw), Vector2(size.x / 2.0 - bw, btn_h - bw)))
			else:
				lit.corner_radius_top_right = r
				draw_style_box(lit, Rect2(o + Vector2(size.x / 2.0, bw), Vector2(size.x / 2.0 - bw, btn_h - bw)))
	# the split between the buttons and the line under them
	draw_line(o + Vector2(size.x / 2.0, 0), o + Vector2(size.x / 2.0, btn_h), Color(COLOR_LINE, a), bw)
	draw_line(o + Vector2(0, btn_h), o + Vector2(size.x, btn_h), Color(COLOR_LINE, a), bw)
	if buttons == "":
		# no button: arrows around the mouse = "just move it"
		var c := Color(COLOR_LIT, a)
		var mid := o + size / 2.0
		var off := 0.5 * s * (1.0 + 0.4 * sin(_t * 6.0))
		for d in [Vector2.LEFT, Vector2.RIGHT]:
			var tip: Vector2 = mid + d * (size.x / 2.0 + 7.0 * s + off * 4.0)
			var back: Vector2 = tip - d * 4.0 * s
			draw_line(back + Vector2(0, -3.0 * s), tip, c, bw)
			draw_line(back + Vector2(0, 3.0 * s), tip, c, bw)


func _draw_text(pos: Vector2, text: String, size: int, color: Color) -> void:
	var line_h := font.get_height(size)
	var y := pos.y + font.get_ascent(size)
	for line in text.split("\n"):
		draw_string_outline(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, color.a))
		draw_string(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		y += line_h


func _text_width(text: String, size: int) -> float:
	var w := 0.0
	for line in text.split("\n"):
		w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return w


func _text_height(text: String, size: int) -> float:
	return font.get_height(size) * text.split("\n").size()
