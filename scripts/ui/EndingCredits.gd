extends Control

enum State {
	PHOTO_DISPLAY,
	CREDITS_SCROLL,
	FADE_OUT
}

@export var ending_type: String = "pacifist" # "pacifist" or "genocide"

var current_state: State = State.PHOTO_DISPLAY
var font_res: Font

# UI Elements
var bg_rect: ColorRect
var photo_container: Control
var photo_sprite: TextureRect
var photo_caption_label: Label
var prompt_label: Label

var credits_container: Control
var credits_label: RichTextLabel
var credits_scroll_pos: float = 650.0
var credits_scroll_speed: float = 45.0
var credits_total_height: float = 1200.0

var fade_overlay: ColorRect
var audio_player: AudioStreamPlayer
var timer_counter: float = 0.0

var credits_text: String = """
[center]
[font_size=36][color=#ffff55]С ДР![/color][/font_size]

[font_size=20][color=#ffffff]Пусть 5 см спереди,
чем 30 см сзади.[/color][/font_size]


[font_size=22][color=#ff5555]Я верю, что ты решителен.[/color][/font_size]


[font_size=20][color=#cccccc]И знай...
несмотря ни на что,
[color=#ffffff]ты всё еще ты.[/color][/color][/font_size]


[font_size=18][color=#aaaaaa]У меня шиза произошла и вдруг захотелось...
Вообще этот проект начался в... январе 26 года?[/color][/font_size]


[font_size=26][color=#ffff55]Ну да ладно. Еще раз с ДР![/color][/font_size]


[color=#555555]════════════════════════════════════[/color]

[font_size=28][color=#55ffff]КРЕДИТЫ[/color][/font_size]

[font_size=20][color=#ffffff]Оригинальный Движок и Вдохновение:[/color]
[color=#ffff55]Toby Fox (Undertale)[/color][/font_size]


[font_size=20][color=#ffffff]Созидатель и Автор:[/color]
[color=#ff55ff]Азамат[/color][/font_size]


[font_size=20][color=#ffffff]Спасибо ИИшкам:[/color]
[color=#55ff55]За код, часть спрайтов
и самое главное — за музыку![/color][/font_size]


[font_size=20][color=#ffffff]Особая благодарность:[/color]
[color=#ffaa55]Батону и Азуру[/color]
[color=#aaaaaa]за идеи и подсказки[/color][/font_size]

[color=#555555]════════════════════════════════════[/color]


[font_size=26][color=#ffffff]Спасибо за игру![/color][/font_size]

[font_size=22][color=#ffff55]Пока-пока![/color][/font_size]
[/center]
"""

func _ready() -> void:
	if GameManager.pending_ending != "":
		ending_type = GameManager.pending_ending
		GameManager.pending_ending = ""
	if ResourceLoader.exists("res://fonts/DeterminationMono.otf"):
		font_res = load("res://fonts/DeterminationMono.otf")
		
	_build_ui()
	_start_photo_phase()

func _build_ui() -> void:
	# Pure black background
	bg_rect = ColorRect.new()
	bg_rect.color = Color(0, 0, 0, 1)
	bg_rect.size = Vector2(1920, 1080)
	add_child(bg_rect)
	
	# Photo Container
	photo_container = Control.new()
	photo_container.size = Vector2(1152, 648)
	add_child(photo_container)
	
	photo_sprite = TextureRect.new()
	photo_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo_sprite.size = Vector2(500, 340)
	photo_sprite.position = Vector2((1152 - 500) / 2.0, 90)
	photo_container.add_child(photo_sprite)
	
	photo_caption_label = Label.new()
	photo_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	photo_caption_label.size = Vector2(800, 60)
	photo_caption_label.position = Vector2((1152 - 800) / 2.0, 455)
	if font_res:
		photo_caption_label.add_theme_font_override("font", font_res)
		photo_caption_label.add_theme_font_size_override("font_size", 20)
	photo_container.add_child(photo_caption_label)
	
	prompt_label = Label.new()
	prompt_label.text = "[ Нажмите Z / Пробел для продолжения ]"
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.size = Vector2(600, 40)
	prompt_label.position = Vector2((1152 - 600) / 2.0, 560)
	prompt_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 1))
	if font_res:
		prompt_label.add_theme_font_override("font", font_res)
		prompt_label.add_theme_font_size_override("font_size", 16)
	photo_container.add_child(prompt_label)
	
	# Credits Container
	credits_container = Control.new()
	credits_container.size = Vector2(1152, 648)
	credits_container.visible = false
	add_child(credits_container)
	
	credits_label = RichTextLabel.new()
	credits_label.bbcode_enabled = true
	credits_label.text = credits_text
	credits_label.size = Vector2(800, 1500)
	credits_label.position = Vector2((1152 - 800) / 2.0, 650)
	if font_res:
		credits_label.add_theme_font_override("normal_font", font_res)
	credits_container.add_child(credits_label)
	
	# Audio Player
	audio_player = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://music/Kokacolshik.mp3"):
		audio_player.stream = load("res://music/Kokacolshik.mp3")
		audio_player.volume_db = -4.0
	add_child(audio_player)
	
	# Fullscreen Fade Overlay
	fade_overlay = ColorRect.new()
	fade_overlay.color = Color(0, 0, 0, 1)
	fade_overlay.size = Vector2(1920, 1080)
	fade_overlay.z_index = 100
	add_child(fade_overlay)

