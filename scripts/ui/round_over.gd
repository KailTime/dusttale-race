# round_over.gd — someone walked out of the Ruins: the round is over (for both players).
# For now a simple screen with who left and how both did; Z goes back to the main menu.
extends CanvasLayer

const FONT_PATH := "res://fonts/DeterminationMono.otf"

var _ready_for_input := false


func show_for(key: String) -> void:
	layer = 110
	var font: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.size = Vector2(1152, 648)
	add_child(bg)
	var box := VBoxContainer.new()
	box.position = Vector2(176, 150)
	box.size = Vector2(800, 0)
	box.add_theme_constant_override("separation", 14)
	box.modulate.a = 0.0
	add_child(box)
	var h: Dictionary = GameManager.world_state["human"]
	var s: Dictionary = GameManager.world_state["sans"]
	var who := "Человек" if key == "human" else "Санс"
	var lines := [
		["РУИНЫ ПОКИНУТЫ", 40, Color(1, 0.92, 0.016)],
		["* %s ушёл в Сноудин." % who, 24, Color.WHITE],
		["", 10, Color.WHITE],
		["ЧЕЛОВЕК   LV %d   убито: %d" % [h.get("lv", 1), h.get("kills", 0)], 20, Color(1, 0.35, 0.35)],
		["САНС      LV %d   убито: %d" % [s.get("lv", 1), s.get("kills", 0)], 20, Color(0.55, 0.8, 1.0)],
		["", 10, Color.WHITE],
		["Z — в главное меню", 16, Color(0.6, 0.6, 0.6)],
	]
	for l in lines:
		var lbl := Label.new()
		lbl.text = l[0]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size = Vector2(800, 0)
		lbl.add_theme_font_size_override("font_size", l[1])
		lbl.add_theme_color_override("font_color", l[2])
		if font:
			lbl.add_theme_font_override("font", font)
		box.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(bg, "color:a", 1.0, 0.8)
	tw.tween_property(box, "modulate:a", 1.0, 0.6)
	tw.tween_callback(func(): _ready_for_input = true)
	# nobody walks around behind the screen
	for p in get_tree().get_nodes_in_group("players"):
		p.set_physics_process(false)


func _input(event: InputEvent) -> void:
	if not _ready_for_input:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		GameManager.stop_multiplayer()
		GameManager.is_multiplayer = false
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
		queue_free()
