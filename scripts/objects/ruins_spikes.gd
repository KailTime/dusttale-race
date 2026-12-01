# ruins_spikes.gd — spikes in the floor of the Ruins.
#
# Raised: nobody walks over them (they are a wall). Lowered: flat, walk freely.
# A RuinsSwitch with the same `group` lowers them (scripts/objects/ruins_switch.gd).
#
# HOW TO USE
#   Drop scenes/objects/RuinsSpikes.tscn into a room's Objects. Its position is the
#   TOP-LEFT corner; `size_tiles` is how many 20×20 tiles it covers (e.g. 3×2).
#   Give it a `group` name ("bridge", "door1"...) and give the switch the same one.
#   Several spike strips can share one group: one switch lowers all of them.
#
# State is shared through GameManager (both players see the same spikes; a rollback
# raises them again). If spikes come up under a player, the player is pushed off.
#
# FAKE SPIKES (`fake` on): they look raised, but they are not a wall. The tile someone
# steps on sinks under their feet and comes back up after they leave (or stays down
# with `fake_stay_down`). Switches do not drive them. Mix them with real spikes to
# hide a path that only looks blocked.
class_name RuinsSpikes
extends StaticBody2D

const TILE := 20
const TEX_UP := preload("res://sprites/objects/ruins/spikes_up.png")
const TEX_DOWN := preload("res://sprites/objects/ruins/spikes_down.png")
const PUSH_MARGIN := 10.0        # px past the edge a pushed-off player ends up
const FEET_OFFSET := Vector2(0, 15)   # the players' collision box (14×8) under their sprite
const FEET_SIZE := Vector2(14, 8)
const FAKE_RISE_DELAY := 0.35    # s a fake tile stays down after the player has left it

@export var size_tiles := Vector2i(1, 1):
	set(v):
		size_tiles = Vector2i(maxi(1, v.x), maxi(1, v.y))
		_rebuild()
## Spikes and switches with the same group work together (inside this room).
## Several groups joined with "+" ("plate1+plate2+plate3"): the spikes go down
## only while ALL of those switches are pressed.
@export var group := "spikes"
## Driven by switches of ANOTHER room (e.g. "Room_05"): the same spikes drawn on
## both sides of a doorway. Empty = this room.
@export var trap_room := ""
## Up at the start of the game (and after a rollback to before the switch was pressed).
@export var start_raised := true
## Fake: look raised, but walk right over them — the tile under your feet sinks.
@export var fake := false:
	set(v):
		fake = v
		_rebuild()
## Fake only: a tile that sank stays down (until a rollback) instead of rising again.
@export var fake_stay_down := false

var raised := true
var _shape: CollisionShape2D
var _sunk := {}                  # fake: Vector2i tile → seconds left down (INF = for good)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # (lives in Objects: over the floor picture)
	_rebuild()
	if Engine.is_editor_hint():
		return
	if fake:
		GameManager.rolled_back.connect(_on_rolled_back)
		return
	set_process(false)
	GameManager.trap_changed.connect(_on_trap_changed)
	GameManager.state_changed.connect(_sync)
	_sync()


# The id the switch and the spikes share: "<room>/<group>".
func trap_id() -> String:
	return trap_ids()[0]


# One id per group in `group` ("a+b" → "<room>/a", "<room>/b").
func trap_ids() -> PackedStringArray:
	var room := trap_room if trap_room != "" else RuinsSwitch.room_of(self)
	var ids := PackedStringArray()
	for g in group.split("+", false):
		ids.append(room + "/" + g.strip_edges())
	if ids.is_empty():
		ids.append(room + "/spikes")
	return ids


func area() -> Rect2:
	return Rect2(global_position, Vector2(size_tiles * TILE))


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
	var size := Vector2(size_tiles * TILE)
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = size / 2.0
	_shape.disabled = fake          # fake spikes are never a wall
	queue_redraw()


# Down only when every switch it listens to is pressed.
func _sync() -> void:
	if fake:
		return
	var up := false
	for id in trap_ids():
		if GameManager.is_trap_raised(id, start_raised):
			up = true
	_set_raised(up)


func _on_trap_changed(id: String, _up: bool) -> void:
	if id in trap_ids():
		_sync()


func _set_raised(up: bool) -> void:
	if up == raised and _shape and _shape.disabled == not up:
		return
	raised = up
	if _shape:
		_shape.set_deferred("disabled", not up)
	if up:
		_push_players_off()
	queue_redraw()


# Spikes rising under someone: put them just past the nearest edge.
func _push_players_off() -> void:
	var r := area()
	var world = get_tree().root.get_node_or_null("World")
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node2D) or not p.is_visible_in_tree():
			continue
		if world and not world.is_player_in_room_of("human" if p.is_in_group("human") else "sans", self):
			continue
		var pos: Vector2 = p.global_position
		if not r.grow(4.0).has_point(pos):
			continue
		var to_left := pos.x - r.position.x
		var to_right := r.end.x - pos.x
		var to_top := pos.y - r.position.y
		var to_bottom := r.end.y - pos.y
		var best := minf(minf(to_left, to_right), minf(to_top, to_bottom))
		if best == to_left:
			pos.x = r.position.x - PUSH_MARGIN
		elif best == to_right:
			pos.x = r.end.x + PUSH_MARGIN
		elif best == to_top:
			pos.y = r.position.y - PUSH_MARGIN
		else:
			pos.y = r.end.y + PUSH_MARGIN
		p.global_position = pos


# ── fake spikes ──
func _process(delta: float) -> void:
	var changed := false
	for tile in _sunk.keys():                 # tiles nobody stands on any more come back up
		_sunk[tile] -= delta
		if _sunk[tile] <= 0.0:
			_sunk.erase(tile)
			changed = true
	var hold := INF if fake_stay_down else FAKE_RISE_DELAY
	for tile in _tiles_under_players():
		if not _sunk.has(tile):
			changed = true
		_sunk[tile] = hold
	if changed:
		queue_redraw()


# The tiles of this strip that a player's feet (their collision box) touch.
func _tiles_under_players() -> Array:
	var out := []
	var world = get_tree().root.get_node_or_null("World")
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node2D) or not p.is_visible_in_tree():
			continue
		if world and not world.is_player_in_room_of("human" if p.is_in_group("human") else "sans", self):
			continue
		var feet := Rect2(p.global_position + FEET_OFFSET - FEET_SIZE / 2.0 - global_position, FEET_SIZE)
		var lo := (feet.position / TILE).floor()
		var hi := ((feet.end - Vector2(0.01, 0.01)) / TILE).floor()
		for ty in range(maxi(0, int(lo.y)), mini(size_tiles.y - 1, int(hi.y)) + 1):
			for tx in range(maxi(0, int(lo.x)), mini(size_tiles.x - 1, int(hi.x)) + 1):
				out.append(Vector2i(tx, ty))
	return out


# A rollback puts every fake tile back up (also the ones that stayed down).
func _on_rolled_back(_by_me: bool) -> void:
	_sunk.clear()
	queue_redraw()


func is_tile_down(tile: Vector2i) -> bool:
	return _sunk.has(tile) if fake else not raised


func _draw() -> void:
	for y in size_tiles.y:
		for x in size_tiles.x:
			var down := _sunk.has(Vector2i(x, y)) if fake else not raised
			draw_texture(TEX_DOWN if down else TEX_UP, Vector2(x * TILE, y * TILE))
