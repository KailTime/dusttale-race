# minimap.gd — the minimap (top right) and the big map (M).
#
# The Human knows the Ruins: the whole map is shown.
# Sans does not: only the rooms he has already been to (GameManager.sans_known_rooms).
# On the big map Sans can pick one of those rooms and teleport there for stamina.
#
# Where each room is on the map is set per room: RoomBase.map_rect (inspector),
# in the pixels of sprites/ui/ruins_map.png. world.gd adds this node to the World.
extends CanvasLayer

const MAP_TEX := "res://sprites/ui/ruins_map.png"
const MAP_AREA := Rect2(18, 16, 410, 110)  # the part of the picture that has rooms on it
const MINI_SIZE := Vector2(220, 120)       # small window on screen, px
const MINI_ZOOM := 2.0
const BIG_ZOOM := 2.6
const TELEPORT_COST := 25.0                # Sans's stamina per map teleport
const FONT_PATH := "res://fonts/DeterminationMono.otf"
const C_YELLOW := Color(1.0, 0.92, 0.016)
const C_CURSOR := Color(0.4, 0.85, 1.0)
const C_HUMAN := Color(1.0, 0.2, 0.2)
const C_SANS := Color(0.55, 0.8, 1.0)

var world: Node
var tex: Texture2D
var font: Font
var big_open := false
var cursor_room := ""
var t := 0.0

var _mini_frame: Panel
var _mini: MapView
var _big_root: Control
var _big: MapView
var _title: Label
var _info: Label


