# SoulCursor.gd — Helper to create soul cursor nodes
# Not an autoload — just call SoulCursor.make() statically
# Usage: var soul = SoulCursor.make("human")  or  SoulCursor.make("sans")
class_name SoulCursor

const SOUL_HUMAN = "res://sprites/general/Human_Souls.png"
const SOUL_SANS  = "res://sprites/general/Sans_Soul.png"
const SOUL_HUMAN_SMALL = "res://sprites/player/Frisk/simple/soul_human_small.png"
const SOUL_SANS_SMALL  = "res://sprites/player/Sans/simple/soul_sans_small.png"
const C_HEART    = Color(1.0, 0.18, 0.18)
const C_BLUE     = Color(0.4, 0.7,  1.0)

# Returns a small 9x9 pixel soul (TextureRect) for dialogue / compact menus
static func make_small(player_key: String = "human", size: int = 14) -> TextureRect:
	var path = SOUL_HUMAN_SMALL if player_key == "human" else SOUL_SANS_SMALL
	var tr = TextureRect.new()
	if ResourceLoader.exists(path):
		tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.size = Vector2(size, size)
	return tr

# Returns a Control node (TextureRect if sprite found, Label fallback)
static func make(player_key: String, size: int = 18, soul_frame: int = 0) -> Control:
	if size <= 16 and soul_frame == 0:
		return make_small(player_key, size)
	var path = SOUL_HUMAN if player_key == "human" else SOUL_SANS
	if not ResourceLoader.exists(path) and player_key == "human":
		path = "res://sprites/player/Frisk/simple/soul_human.png"
	if ResourceLoader.exists(path):
		var raw_tex = load(path)
		var tr = TextureRect.new()
		if raw_tex.get_width() > raw_tex.get_height():
			var frame_size = raw_tex.get_height()
			var atlas = AtlasTexture.new()
			atlas.atlas = raw_tex
			atlas.region = Rect2(soul_frame * frame_size, 0, frame_size, frame_size)
			tr.texture = atlas
		else:
			tr.texture = raw_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(size, size)
		return tr
	else:
		# Fallback label
		var lbl = Label.new()
		lbl.text = "❤"
		lbl.add_theme_font_size_override("font_size", size)
		lbl.add_theme_color_override("font_color",
			C_HEART if player_key == "human" else C_BLUE)
		return lbl
