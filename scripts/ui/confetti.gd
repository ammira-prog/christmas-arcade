extends Control
## A burst of falling confetti for celebrations. It ignores clicks and touches.

const COLORS: Array = [
	Color(1.0, 0.35, 0.4), Color(1.0, 0.82, 0.35), Color(0.45, 0.8, 1.0),
	Color(0.7, 0.6, 1.0), Color(0.5, 0.9, 0.6), Color(1.0, 1.0, 1.0),
]

var _pieces: Array = []
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	var vs: Vector2 = get_viewport_rect().size
	for i in 150:
		_pieces.append(_new_piece(vs, true))


func _new_piece(vs: Vector2, first: bool) -> Dictionary:
	return {
		"x": _rng.randf_range(0.0, vs.x),
		"y": _rng.randf_range(-vs.y * 0.9, -10.0) if first else _rng.randf_range(-80.0, -10.0),
		"vx": _rng.randf_range(-50.0, 50.0),
		"vy": _rng.randf_range(220.0, 520.0),
		"rot": _rng.randf() * TAU,
		"vr": _rng.randf_range(-6.0, 6.0),
		"size": _rng.randf_range(9.0, 18.0),
		"color": COLORS[_rng.randi() % COLORS.size()],
		"alive": true,
	}


func _process(delta: float) -> void:
	_time += delta
	var vs: Vector2 = get_viewport_rect().size
	for p in _pieces:
		if not bool(p["alive"]):
			continue
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		p["x"] = float(p["x"]) + float(p["vx"]) * delta + sin(_time * 3.0 + float(p["rot"])) * 0.6
		p["rot"] = float(p["rot"]) + float(p["vr"]) * delta
		if float(p["y"]) > vs.y + 30.0:
			if _time < 6.0:
				var fresh: Dictionary = _new_piece(vs, false)
				for k in fresh.keys():
					p[k] = fresh[k]
			else:
				p["alive"] = false
	queue_redraw()


func _draw() -> void:
	for p in _pieces:
		if not bool(p["alive"]):
			continue
		var s: float = float(p["size"])
		draw_set_transform(Vector2(float(p["x"]), float(p["y"])), float(p["rot"]), Vector2(1.0, 0.6))
		draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), p["color"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
