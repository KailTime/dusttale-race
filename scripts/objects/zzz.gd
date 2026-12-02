# zzz.gd — little "z" letters floating up from someone asleep (or pretending to be).
extends Node2D

const EVERY := 0.9
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t < EVERY:
		return
	_t = 0.0
	var l := Label.new()
	l.text = "z"
	l.add_theme_font_size_override("font_size", 10)
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		l.add_theme_font_override("font", load("res://fonts/DeterminationMono.otf"))
	l.position = Vector2(randf_range(-4, 4), 0)
	add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position", l.position + Vector2(randf_range(6, 12), -22), 1.8)
	tw.tween_property(l, "modulate:a", 0.0, 1.8)
	tw.chain().tween_callback(l.queue_free)
