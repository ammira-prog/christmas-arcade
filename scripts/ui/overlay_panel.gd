extends Control
## A pop-up card with a title, a message and buttons. Used for Pause, Game Over,
## "Are you sure?" and the celebration screens.
##
## Usage:
##   var o = Overlay.new()
##   o.setup("Title", "Message", [{"id": "again", "text": "Play again", "kind": "primary"}])
##   o.chosen.connect(_on_choice)
##   some_canvas_layer.add_child(o)

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Confetti = preload("res://scripts/ui/confetti.gd")

signal chosen(id: String)

var _panel: PanelContainer


func setup(title: String, message: String, buttons: Array, celebrate: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.14, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIKit.style_box(UIKit.COL_PANEL, UIKit.COL_GOLD, 30, 4, 30))
	_panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_panel.add_child(box)

	var title_label: Label = UIKit.make_label(title, 46, UIKit.COL_GOLD)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title_label)

	if message != "":
		var msg: Label = UIKit.make_label(message, 28, UIKit.COL_ICE, false)
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.custom_minimum_size = Vector2(470, 0)
		box.add_child(msg)

	for d in buttons:
		var kind: String = str(d.get("kind", "soft"))
		var btn: Button = UIKit.make_button(str(d["text"]), kind, 30, Vector2(0, 74))
		btn.pressed.connect(_on_button.bind(str(d["id"])))
		box.add_child(btn)

	if celebrate:
		var confetti: Control = Confetti.new()
		add_child(confetti)


func _ready() -> void:
	if _panel != null:
		_panel.modulate.a = 0.0
		var tween: Tween = create_tween()
		tween.tween_property(_panel, "modulate:a", 1.0, 0.25)


func _on_button(id: String) -> void:
	AudioManager.play_sfx("click")
	chosen.emit(id)
