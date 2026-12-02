# round_layout.gd — where this round's save points and chests stand.
#
# New every round, so Sans can't learn them by heart. Both players get the SAME layout:
# it is built from one number (GameManager.round_seed) that the host picks and sends.
#
# The map is split into zones (ZONES, by map order). One save point per zone, chests in
# CHEST_COUNT different zones — so they are spread over the whole Ruins, not bunched up.
# A spot is a random place on a room's floor (Walls/FloorOutline), away from its walls,
# doors, things in Objects and obstacles; if the room has SavePointSpawns markers, those
# are candidates too.
#
# Some things placed by hand in a room move a little every round (WANDER): the toy knife,
# the ribbon, Napstablook (somewhere in the middle of the Ruins).
# LONELY ones (Napstablook — a mini-boss) are alone in their room: whatever room they are
# in this round, its other monsters are not there this round ("lonely" rooms). Each round one of their rooms is picked ("" = stays exactly where it was
# put in the scene), and a random spot on that room's floor.
class_name RoundLayout
extends RefCounted

const ROOMS_DIR := "res://scenes/rooms/"
const ZONES := [
	["Room_01", "Room_02", "Room_03", "Room_04", "Room_05", "Room_06", "Room_07", "Room_08", "Room_09", "Room_23", "Room_24", "Room_27"],
	["Room_10", "Room_11", "Room_12", "Room_13", "Room_14", "Room_15", "Room_16", "Room_17", "Room_18", "Room_25", "Room_26"],
	["Room_19", "Room_20", "Room_21", "Room_22", "Room_28", "Room_29", "Room_36", "Room_37", "Room_39"],
	["Room_40", "Room_41", "Room_42", "Room_43", "Room_44", "Room_45", "Room_46", "Room_47", "Room_48"],
]
const CHEST_COUNT := 3
# Things lying around, ITEMS_PER_ZONE in every zone; which ones: ITEM_POOL, shuffled.
const ITEMS_PER_ZONE := 2
const ITEM_POOL := ["marked_map", "old_photo", "candy", "candy", "heal_small", "heal_small", "hotdog", "ketchup"]
# node in its room → the rooms it may be moved to ("" = stays where it lies in the scene)
const WANDER := {
	"Room_41/Objects/Pickup_Knife": ["", "Room_41", "Room_41", "Room_40", "Room_36"],
	"Room_14/Objects/Pickup_Ribbon": ["", "Room_14", "Room_14", "Room_13", "Room_15"],
	"Room_10/Objects/Napstablook": ["", "Room_11", "Room_13", "Room_15", "Room_16", "Room_17", "Room_18", "Room_19"],
}
const LONELY := ["Room_10/Objects/Napstablook"]
const ITEM_GAP := 50.0          # px between two things placed in the same room
const WALL_MARGIN := 22.0       # px from the floor's edge
const DOOR_MARGIN := 60.0
const OBJECT_MARGIN := 40.0
const TRIES := 200


