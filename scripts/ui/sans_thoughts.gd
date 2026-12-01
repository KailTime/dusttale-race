# sans_thoughts.gd — Sans's thoughts: half-transparent words at the edges of the screen.
#
#   SansThoughts.say("НАДО атаковать.")
#   SansThoughts.say("только первый шаг.", 3.5)      # seconds it stays
#
# Only the player who plays Sans sees them (online: Sans's PC; one PC: while Sans is
# controlled). They come up somewhere along the top / bottom / left / right edge, drift
# a little and fade out; works over the world and over battles. Also meant for stress.
class_name SansThoughts
extends CanvasLayer

const FONT_PATH := "res://fonts/DeterminationMono.otf"
const SCREEN := Vector2(1152, 648)
const ALPHA := 0.5
const FADE_IN := 0.5
const FADE_OUT := 1.0
const MAX_ON_SCREEN := 5
# Where they may appear (kept off the minimap in the top right corner).
const ZONES := [
	Rect2(40, 14, 820, 50),      # top
	Rect2(40, 590, 1060, 44),    # bottom
	Rect2(14, 150, 150, 380),    # left
	Rect2(900, 160, 238, 380),   # right
]

var _font: Font
var _shown: Array[Label] = []


static func say(text: String, hold := 2.8) -> void:
	if GameManager.controlled_player != GameManager.PlayerType.SANS:
		return
	var tree := Engine.get_main_loop() as SceneTree
	var me: SansThoughts = tree.root.get_node_or_null("SansThoughts")
	if me == null:
		me = SansThoughts.new()
		me.name = "SansThoughts"
		tree.root.add_child(me)
	me._add(text, hold)


# Clears what is on screen (e.g. a scene change).
static func clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var me = tree.root.get_node_or_null("SansThoughts")
	if me:
		me.queue_free()


func _init() -> void:
	layer = 120                  # over the world, the battle (100) and the transition (95)


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)


func _add(text: String, hold: float) -> void:
	_shown = _shown.filter(func(l): return is_instance_valid(l))
	if _shown.size() >= MAX_ON_SCREEN:
		_shown.pop_front().queue_free()
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", randi_range(22, 30))
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	if _font:
		l.add_theme_font_override("font", _font)
	l.modulate.a = 0.0
	add_child(l)
	var size := l.get_minimum_size()
	l.position = _free_spot(size)
	_shown.append(l)
	var drift := Vector2(randf_range(-12, 12), randf_range(-6, 6))
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", ALPHA, FADE_IN)
	tw.parallel().tween_property(l, "position", l.position + drift, FADE_IN + hold + FADE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, FADE_OUT)
	tw.tween_callback(l.queue_free)


# A place on an edge that does not cover the thoughts already there.
func _free_spot(size: Vector2) -> Vector2:
	var best := Vector2.ZERO
	for attempt in 12:
		var z: Rect2 = ZONES[randi() % ZONES.size()]
		var pos := Vector2(
			randf_range(z.position.x, maxf(z.position.x, z.end.x - size.x)),
			randf_range(z.position.y, maxf(z.position.y, z.end.y - size.y)))
		pos = pos.clamp(Vector2(8, 8), SCREEN - size - Vector2(8, 8))
		best = pos
		var r := Rect2(pos, size).grow(6)
		var free := true
		for other in _shown:
			if is_instance_valid(other) and r.intersects(Rect2(other.position, other.get_minimum_size())):
				free = false
				break
		if free:
			return pos
	return best