func _start_photo_phase() -> void:
	current_state = State.PHOTO_DISPLAY
	photo_container.visible = true
	credits_container.visible = false
	
	# Load Custom Photo if provided
	var photo_path = ""
	if ending_type == "jamal_win":
		# The Human fell: Jamal won.
		photo_caption_label.text = "* Человек повержен... Джамал победил. Кола остаётся у него."
		if ResourceLoader.exists("res://sprites/endings/ending_jamal_win.png"):
			photo_path = "res://sprites/endings/ending_jamal_win.png"
		elif ResourceLoader.exists("res://sprites/enemies/jamal/battle/jamal_laugh.png"):
			photo_path = "res://sprites/enemies/jamal/battle/jamal_laugh.png"
	elif ending_type == "pacifist":
		photo_caption_label.text = "* Праздник удался на славу! Вы пьёте Колу у праздничного торта."
		if ResourceLoader.exists("res://sprites/endings/ending_pacifist.png"):
			photo_path = "res://sprites/endings/ending_pacifist.png"
		elif ResourceLoader.exists("res://sprites/endings/ending_photo.png"):
			photo_path = "res://sprites/endings/ending_photo.png"
	else:
		photo_caption_label.text = "* Путь окончен... Джамал побеждён."
		if ResourceLoader.exists("res://sprites/endings/ending_genocide.png"):
			photo_path = "res://sprites/endings/ending_genocide.png"
		elif ResourceLoader.exists("res://sprites/endings/ending_photo.png"):
			photo_path = "res://sprites/endings/ending_photo.png"
			
	if photo_path != "":
		photo_sprite.texture = load(photo_path)
	else:
		# Fallback display: placeholder with battle sprite
		var fallback_tex = "res://sprites/enemies/jamal/battle/jamal_surrender.png" if ending_type == "pacifist" else "res://sprites/enemies/jamal/battle/jamal_hurt.png"
		if ResourceLoader.exists(fallback_tex):
			photo_sprite.texture = load(fallback_tex)
			
	if audio_player and audio_player.stream:
		audio_player.play()
		
	# Fade in from black
	var tw = create_tween()
	tw.tween_property(fade_overlay, "color:a", 0.0, 1.2)

func _start_credits_phase() -> void:
	current_state = State.CREDITS_SCROLL
	
	var tw = create_tween()
	tw.tween_property(photo_container, "modulate:a", 0.0, 0.8)
	await tw.finished
	
	photo_container.visible = false
	credits_container.visible = true
	credits_container.modulate.a = 1.0
	credits_scroll_pos = 650.0
	credits_label.position.y = credits_scroll_pos

func _process(delta: float) -> void:
	if current_state == State.PHOTO_DISPLAY:
		timer_counter += delta
		if prompt_label:
			prompt_label.modulate.a = 0.5 + 0.5 * sin(timer_counter * 3.0)
		if timer_counter >= 6.0:
			_start_credits_phase()
			
	elif current_state == State.CREDITS_SCROLL:
		var speed = credits_scroll_speed
		if Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			speed *= 3.2 # Fast forward
			
		credits_scroll_pos -= speed * delta
		credits_label.position.y = credits_scroll_pos
		
		if credits_scroll_pos < -1400.0:
			_finish_and_return_to_menu()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		if current_state == State.PHOTO_DISPLAY:
			if event.keycode in [KEY_Z, KEY_X, KEY_ESCAPE]:
				_start_credits_phase()
				get_viewport().set_input_as_handled()
		elif current_state == State.CREDITS_SCROLL:
			if event.keycode in [KEY_X, KEY_ESCAPE]:
				_finish_and_return_to_menu()
				get_viewport().set_input_as_handled()

func _finish_and_return_to_menu() -> void:
	if current_state == State.FADE_OUT: return
	current_state = State.FADE_OUT
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(fade_overlay, "color:a", 1.0, 1.5)
	if audio_player:
		tw.tween_property(audio_player, "volume_db", -30.0, 1.5)
	await tw.finished

	GameManager.in_ending = false
	GameManager.stop_multiplayer()   # a network game ends with its credits
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