# -> {"savepoints": [[room, Vector2], ...], "chests": [...], "items": [[room, Vector2, item_id], ...],
#     "moved": {"<room>/<path of the node>": [room, Vector2]},   (WANDER things that moved)
#     "lonely": [room, ...]}                                    (no other monsters there)
static func build(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := {"savepoints": [], "chests": [], "items": [], "moved": {}, "lonely": []}
	var used := {}                                     # room -> true: one thing per room
	for zone in ZONES:
		var spot := _spot_in_zone(zone, rng, used)
		if not spot.is_empty():
			out["savepoints"].append(spot)
	var zones := range(ZONES.size())
	_shuffle(zones, rng)
	for i in mini(CHEST_COUNT, zones.size()):
		var spot := _spot_in_zone(ZONES[zones[i]], rng, used)
		if not spot.is_empty():
			out["chests"].append(spot)
	# things: any room (also one with a save point / chest), just not on top of each other
	var pool: Array = ITEM_POOL.duplicate()
	_shuffle(pool, rng)
	var near := {}                                     # room -> [points already used]
	for spot in out["savepoints"] + out["chests"]:
		near.get_or_add(spot[0], []).append(spot[1])
	for id in WANDER:
		var rooms: Array = WANDER[id]
		var to: String = rooms[rng.randi() % rooms.size()]
		if to == "":
			continue
		var pos = _spot_in_room(to, rng, near.get(to, []))
		if pos != null:
			near.get_or_add(to, []).append(pos)
			out["moved"][id] = [to, pos]
	for id in LONELY:
		out["lonely"].append(out["moved"][id][0] if out["moved"].has(id) else String(id).get_slice("/", 0))
	for zone in ZONES:
		for k in ITEMS_PER_ZONE:
			if pool.is_empty():
				break
			var rooms: Array = zone.duplicate()
			_shuffle(rooms, rng)
			for room in rooms:
				var pos = _spot_in_room(room, rng, near.get(room, []))
				if pos != null:
					near.get_or_add(room, []).append(pos)
					out["items"].append([room, pos, pool.pop_back()])
					break
	return out


static func _spot_in_zone(zone: Array, rng: RandomNumberGenerator, used: Dictionary) -> Array:
	var rooms := zone.duplicate()
	_shuffle(rooms, rng)
	for room in rooms:
		if used.has(room):
			continue
		var pos = _spot_in_room(room, rng, [])
		if pos != null:
			used[room] = true
			return [room, pos]
	return []


static func _spot_in_room(room_id: String, rng: RandomNumberGenerator, taken: Array) -> Variant:
	var path: String = ROOMS_DIR + room_id + ".tscn"
	if not ResourceLoader.exists(path):
		return null
	var room: Node = (load(path) as PackedScene).instantiate()
	var floor_poly := PackedVector2Array()
	var blocked: Array[PackedVector2Array] = []
	var avoid: Array[Vector2] = []                     # [point] doors and things
	var walls := room.get_node_or_null("Walls")
	if walls:
		for c in walls.get_children():
			if c is CollisionPolygon2D:
				var poly: PackedVector2Array = (c as CollisionPolygon2D).polygon
				var moved := PackedVector2Array()
				for p in poly:
					moved.append(p + c.position)
				if c.name == "FloorOutline":
					floor_poly = moved
				else:
					blocked.append(moved)
	var objects := room.get_node_or_null("Objects")
	if objects:
		for c in objects.get_children():
			if c is Node2D:
				avoid.append(c.position)
	var markers: Array[Vector2] = []
	var sp := room.get_node_or_null("SavePointSpawns")
	if sp:
		for m in sp.get_children():
			if m is Node2D:
				markers.append(m.position)
	room.free()
	if floor_poly.size() < 3:
		return null
	if not markers.is_empty() and taken.is_empty() and rng.randf() < 0.5:
		return markers[rng.randi() % markers.size()]
	var box := Rect2(floor_poly[0], Vector2.ZERO)
	for p in floor_poly:
		box = box.expand(p)
	for i in TRIES:
		var p := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
		if _good(p, floor_poly, blocked, avoid) and taken.all(func(t): return p.distance_to(t) >= ITEM_GAP):
			return p.round()
	return null


static func _good(p: Vector2, floor_poly: PackedVector2Array, blocked: Array[PackedVector2Array], avoid: Array[Vector2]) -> bool:
	if not Geometry2D.is_point_in_polygon(p, floor_poly):
		return false
	if _edge_distance(p, floor_poly) < WALL_MARGIN:
		return false
	for poly in blocked:
		if Geometry2D.is_point_in_polygon(p, poly) or _edge_distance(p, poly) < WALL_MARGIN:
			return false
	for a in avoid:
		if p.distance_to(a) < maxf(DOOR_MARGIN, OBJECT_MARGIN):
			return false
	return true


static func _edge_distance(p: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t
