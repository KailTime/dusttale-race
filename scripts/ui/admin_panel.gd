extends CanvasLayer

@onready var panel = $Panel

func _ready() -> void:
	panel.visible = false
	
	var btn_human = $Panel/VBoxContainer/HBoxContainer/BtnHuman
	var btn_sans = $Panel/VBoxContainer/HBoxContainer/BtnSans
	
	btn_human.pressed.connect(_on_btn_human)
	btn_sans.pressed.connect(_on_btn_sans)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P and Input.is_key_pressed(KEY_SHIFT):
			panel.visible = !panel.visible
			get_viewport().set_input_as_handled()

func _on_btn_human() -> void:
	if GameManager.controlled_player != GameManager.PlayerType.HUMAN:
		GameManager.switch_controlled_player()

func _on_btn_sans() -> void:
	if GameManager.controlled_player != GameManager.PlayerType.SANS:
		GameManager.switch_controlled_player()
