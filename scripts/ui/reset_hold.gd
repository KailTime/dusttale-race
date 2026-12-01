# reset_hold.gd — the Human's RESET.
#
# Hold ] (input action "reset_time") for a couple of seconds: the screen darkens,
# RESET fades in, turns yellow with the soul next to it — and the whole world,
# Sans included, rolls back to the last save. Then it is gone.
# The other player sees only the white flash: their world just rolled back too.
#
# world.gd adds this node to the World.
extends CanvasLayer

const HOLD_TIME := 2.0     # seconds to hold the key
const SHOW_AFTER := 0.25   # a quick tap shows nothing
const CHOSEN_PAUSE := 0.4  # RESET stays lit this long before the rollback
const FLASH_TIME := 0.7
const FONT_PATH := "res://fonts/DeterminationMono.otf"
const C_CHOSEN := Color(1.0, 0.92, 0.016)  # selected-button yellow

var _hold := 0.0
var _busy := false
var _need_release := false  # one RESET per press
var _dim: ColorRect
var _flash: ColorRect
var _label: Label
var _soul: Control


func _ready() -> void:
	layer = 90  # above the world and menus, below battles (100)
	_dim = _full_rect(Color(0, 0, 0, 0))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	_soul = SoulCursor.make("human", 26)
	_soul.visible = false
	row.add_child(_soul)
	_label = Label.new()
	_label.text = "RESET"
	_label.add_theme_font_size_override("font_size", 56)
	if ResourceLoader.exists(FONT_PATH):
		_label.add_theme_font_override("font", load(FONT_PATH))
	_label.modulate.a = 0.0
	row.add_child(_label)
	_flash = _full_rect(Color(1, 1, 1, 0))
	GameManager.rolled_back.connect(_on_rolled_back)


func _full_rect(col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _process(delta: float) -> void:
	if _busy:
		return
	if _need_release:
		if Input.is_action_pressed("reset_time"):
			return
		_need_release = false
	if _can_hold() and Input.is_action_pressed("reset_time"):
		_hold += delta
	else:
		_hold = maxf(0.0, _hold - delta * 3.0)  # let go: it fades away quickly
	var k := clampf((_hold - SHOW_AFTER) / (HOLD_TIME - SHOW_AFTER), 0.0, 1.0)
	_dim.color.a = 0.75 * k
	_label.modulate.a = k
	if _hold >= HOLD_TIME:
		_trigger()


# Only the Human, only in the overworld, not with a menu open.
func _can_hold() -> bool:
	if GameManager.controlled_player != GameManager.PlayerType.HUMAN:
		return false
	if not get_tree().get_nodes_in_group("battle_core").is_empty():
		return false
	var human = get_parent().get_node_or_null("Players/Human") if get_parent() else null
	if human and "menu_open" in human and human.menu_open:
		return false
	return true


func _trigger() -> void:
	_busy = true
	_need_release = true
	_hold = 0.0
	if not GameManager.has_save:
		_label.add_theme_font_size_override("font_size", 28)
		_label.text = "* Сохранений ещё нет."
		await get_tree().create_timer(1.0).timeout
		_fade_out()
		return
	_label.modulate = C_CHOSEN
	_soul.visible = true
	await get_tree().create_timer(CHOSEN_PAUSE).timeout
	GameManager.rollback()  # → rolled_back → the flash
	_fade_out()


func _on_rolled_back(_by_me: bool) -> void:
	_flash.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, FLASH_TIME)


func _fade_out() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.0, 0.3)
	tw.tween_property(_label, "modulate:a", 0.0, 0.3)
	tw.tween_property(_soul, "modulate:a", 0.0, 0.3)
	await tw.finished
	_label.text = "RESET"
	_label.add_theme_font_size_override("font_size", 56)
	_label.modulate = Color(1, 1, 1, 0)
	_soul.visible = false
	_soul.modulate.a = 1.0
	_busy = false
