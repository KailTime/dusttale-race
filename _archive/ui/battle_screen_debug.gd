extends CanvasLayer

var is_open := false
var panel: Control

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	close()

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func open() -> void:
	is_open = true
	panel.visible = true
	get_tree().paused = true

func close() -> void:
	is_open = false
	panel.visible = false
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("battle_test"):
		close()
		get_viewport().set_input_as_handled()

func _build() -> void:
	panel = Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(bg)
	var title := Label.new()
	title.text = "* A FROGGIT blocks the way!"
	title.position = Vector2(90, 75)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(title)
	var enemy := Label.new()
	enemy.text = "  /\\_/\\\n ( o.o )\n  > ^ <\n\n       FROGGIT    HP 20 / 20"
	enemy.position = Vector2(440, 145)
	enemy.add_theme_font_size_override("font_size", 24)
	enemy.add_theme_color_override("font_color", Color("f4f4f4"))
	panel.add_child(enemy)
	var box := ReferenceRect.new()
	box.position = Vector2(230, 405)
	box.size = Vector2(690, 115)
	box.border_color = Color.WHITE
	box.border_width = 4.0
	panel.add_child(box)
	var text := Label.new()
	text.text = "* The froggit hops closer."
	text.position = Vector2(258, 430)
	text.add_theme_font_size_override("font_size", 21)
	panel.add_child(text)
	var menu := Label.new()
	menu.text = "♥ FIGHT        ACT        ITEM        MERCY\n\n                         [B] back to world"
	menu.position = Vector2(230, 555)
	menu.add_theme_font_size_override("font_size", 22)
	menu.add_theme_color_override("font_color", Color("ffad38"))
	panel.add_child(menu)
