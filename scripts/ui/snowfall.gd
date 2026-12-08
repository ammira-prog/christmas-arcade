extends Control
## Gently falling snow. Add it as a child of any screen. It ignores clicks and touches.

@export var flake_count: int = 70
@export var base_alpha: float = 0.85

var _flakes: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	for i in flake_count:
		var depth: float = rng.randf()
		_flakes.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"r": lerpf(1.6, 5.2, depth),
			"speed": lerpf(0.02, 0.085, depth),
			"drift": lerpf(6.0, 26.0, depth),
			"phase": rng.randf() * TAU,
			"alpha": lerpf(0.35, base_alpha, depth),
		})


func _process(delta: float) -> void:
	for f in _flakes:
		f["y"] = float(f["y"]) + float(f["speed"]) * delta
		f["phase"] = float(f["phase"]) + delta
		if float(f["y"]) > 1.03:
			f["y"] = -0.03
	queue_redraw()


func _draw() -> void:
	var s: Vector2 = size
	for f in _flakes:
		var pos: Vector2 = Vector2(float(f["x"]) * s.x + sin(float(f["phase"])) * float(f["drift"]), float(f["y"]) * s.y)
		var a: float = float(f["alpha"])
		draw_circle(pos, float(f["r"]) * 1.9, Color(1, 1, 1, a * 0.18))
		draw_circle(pos, float(f["r"]), Color(1, 1, 1, a))
