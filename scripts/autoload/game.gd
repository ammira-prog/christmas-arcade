extends Node
## Moves between the menu and the three games, with a soft fade.
## Also handles the Android "back" button and the Escape key.

const MENU_SCENE: String = "res://scenes/main_menu.tscn"
const PENGUIN_SCENE: String = "res://scenes/penguin_game.tscn"
const JIGSAW_SCENE: String = "res://scenes/jigsaw_game.tscn"
const HUNT_SCENE: String = "res://scenes/hunt_game.tscn"

var _fade: ColorRect
var _busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.07, 0.09, 0.22, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween_out: Tween = create_tween()
	tween_out.tween_property(_fade, "color:a", 1.0, 0.22)
	await tween_out.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tween_in: Tween = create_tween()
	tween_in.tween_property(_fade, "color:a", 0.0, 0.25)
	await tween_in.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func go_to_menu() -> void:
	change_scene(MENU_SCENE)


func _on_back_pressed() -> void:
	var current: Node = get_tree().current_scene
	if current != null and current.scene_file_path != MENU_SCENE:
		go_to_menu()
	else:
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path != MENU_SCENE:
			go_to_menu()
