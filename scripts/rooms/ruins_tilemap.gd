@tool
# ruins_tilemap.gd — the TileMapLayer of a room painted with Ruins tiles.
#
# HOW TO DRAW A ROOM (tileset: resources/tilesets/ruins_tileset.tres, 20×20 tiles)
#   1. Select the room's TileMapLayer, open the TileMap panel at the bottom.
#   2. Paint walls (3 tiles tall, the bottom row has the dark base) and floor.
#      Several tiles that belong together (vines 4×3, window 2×3, doorway 2×3,
#      leaves 3×3, water 2×3, bridge 2×3): drag a rectangle over them in the
#      atlas and paint them as one block.
#   3. The purple frame around the room draws ITSELF (around every painted cell,
#      also in the editor) — never paint it by hand.
#   4. Exits: put an "exit floor" tile (top row, last tile) where the room is left
#      through a door, and the door (Area2D + door.gd) on it. No frame is drawn
#      past an exit tile, so the floor runs out into the dark like in the originals
#      (an invisible solid tile behind it stops anyone walking off into the dark).
#   New room: copy scenes/rooms/_RoomTemplate_Tiles.tscn.
#
# Atlas (sprites/ruins/tiles/ruins_tiles.png), by row:
#   0  floor · light path + its 4 rounded corners · cracked floor · floor plate ·
#      groove (3) · exit floor
#   1-3  walls, top / middle / bottom: light bricks (3), big vine 4×3, thin vine,
#        dark bricks (3), window 2×3, wall plaque, thin vine (dark), dark bricks
#   4-6  doorway 2×3 · leaves 3×3 · water 2×3 · bridge 2×3
#
# Collision comes with the tiles: walls, water and the frame are solid, floor is
# not. So a painted room needs no Walls/FloorOutline (keep Walls for extra blocks).
extends TileMapLayer

const FRAME_SOURCE := 1
const MAIN_SOURCE := 0
## Atlas tiles of MAIN_SOURCE that do not get a frame on their far side.
const EXIT_TILES: Array[Vector2i] = [Vector2i(15, 0)]
# Bit order of the frame atlas: tile (mask % 16, mask / 16).
const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]

var _frame: TileMapLayer
var _queued := false


func _ready() -> void:
	_frame = TileMapLayer.new()
	_frame.name = "Frame"
	add_child(_frame, false, Node.INTERNAL_MODE_BACK)   # internal: never saved in the scene
	changed.connect(_queue_rebuild)
	rebuild_frame()


func _queue_rebuild() -> void:
	if _queued:
		return
	_queued = true
	rebuild_frame.call_deferred()


func rebuild_frame() -> void:
	_queued = false
	if _frame == null:
		return
	_frame.tile_set = tile_set
	_frame.clear()
	if tile_set == null:
		return
	var room := {}
	for cell in get_used_cells():
		room[cell] = true
	var todo := {}
	for cell in room:
		if _is_exit(cell):
			continue
		for d in DIRS:
			if not room.has(cell + d):
				todo[cell + d] = true
	for cell in todo:
		var mask := 0
		for i in DIRS.size():
			if room.has(cell + DIRS[i]):
				mask |= 1 << i
		_frame.set_cell(cell, FRAME_SOURCE, Vector2i(mask % 16, mask / 16))
	# Past an exit: an invisible solid tile (frame tile 0), so nobody walks off into
	# the dark if the door does not fire.
	for cell in room:
		if not _is_exit(cell):
			continue
		for i in [0, 2, 4, 6]:
			var past: Vector2i = cell + DIRS[i]
			if not room.has(past) and not todo.has(past):
				_frame.set_cell(past, FRAME_SOURCE, Vector2i.ZERO)


func _is_exit(cell: Vector2i) -> bool:
	return get_cell_source_id(cell) == MAIN_SOURCE and get_cell_atlas_coords(cell) in EXIT_TILES