func _ready() -> void:
	layer = 11
	world = get_parent()
	if ResourceLoader.exists(MAP_TEX):
		tex = load(MAP_TEX)
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)

	_mini_frame = _frame(Rect2(Vector2(1152 - MINI_SIZE.x - 16, 12), MINI_SIZE + Vector2(8, 8)))
	add_child(_mini_frame)
	_mini = MapView.new()
	_mini.map = self
	_mini.position = Vector2(4, 4)
	_mini.size = MINI_SIZE
	_mini_frame.add_child(_mini)

	_big_root = Control.new()
	_big_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_root.visible = false
	add_child(_big_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_root.add_child(dim)
	var big_size := MAP_AREA.size * BIG_ZOOM
	var big_frame := _frame(Rect2(Vector2((1152 - big_size.x) / 2.0 - 4, 170), big_size + Vector2(8, 8)))
	_big_root.add_child(big_frame)
	_big = MapView.new()
	_big.map = self
	_big.big = true
	_big.position = Vector2(4, 4)
	_big.size = big_size
	big_frame.add_child(_big)
	_title = _label(Vector2(0, 110), 30, C_YELLOW)
	_info = _label(Vector2(0, 472), 20, Color(0.85, 0.85, 0.85))   # under the big map (it is 110 * 2.6 tall)

	GameManager.sans_map_changed.connect(_redraw)


# Whose map this screen shows.
func viewer() -> String:
	return "human" if GameManager.controlled_player == GameManager.PlayerType.HUMAN else "sans"


func current_room() -> String:
	return GameManager.world_state[viewer()].get("room", "")


func rooms() -> Dictionary:
	return world.room_map_rects() if world and world.has_method("room_map_rects") else {}


func is_shown(room: String) -> bool:
	return viewer() == "human" or GameManager.is_room_known_to_sans(room)


func _process(delta: float) -> void:
	t += delta
	_mini_frame.visible = not big_open
	if big_open:
		_big_input()
	elif Input.is_action_just_pressed("map") and _can_open():
		_open_big()
	_redraw()


func _redraw() -> void:
	if _mini:
		_mini.queue_redraw()
	if _big and big_open:
		_big.queue_redraw()


func _can_open() -> bool:
	if not get_tree().get_nodes_in_group("battle_core").is_empty():
		return false
	var p = _player()
	return p != null and not p.menu_open


func _player() -> Node:
	if world == null:
		return null
	return world.get_node_or_null("Players/Human" if viewer() == "human" else "Players/Sans")


# ════════════════════════════════════════
#  BIG MAP
# ════════════════════════════════════════
func _open_big() -> void:
	big_open = true
	_big_root.visible = true
	var p = _player()
	if p:
		p.menu_open = true
	cursor_room = current_room()
	_title.text = "КАРТА РУИН"
	_refresh_info("")


func _close_big() -> void:
	big_open = false
	_big_root.visible = false
	var p = _player()
	if p:
		p.menu_open = false


# While the big map is open, Z / X must not reach chests and save points.
func _input(event: InputEvent) -> void:
	if big_open and (event.is_action("interact") or event.is_action("run")):
		get_viewport().set_input_as_handled()


func _big_input() -> void:
	if Input.is_action_just_pressed("map") or Input.is_action_just_pressed("run"):
		_close_big()
		return
	if viewer() != "sans":
		if Input.is_action_just_pressed("interact"):
			_close_big()
		return
	# Sans: pick one of the rooms he knows.
	var known := _known_rooms_in_order()
	if known.is_empty():
		return
	var i := known.find(cursor_room)
	if Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_down"):
		cursor_room = known[(i + 1) % known.size()]
		_refresh_info("")
	elif Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_up"):
		cursor_room = known[(i - 1 + known.size()) % known.size()]
		_refresh_info("")
	elif Input.is_action_just_pressed("interact"):
		_try_teleport()


func _known_rooms_in_order() -> Array:
	var list := []
	var rects := rooms()
	for room in rects:
		if GameManager.is_room_known_to_sans(room):
			list.append(room)
	list.sort_custom(func(a, b): return rects[a].position.x < rects[b].position.x or (rects[a].position.x == rects[b].position.x and rects[a].position.y > rects[b].position.y))
	return list


func _try_teleport() -> bool:
	if cursor_room == current_room():
		_refresh_info("* Ты уже здесь.")
		return false
	var s = GameManager.get_sans()
	if s.get("stamina", 0.0) < TELEPORT_COST:
		_refresh_info("* Не хватает стамины (нужно %d)." % int(TELEPORT_COST))
		return false
	GameManager.use_stamina(TELEPORT_COST)
	var target := cursor_room
	_close_big()
	world.teleport_to_room(world.get_node("Players/Sans"), "sans", target)
	return true


func _refresh_info(note: String) -> void:
	var lines := []
	if viewer() == "sans":
		lines.append("Санс помнит только комнаты, где уже был.")
		lines.append("Стрелки — выбрать комнату   Z — телепорт (−%d стамины)   M / X — закрыть" % int(TELEPORT_COST))
	else:
		lines.append("M / X — закрыть")
	if note != "":
		lines.append(note)
	_info.text = "\n".join(lines)


# ════════════════════════════════════════
#  HELPERS
# ════════════════════════════════════════
func _frame(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(pos: Vector2, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = Vector2(1152, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font:
		lbl.add_theme_font_override("font", font)
	_big_root.add_child(lbl)
	return lbl


# One map window: the small one follows the current room, the big one shows everything.
class MapView extends Control:
	var map
	var big := false

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		if map == null or map.tex == null:
			return
		var zoom: float = map.BIG_ZOOM if big else map.MINI_ZOOM
		var rects: Dictionary = map.rooms()
		var here: String = map.current_room()
		var view := size / zoom                       # map pixels that fit in the window
		var origin: Vector2 = map.MAP_AREA.position
		if not big:
			var center: Vector2 = rects[here].get_center() if rects.has(here) else map.MAP_AREA.get_center()
			origin = center - view / 2.0
			origin.x = clampf(origin.x, map.MAP_AREA.position.x, maxf(map.MAP_AREA.position.x, map.MAP_AREA.end.x - view.x))
			origin.y = clampf(origin.y, map.MAP_AREA.position.y - 10.0, maxf(map.MAP_AREA.position.y, map.MAP_AREA.end.y - view.y))
		if map.viewer() == "human":
			draw_texture_rect_region(map.tex, Rect2(Vector2.ZERO, view * zoom), Rect2(origin, view))
		else:
			for room in rects:
				if GameManager.is_room_known_to_sans(room):
					var r: Rect2 = rects[room]
					draw_texture_rect_region(map.tex, Rect2((r.position - origin) * zoom, r.size * zoom), r)
		# Sans choosing where to teleport
		if big and map.viewer() == "sans" and rects.has(map.cursor_room):
			var c: Rect2 = rects[map.cursor_room]
			draw_rect(Rect2((c.position - origin) * zoom - Vector2(3, 3), c.size * zoom + Vector2(6, 6)), map.C_CURSOR, false, 2.0)
		# "Помеченная карта" in the bag: this round's save points, a little star in their room
		if "marked_map" in GameManager.world_state[map.viewer()].get("inventory", []) and map.world:
			for sp in map.world.round_layout.get("savepoints", []):
				if rects.has(sp[0]):
					var c: Vector2 = (rects[sp[0]].get_center() - origin) * zoom
					var r := 3.0 if not big else 5.0
					draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.6), c + Vector2(r, 0),
						c + Vector2(0, r * 1.6), c + Vector2(-r, 0)]), map.C_YELLOW)
		# where I am: a blinking frame and my soul colour in the middle
		if rects.has(here):
			var r: Rect2 = rects[here]
			var a := 0.55 + 0.45 * absf(sin(map.t * 4.0))
			var box := Rect2((r.position - origin) * zoom - Vector2(1, 1), r.size * zoom + Vector2(2, 2))
			draw_rect(box, Color(map.C_YELLOW, a), false, 2.0)
			var soul_col: Color = map.C_HUMAN if map.viewer() == "human" else map.C_SANS
			draw_circle(box.get_center(), 3.0 if not big else 4.0, soul_col)
