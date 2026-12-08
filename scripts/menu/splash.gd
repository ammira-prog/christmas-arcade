extends Control
## The short "AGB PRESENTS" opening. It fades in, holds for a moment, fades out and
## then moves to the main menu. Tap or press any key to skip it.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Snowfall = preload("res://scripts/ui/snowfall.gd")

var _done: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.make_background(self)

	var snow = Snowfall.new()
	snow.flake_count = 60
	add_child(snow)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var agb: Label = UIKit.make_label("AGB", 150, UIKit.COL_GOLD)
	agb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(agb)

	var line: ColorRect = ColorRect.new()
	line.color = Color(1.0, 0.82, 0.42, 0.85)
	line.custom_minimum_size = Vector2(300, 4)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)

	var presents: Label = UIKit.make_label("PRESENTS", 40, UIKit.COL_ICE)
	presents.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(presents)

	box.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_interval(0.3)
	tween.tween_callback(AudioManager.play_sfx.bind("bell"))
	tween.tween_property(box, "modulate:a", 1.0, 0.8)
	tween.tween_interval(1.1)
	tween.tween_property(box, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_go)


func _go() -> void:
	if _done:
		return
	_done = true
	Game.change_scene(Game.MENU_SCENE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_go()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_go()
