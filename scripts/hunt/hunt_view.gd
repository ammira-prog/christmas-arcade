extends Control
## The big picture you search. Supports: tap to pick, drag to move, mouse wheel / pinch /
## zoom buttons to zoom. It only reports taps; the game script decides what they mean.

signal tapped(image_pos: Vector2)

var texture: Texture2D
var zoom: float = 1.0
var min_zoom: float = 0.3
var max_zoom: float = 3.0
var offset: Vector2 = Vector2.ZERO       # where the picture's top-left corner is, inside this control
var markers: Array = []                  # found objects: {"pos": Vector2, "r": float}
var hint_pos: Vector2 = Vector2.ZERO
var hint_radius: float = 0.0
var hint_time: float = 0.0
var ripples: Array = []                  # wrong taps: {"pos": Vector2, "t": float}

var _pressed: bool = false
var _dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _clock: float = 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)


func set_picture(tex: Texture2D) -> void:
	texture = tex
	_on_resized()
	zoom = min_zoom
	_clamp_offset()
	queue_redraw()


func _tex_size() -> Vector2:
	return texture.get_size() if texture != null else Vector2.ONE


func _on_resized() -> void:
	if texture == null or size.x < 1.0 or size.y < 1.0:
		return
	var t: Vector2 = _tex_size()
	min_zoom = minf(size.x / t.x, size.y / t.y)
	max_zoom = maxf(min_zoom * 5.0, 1.6)
	zoom = clampf(zoom, min_zoom, max_zoom)
	_clamp_offset()
	queue_redraw()


func to_image(local_pos: Vector2) -> Vector2:
	return (local_pos - offset) / zoom


func zoom_at(local_pos: Vector2, factor: float) -> void:
	var image_point: Vector2 = to_image(local_pos)
	zoom = clampf(zoom * factor, min_zoom, max_zoom)
	offset = local_pos - image_point * zoom
	_clamp_offset()
	queue_redraw()


func zoom_center(factor: float) -> void:
	zoom_at(size / 2.0, factor)


## Moves the picture (only if needed) so that image_pos is visible on screen.
func ensure_visible(image_pos: Vector2) -> void:
	var screen_pos: Vector2 = offset + image_pos * zoom
	var inset: float = 90.0
	var shift: Vector2 = Vector2.ZERO
	if screen_pos.x < inset:
		shift.x = inset - screen_pos.x
	elif screen_pos.x > size.x - inset:
		shift.x = size.x - inset - screen_pos.x
	if screen_pos.y < inset:
		shift.y = inset - screen_pos.y
	elif screen_pos.y > size.y - inset:
		shift.y = size.y - inset - screen_pos.y
	offset += shift
	_clamp_offset()
	queue_redraw()


func show_hint(image_pos: Vector2, radius: float, seconds: float) -> void:
	hint_pos = image_pos
	hint_radius = radius
	hint_time = seconds
	queue_redraw()


func _clamp_offset() -> void:
	var content: Vector2 = _tex_size() * zoom
	for axis in 2:
		var view_len: float = size.x if axis == 0 else size.y
		var content_len: float = content.x if axis == 0 else content.y
		var value: float = offset.x if axis == 0 else offset.y
		if content_len <= view_len:
			value = (view_len - content_len) / 2.0
		else:
			value = clampf(value, view_len - content_len, 0.0)
		if axis == 0:
			offset.x = value
		else:
			offset.y = value


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed = true
				_dragging = false
				_press_pos = event.position
			else:
				if _pressed and not _dragging:
					tapped.emit(to_image(event.position))
				_pressed = false
				_dragging = false
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at(event.position, 1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at(event.position, 1.0 / 1.15)
	elif event is InputEventMouseMotion and _pressed:
		if not _dragging and event.position.distance_to(_press_pos) > 14.0:
			_dragging = true
		if _dragging:
			offset += event.relative
			_clamp_offset()
			queue_redraw()
	elif event is InputEventMagnifyGesture:
		_pressed = false
		zoom_at(event.position, event.factor)


func add_ripple(image_pos: Vector2) -> void:
	ripples.append({"pos": image_pos, "t": 0.0})


func _process(delta: float) -> void:
	_clock += delta
	var busy: bool = false
	if hint_time > 0.0:
		hint_time = maxf(0.0, hint_time - delta)
		busy = true
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i]["t"] = float(ripples[i]["t"]) + delta
		if float(ripples[i]["t"]) > 0.6:
			ripples.remove_at(i)
		busy = true
	if busy:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.15))
	if texture == null:
		return
	draw_texture_rect(texture, Rect2(offset, _tex_size() * zoom), false)
	for m in markers:
		var center: Vector2 = offset + (m["pos"] as Vector2) * zoom
		var radius: float = maxf(float(m["r"]) * zoom, 18.0)
		draw_arc(center, radius, 0.0, TAU, 48, Color(0.15, 0.1, 0.3, 0.85), 8.0, true)
		draw_arc(center, radius, 0.0, TAU, 48, Color(0.45, 1.0, 0.6, 1.0), 4.5, true)
	if hint_time > 0.0:
		var hc: Vector2 = offset + hint_pos * zoom
		var pulse: float = 1.0 + 0.07 * sin(_clock * 7.0)
		var fade: float = clampf(hint_time / 0.8, 0.0, 1.0)
		draw_arc(hc, hint_radius * zoom * pulse, 0.0, TAU, 64, Color(0.15, 0.1, 0.3, 0.8 * fade), 9.0, true)
		draw_arc(hc, hint_radius * zoom * pulse, 0.0, TAU, 64, Color(1.0, 0.85, 0.4, fade), 5.0, true)
	for r in ripples:
		var t: float = float(r["t"]) / 0.6
		var rc: Vector2 = offset + (r["pos"] as Vector2) * zoom
		draw_arc(rc, 12.0 + 40.0 * t, 0.0, TAU, 32, Color(1, 1, 1, 0.7 * (1.0 - t)), 3.0, true)
