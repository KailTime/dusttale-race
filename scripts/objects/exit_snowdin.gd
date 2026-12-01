# exit_snowdin.gd — the way out of the Ruins (top of Room_51): Snowdin is behind it.
# Open only for a player who has fought Toriel (GameManager.left_ruins). Walking through
# ends the round for both players (GameManager.end_round → the round-over screen).
extends Area2D

var _done := false
var _cool := 0.0


func _ready() -> void:
	set_collision_mask_value(2, true)
	set_collision_mask_value(3, true)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)


func _on_body_entered(body: Node) -> void:
	if _done or _cool > 0.0 or not body.is_in_group("players"):
		return
	if "is_controlled" in body and not body.is_controlled:
		return
	var key := "human" if body.is_in_group("human") else "sans"
	var world = get_tree().root.get_node_or_null("World")
	if world and not world.is_player_in_room_of(key, self):
		return
	if GameManager.left_ruins.get(key, false):
		_done = true
		GameManager.end_round(key)
		return
	_cool = 2.0
	if key == "sans":
		SansThoughts.say("рано. ещё не всё.", 2.0)
	else:
		_note(body, "* Там, дальше, — Сноудин. Но уходить ещё рано.")


func _note(body: Node2D, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		l.add_theme_font_override("font", load("res://fonts/DeterminationMono.otf"))
	l.z_index = 50
	body.get_parent().add_child(l)
	l.global_position = body.global_position + Vector2(-l.get_minimum_size().x / 2.0, -46)
	var tw := l.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
