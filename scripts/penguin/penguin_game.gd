extends Node2D
## GAME 1 - OPERATION: SLIPPERY PENGUIN
## An endless skating game. Steer left and right, dodge obstacles, grab presents.
##
## Everything moves by (speed * delta), so the game plays the same at any frame rate.
## Positions use the real window size, so it works on any screen shape.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Overlay = preload("res://scripts/ui/overlay_panel.gd")

const TEX_PENGUIN: Texture2D = preload("res://assets/penguin/penguin.png")
const TEX_SNOWMAN: Texture2D = preload("res://assets/penguin/snowman.png")
const TEX_TREE: Texture2D = preload("res://assets/penguin/tree.png")
const TEX_ROCK: Texture2D = preload("res://assets/penguin/rock.png")
const TEX_HOLE: Texture2D = preload("res://assets/penguin/hole.png")
const TEX_PRESENT: Texture2D = preload("res://assets/penguin/present.png")
const TEX_BELL: Texture2D = preload("res://assets/penguin/bell.png")
const TEX_STAR: Texture2D = preload("res://assets/penguin/star.png")
const TEX_SHIELD: Texture2D = preload("res://assets/penguin/pu_shield.png")
const TEX_MAGNET: Texture2D = preload("res://assets/penguin/pu_magnet.png")
const TEX_DOUBLE: Texture2D = preload("res://assets/penguin/pu_double.png")
const TEX_HEART: Texture2D = preload("res://assets/penguin/heart.png")
const TEX_ICE: Texture2D = preload("res://assets/penguin/ice_tile.png")

# ---- Tuning numbers (change these to make the game easier or harder) ----
const TRACK_WIDTH: float = 720.0       # width of the skating track in pixels
const BANK_WIDTH: float = 74.0         # snowy edge on each side
const LANES: int = 5                   # objects appear in one of 5 lanes
const MAX_LIVES: int = 3
const PENGUIN_RADIUS: float = 22.0
const BASE_SPEED: float = 340.0        # pixels per second at the start
const MAX_SPEED: float = 880.0
const SPEED_GAIN: float = 7.0          # extra pixels per second, every second
const STEER_SPEED: float = 1150.0      # how fast the penguin can slide sideways
const KEY_SPEED: float = 800.0         # how fast the keyboard moves the target
const SHIELD_TIME: float = 15.0
const MAGNET_TIME: float = 9.0
const DOUBLE_TIME: float = 10.0
const INVULNERABLE_TIME: float = 1.8

# kind -> look and hit-circle. "hy" moves the hit circle down to the object's base.
const OBSTACLES: Dictionary = {
	"snowman": {"tex": TEX_SNOWMAN, "size": Vector2(112, 142), "r": 30.0, "hy": 34.0},
	"tree": {"tex": TEX_TREE, "size": Vector2(96, 140), "r": 24.0, "hy": 40.0},
	"rock": {"tex": TEX_ROCK, "size": Vector2(100, 75), "r": 32.0, "hy": 6.0},
	"hole": {"tex": TEX_HOLE, "size": Vector2(124, 85), "r": 36.0, "hy": 0.0},
}
const ITEMS: Dictionary = {
	"present": {"tex": TEX_PRESENT, "size": Vector2(58, 58), "r": 30.0, "points": 10, "sfx": "present"},
	"bell": {"tex": TEX_BELL, "size": Vector2(52, 58), "r": 30.0, "points": 25, "sfx": "bell"},
	"star": {"tex": TEX_STAR, "size": Vector2(62, 62), "r": 32.0, "points": 50, "sfx": "star"},
}
const POWERS: Dictionary = {
	"shield": {"tex": TEX_SHIELD, "size": Vector2(72, 72), "r": 38.0},
	"magnet": {"tex": TEX_MAGNET, "size": Vector2(72, 72), "r": 38.0},
	"double": {"tex": TEX_DOUBLE, "size": Vector2(72, 72), "r": 38.0},
}

enum State { PLAYING, PAUSED, OVER }

var state: int = State.PLAYING
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var view: Vector2 = Vector2(720, 1280)
var track_left: float = 0.0
var play_left: float = 0.0
var play_right: float = 720.0
var pen_x: float = 360.0
var pen_y: float = 1000.0
var target_x: float = 360.0
var pointer_down: bool = false

var speed: float = BASE_SPEED
var distance: float = 0.0
var scroll: float = 0.0
var time_alive: float = 0.0
var item_score: int = 0
var lives: int = MAX_LIVES
var inv_time: float = 0.0
var shield_on: bool = false
var shield_time: float = 0.0
var magnet_time: float = 0.0
var double_time: float = 0.0
var shake: float = 0.0
var next_spawn_distance: float = 500.0
var next_power_time: float = 14.0
var new_best: bool = false

var objects: Array = []
var decos: Array = []
var popups: Array = []
var sprays: Array = []
var _next_deco_distance: float = 0.0

# ---- UI ----
var ui: CanvasLayer
var hud_margin: MarginContainer
var hearts: Array = []
var score_label: Label
var best_label: Label
var power_boxes: Dictionary = {}
var power_labels: Dictionary = {}
var hint_label: Label
var pause_button: Button
var overlay: Control = null


func _ready() -> void:
	rng.randomize()
	_build_ui()
	get_viewport().size_changed.connect(_update_layout)
	_update_layout()
	_start_game()
	AudioManager.play_music("penguin")


# ============================== UI ==============================

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)

	hud_margin = MarginContainer.new()
	hud_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_margin.add_theme_constant_override("margin_top", 16)
	hud_margin.add_theme_constant_override("margin_left", 16)
	hud_margin.add_theme_constant_override("margin_right", 16)
	ui.add_child(hud_margin)
	hud_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	hud_margin.add_child(column)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)

	var hearts_box: HBoxContainer = HBoxContainer.new()
	hearts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts_box.add_theme_constant_override("separation", 4)
	hearts_box.custom_minimum_size = Vector2(170, 0)
	row.add_child(hearts_box)
	for i in MAX_LIVES:
		var heart: TextureRect = TextureRect.new()
		heart.texture = TEX_HEART
		heart.custom_minimum_size = Vector2(50, 46)
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hearts_box.add_child(heart)
		hearts.append(heart)

	score_label = UIKit.make_label("0", 52, UIKit.COL_GOLD)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(score_label)

	pause_button = UIKit.make_button("II", "soft", 30, Vector2(86, 66))
	pause_button.custom_minimum_size = Vector2(86, 66)
	pause_button.pressed.connect(_on_pause_pressed)
	var pause_wrap: HBoxContainer = HBoxContainer.new()
	pause_wrap.custom_minimum_size = Vector2(170, 0)
	pause_wrap.alignment = BoxContainer.ALIGNMENT_END
	pause_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_wrap.add_child(pause_button)
	row.add_child(pause_wrap)

	best_label = UIKit.make_label("Best: 0", 24, UIKit.COL_ICE)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(best_label)

	var power_row: HBoxContainer = HBoxContainer.new()
	power_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_row.alignment = BoxContainer.ALIGNMENT_CENTER
	power_row.add_theme_constant_override("separation", 18)
	column.add_child(power_row)
	var power_textures: Dictionary = {"shield": TEX_SHIELD, "magnet": TEX_MAGNET, "double": TEX_DOUBLE}
	for kind in ["shield", "magnet", "double"]:
		var box: HBoxContainer = HBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.visible = false
		var icon: TextureRect = TextureRect.new()
		icon.texture = power_textures[kind]
		icon.custom_minimum_size = Vector2(46, 46)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var lab: Label = UIKit.make_label("", 26, UIKit.COL_ICE)
		box.add_child(lab)
		power_row.add_child(box)
		power_boxes[kind] = box
		power_labels[kind] = lab

	hint_label = UIKit.make_label("Collect all the gifts, bells and stars!\nDodge the snowmen, trees, rocks and holes.\n\nDrag your finger, or use the arrow keys / A D to steer.", 30, UIKit.COL_ICE)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(600, 0)
	ui.add_child(hint_label)


func _update_layout() -> void:
	var old_left: float = play_left
	view = get_viewport_rect().size
	track_left = (view.x - TRACK_WIDTH) / 2.0
	play_left = track_left + BANK_WIDTH
	play_right = track_left + TRACK_WIDTH - BANK_WIDTH
	pen_y = view.y * 0.78
	var shift: float = play_left - old_left
	if shift != 0.0:
		pen_x += shift
		target_x += shift
		for o in objects:
			o["x"] = float(o["x"]) + shift
	pen_x = clampf(pen_x, play_left + 30.0, play_right - 30.0)
	target_x = clampf(target_x, play_left + 30.0, play_right - 30.0)
	if hud_margin != null:
		hud_margin.add_theme_constant_override("margin_left", int(track_left) + 16)
		hud_margin.add_theme_constant_override("margin_right", int(track_left) + 16)
	if hint_label != null:
		hint_label.position = Vector2((view.x - 600.0) / 2.0, view.y * 0.36)


# ============================== GAME FLOW ==============================

func _start_game() -> void:
	_close_overlay()
	state = State.PLAYING
	speed = BASE_SPEED
	distance = 0.0
	scroll = 0.0
	time_alive = 0.0
	item_score = 0
	lives = MAX_LIVES
	inv_time = 0.0
	shield_on = false
	shield_time = 0.0
	magnet_time = 0.0
	double_time = 0.0
	shake = 0.0
	position = Vector2.ZERO
	next_spawn_distance = 520.0
	next_power_time = 14.0
	new_best = false
	objects.clear()
	popups.clear()
	sprays.clear()
	decos.clear()
	_next_deco_distance = 0.0
	pen_x = (play_left + play_right) / 2.0
	target_x = pen_x
	pointer_down = false
	# Fill the side banks with trees right away.
	var y: float = -60.0
	while y < view.y + 60.0:
		_add_deco(y)
		y += rng.randf_range(120.0, 210.0)
	var best: int = int(SaveManager.get_value("penguin", "high_score", 0))
	best_label.text = "Best: %d" % best
	hint_label.modulate.a = 1.0
	var tween: Tween = create_tween()
	tween.tween_interval(5.5)
	tween.tween_property(hint_label, "modulate:a", 0.0, 0.8)
	_update_hud()


func _get_score() -> int:
	return item_score + int(distance / 40.0)


func _game_over() -> void:
	state = State.OVER
	pointer_down = false
	AudioManager.play_sfx("gameover")
	var score: int = _get_score()
	var best: int = int(SaveManager.get_value("penguin", "high_score", 0))
	new_best = score > best
	if new_best:
		SaveManager.set_value("penguin", "high_score", score, false)
	var best_distance: int = int(SaveManager.get_value("penguin", "best_distance", 0))
	var meters: int = int(distance / 60.0)
	if meters > best_distance:
		SaveManager.set_value("penguin", "best_distance", meters, false)
	SaveManager.set_value("penguin", "games_played", int(SaveManager.get_value("penguin", "games_played", 0)) + 1, false)
	SaveManager.save_data()
	var message: String = "Score: %d\nDistance: %d m\nBest: %d" % [score, meters, maxi(score, best)]
	if new_best:
		message = "New high score!\n" + message
	_show_overlay("Game Over", message, [
		{"id": "again", "text": "Skate again", "kind": "primary"},
		{"id": "menu", "text": "Main menu", "kind": "soft"},
	], new_best)


func _show_overlay(title: String, message: String, buttons: Array, celebrate: bool = false) -> void:
	_close_overlay()
	var o = Overlay.new()
	o.setup(title, message, buttons, celebrate)
	o.chosen.connect(_on_overlay_choice)
	ui.add_child(o)
	overlay = o


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _on_overlay_choice(id: String) -> void:
	match id:
		"again":
			_start_game()
		"resume":
			_close_overlay()
			state = State.PLAYING
		"menu":
			Game.go_to_menu()


func _on_pause_pressed() -> void:
	AudioManager.play_sfx("click")
	_pause()


func _pause() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	pointer_down = false
	_show_overlay("Paused", "Collect all the gifts, bells and stars!", [
		{"id": "resume", "text": "Keep skating", "kind": "primary"},
		{"id": "again", "text": "Restart", "kind": "soft"},
		{"id": "menu", "text": "Main menu", "kind": "soft"},
	])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()


# ============================== INPUT ==============================

func _unhandled_input(event: InputEvent) -> void:
	# Touch screens also arrive here as mouse events, so one code path covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer_down = event.pressed and state == State.PLAYING


# ============================== UPDATE ==============================

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)   # never take a giant step, even if the phone hiccups
	if state == State.PLAYING:
		_update_game(dt)
	queue_redraw()


func _update_game(dt: float) -> void:
	time_alive += dt
	speed = minf(MAX_SPEED, BASE_SPEED + time_alive * SPEED_GAIN)
	var move: float = speed * dt
	distance += move
	scroll += move

	# --- steering ---
	if pointer_down:
		target_x = get_viewport().get_mouse_position().x
	else:
		var dir: float = 0.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir += 1.0
		target_x += dir * KEY_SPEED * dt
	target_x = clampf(target_x, play_left + 30.0, play_right - 30.0)
	pen_x = move_toward(pen_x, target_x, STEER_SPEED * dt)

	# --- timers ---
	inv_time = maxf(0.0, inv_time - dt)
	if shield_on:
		shield_time -= dt
		if shield_time <= 0.0:
			shield_on = false
	magnet_time = maxf(0.0, magnet_time - dt)
	double_time = maxf(0.0, double_time - dt)
	shake = maxf(0.0, shake - dt * 2.2)
	position = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake * 16.0

	# --- spawning ---
	while distance >= next_spawn_distance:
		_spawn_row()
		next_spawn_distance += _row_gap()
	if distance >= _next_deco_distance:
		_add_deco(-70.0)
		_next_deco_distance = distance + rng.randf_range(120.0, 220.0)

	# --- move and test every object ---
	for i in range(objects.size() - 1, -1, -1):
		var o: Dictionary = objects[i]
		var prev_y: float = float(o["y"])
		o["y"] = prev_y + move
		if o["cat"] == "item" and magnet_time > 0.0:
			var to_pen: Vector2 = Vector2(pen_x - float(o["x"]), pen_y - float(o["y"]))
			if to_pen.length() < 300.0:
				var step: Vector2 = to_pen.normalized() * 700.0 * dt
				o["x"] = float(o["x"]) + step.x
				o["y"] = float(o["y"]) + step.y
		if float(o["y"]) > view.y + 130.0:
			objects.remove_at(i)
			continue
		if _touches_penguin(o, prev_y):
			match str(o["cat"]):
				"item":
					_collect_item(o)
					objects.remove_at(i)
				"power":
					_collect_power(o)
					objects.remove_at(i)
				"obstacle":
					if inv_time <= 0.0:
						_hit_obstacle(o)
						objects.remove_at(i)
						if state == State.OVER:
							return

	for i in range(decos.size() - 1, -1, -1):
		decos[i]["y"] = float(decos[i]["y"]) + move
		if float(decos[i]["y"]) > view.y + 160.0:
			decos.remove_at(i)

	_update_effects(dt)
	_update_hud()


func _touches_penguin(o: Dictionary, prev_y: float) -> bool:
	var hit_y: float = pen_y + 12.0
	var reach: float = float(o["r"]) + PENGUIN_RADIUS
	var hy: float = float(o["hy"])
	for t in [0.0, 0.5, 1.0]:
		var yy: float = lerpf(prev_y, float(o["y"]), t) + hy
		if Vector2(float(o["x"]), yy).distance_to(Vector2(pen_x, hit_y)) < reach:
			return true
	return false


func _collect_item(o: Dictionary) -> void:
	var info: Dictionary = ITEMS[o["kind"]]
	var points: int = int(info["points"])
	if double_time > 0.0:
		points *= 2
	item_score += points
	AudioManager.play_sfx(str(info["sfx"]))
	_add_popup("+%d" % points, Vector2(float(o["x"]), float(o["y"])), Color(1.0, 0.9, 0.5))


func _collect_power(o: Dictionary) -> void:
	AudioManager.play_sfx("powerup")
	var kind: String = str(o["kind"])
	var text: String = ""
	match kind:
		"shield":
			shield_on = true
			shield_time = SHIELD_TIME
			text = "Shield!"
		"magnet":
			magnet_time = MAGNET_TIME
			text = "Magnet!"
		"double":
			double_time = DOUBLE_TIME
			text = "Double points!"
	_add_popup(text, Vector2(float(o["x"]), float(o["y"])), Color(0.8, 0.9, 1.0))


func _hit_obstacle(o: Dictionary) -> void:
	shake = 0.4
	for i in 14:
		sprays.append({
			"x": float(o["x"]), "y": float(o["y"]) + float(o["hy"]),
			"vx": rng.randf_range(-260.0, 260.0), "vy": rng.randf_range(-320.0, 60.0),
			"life": rng.randf_range(0.4, 0.8), "max": 0.8, "r": rng.randf_range(3.0, 7.0),
		})
	if shield_on:
		shield_on = false
		shield_time = 0.0
		AudioManager.play_sfx("hit")
		_add_popup("Blocked!", Vector2(pen_x, pen_y - 90.0), Color(0.7, 0.85, 1.0))
		return
	lives -= 1
	inv_time = INVULNERABLE_TIME
	AudioManager.play_sfx("hit")
	_add_popup("Ouch!", Vector2(pen_x, pen_y - 90.0), Color(1.0, 0.6, 0.65))
	_update_hud()
	if lives <= 0:
		_game_over()


func _update_effects(dt: float) -> void:
	for i in range(popups.size() - 1, -1, -1):
		var p: Dictionary = popups[i]
		p["t"] = float(p["t"]) + dt
		p["y"] = float(p["y"]) - 70.0 * dt
		if float(p["t"]) > 0.9:
			popups.remove_at(i)
	# little snow puffs behind the skates
	if rng.randf() < dt * 40.0:
		sprays.append({
			"x": pen_x + rng.randf_range(-16.0, 16.0), "y": pen_y + 46.0,
			"vx": rng.randf_range(-40.0, 40.0), "vy": rng.randf_range(40.0, 120.0),
			"life": 0.5, "max": 0.5, "r": rng.randf_range(2.0, 4.5),
		})
	for i in range(sprays.size() - 1, -1, -1):
		var s: Dictionary = sprays[i]
		s["life"] = float(s["life"]) - dt
		s["x"] = float(s["x"]) + float(s["vx"]) * dt
		s["y"] = float(s["y"]) + float(s["vy"]) * dt
		if float(s["life"]) <= 0.0:
			sprays.remove_at(i)


func _add_popup(text: String, pos: Vector2, color: Color) -> void:
	popups.append({"text": text, "x": pos.x, "y": pos.y, "t": 0.0, "color": color})


# ============================== SPAWNING ==============================

func _row_gap() -> float:
	var difficulty: float = clampf(time_alive / 130.0, 0.0, 1.0)
	return lerpf(430.0, 250.0, difficulty)


func _lane_x(lane: int) -> float:
	var lane_w: float = (play_right - play_left) / float(LANES)
	return play_left + lane_w * (float(lane) + 0.5)


func _spawn_row() -> void:
	var difficulty: float = clampf(time_alive / 150.0, 0.0, 1.0)
	var lanes: Array = []
	for i in LANES:
		lanes.append(i)
	lanes.shuffle()

	# 1 to 3 obstacles. There are always at least 2 free lanes, so the way is never blocked.
	var count: int = 1
	if rng.randf() < 0.25 + 0.45 * difficulty:
		count += 1
	if rng.randf() < 0.05 + 0.3 * difficulty:
		count += 1
	var kinds: Array = ["snowman", "tree", "rock", "hole"]
	for i in count:
		var lane: int = lanes.pop_back()
		_add_object("obstacle", kinds[rng.randi() % kinds.size()], _lane_x(lane), -100.0)

	# Collectibles in a free lane
	if rng.randf() < 0.8 and not lanes.is_empty():
		var lane2: int = lanes.pop_back()
		var kind: String = "present"
		var roll: float = rng.randf()
		if roll > 0.88:
			kind = "star"
		elif roll > 0.64:
			kind = "bell"
		var how_many: int = 1 + rng.randi() % 4
		for k in how_many:
			_add_object("item", kind, _lane_x(lane2), -100.0 - float(k) * 72.0)

	# Power-ups now and then
	if time_alive >= next_power_time and not lanes.is_empty():
		next_power_time = time_alive + rng.randf_range(18.0, 28.0)
		var pk: Array = ["shield", "magnet", "double"]
		_add_object("power", pk[rng.randi() % pk.size()], _lane_x(lanes.pop_back()), -260.0)


func _add_object(cat: String, kind: String, x: float, y: float) -> void:
	var info: Dictionary
	match cat:
		"obstacle":
			info = OBSTACLES[kind]
		"item":
			info = ITEMS[kind]
		_:
			info = POWERS[kind]
	objects.append({
		"cat": cat, "kind": kind, "x": x, "y": y,
		"tex": info["tex"], "size": info["size"], "r": float(info["r"]),
		"hy": float(info.get("hy", 0.0)), "phase": rng.randf() * TAU,
	})


func _add_deco(y: float) -> void:
	var left_side: bool = rng.randf() < 0.5
	var x: float = track_left + BANK_WIDTH * 0.5 + rng.randf_range(-12.0, 12.0)
	if not left_side:
		x = track_left + TRACK_WIDTH - BANK_WIDTH * 0.5 + rng.randf_range(-12.0, 12.0)
	decos.append({"x": x, "y": y, "scale": rng.randf_range(0.5, 0.72), "left": left_side})


# ============================== HUD ==============================

func _update_hud() -> void:
	score_label.text = str(_get_score())
	for i in hearts.size():
		var heart: TextureRect = hearts[i]
		heart.modulate = Color(1, 1, 1, 1) if i < lives else Color(0.15, 0.17, 0.3, 0.55)
	_set_power_label("shield", shield_time if shield_on else 0.0)
	_set_power_label("magnet", magnet_time)
	_set_power_label("double", double_time)


func _set_power_label(kind: String, seconds: float) -> void:
	var box: Control = power_boxes[kind]
	box.visible = seconds > 0.0
	if seconds > 0.0:
		(power_labels[kind] as Label).text = "%d" % int(ceil(seconds))


# ============================== DRAWING ==============================

func _draw() -> void:
	# 1. icy ground, scrolling downward
	var tile: float = 720.0
	var offset_y: float = fposmod(scroll, tile)
	var start_x: float = fposmod(track_left, tile) - tile
	var y: float = offset_y - tile
	while y < view.y:
		var x: float = start_x
		while x < view.x:
			draw_texture_rect(TEX_ICE, Rect2(x, y, tile, tile), false)
			x += tile
		y += tile

	# 2. snowy banks
	var bank_col: Color = Color(0.97, 0.985, 1.0)
	var bank_edge: Color = Color(0.74, 0.82, 0.95)
	draw_rect(Rect2(0, 0, track_left + BANK_WIDTH, view.y), bank_col)
	draw_rect(Rect2(play_right, 0, view.x - play_right, view.y), bank_col)
	draw_rect(Rect2(track_left + BANK_WIDTH - 5.0, 0, 5.0, view.y), bank_edge)
	draw_rect(Rect2(play_right, 0, 5.0, view.y), bank_edge)
	if view.x > TRACK_WIDTH:
		draw_rect(Rect2(0, 0, track_left, view.y), Color(0.45, 0.55, 0.85, 0.22))
		draw_rect(Rect2(track_left + TRACK_WIDTH, 0, view.x - track_left - TRACK_WIDTH, view.y), Color(0.45, 0.55, 0.85, 0.22))

	# 3. trees along the banks
	for d in decos:
		var sc: float = float(d["scale"])
		var sz: Vector2 = TEX_TREE.get_size() * sc
		var pos: Vector2 = Vector2(float(d["x"]), float(d["y"]))
		draw_texture_rect(TEX_TREE, Rect2(pos - Vector2(sz.x / 2.0, sz.y - 14.0), sz), false)

	# 4. speed streaks
	var streak_alpha: float = clampf((speed - BASE_SPEED) / (MAX_SPEED - BASE_SPEED), 0.0, 1.0) * 0.55
	if streak_alpha > 0.02:
		for i in 9:
			var sx: float = play_left + fposmod(float(i) * 97.0 + 31.0, play_right - play_left)
			var sy: float = fposmod(scroll * 1.4 + float(i) * 211.0, view.y + 200.0) - 100.0
			draw_line(Vector2(sx, sy), Vector2(sx, sy + 60.0 + speed * 0.06), Color(1, 1, 1, streak_alpha), 3.0)

	# 5. objects, far ones first so near ones overlap them
	var sorted: Array = objects.duplicate()
	sorted.sort_custom(func(a, b): return a["y"] < b["y"])
	var clock: float = time_alive
	for o in sorted:
		var tex: Texture2D = o["tex"]
		var sz2: Vector2 = o["size"]
		var center: Vector2 = Vector2(float(o["x"]), float(o["y"]))
		if o["cat"] != "obstacle":
			center.y += sin(clock * 4.0 + float(o["phase"])) * 5.0
		if o["cat"] != "obstacle" or o["kind"] != "hole":
			_draw_shadow(center + Vector2(0, sz2.y * 0.42), sz2.x * 0.4)
		if o["cat"] == "power":
			draw_circle(center, 50.0 + sin(clock * 6.0) * 4.0, Color(1, 1, 1, 0.22))
		draw_texture_rect(tex, Rect2(center - sz2 / 2.0, sz2), false)

	# 6. snow puffs
	for s in sprays:
		var a: float = clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(1, 1, 1, a * 0.9))

	# 7. the penguin
	var blink_hidden: bool = inv_time > 0.0 and int(inv_time * 12.0) % 2 == 0
	if state != State.OVER and not blink_hidden:
		_draw_shadow(Vector2(pen_x, pen_y + 52.0), 40.0)
		var tilt: float = clampf((target_x - pen_x) / 140.0, -1.0, 1.0) * 0.28
		draw_set_transform(Vector2(pen_x, pen_y + 52.0), tilt, Vector2.ONE)
		draw_texture_rect(TEX_PENGUIN, Rect2(-56.0, -122.0, 112.0, 133.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if shield_on:
			var pulse: float = 0.5 + 0.5 * sin(clock * 7.0)
			draw_circle(Vector2(pen_x, pen_y - 10.0), 76.0, Color(0.5, 0.75, 1.0, 0.18 + 0.1 * pulse))
			draw_arc(Vector2(pen_x, pen_y - 10.0), 76.0, 0.0, TAU, 40, Color(0.8, 0.92, 1.0, 0.9), 4.0, true)
		if magnet_time > 0.0:
			draw_arc(Vector2(pen_x, pen_y - 10.0), 110.0 + 8.0 * sin(clock * 8.0), 0.0, TAU, 40, Color(1.0, 0.5, 0.6, 0.5), 3.0, true)

	# 8. floating "+10" texts
	var font: Font = ThemeDB.fallback_font
	for p in popups:
		var fade: float = 1.0 - float(p["t"]) / 0.9
		var col: Color = p["color"]
		col.a = fade
		var outline_col: Color = Color(0.1, 0.12, 0.3, fade)
		var pos2: Vector2 = Vector2(float(p["x"]) - 120.0, float(p["y"]))
		draw_string_outline(font, pos2, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, 240.0, 34, 8, outline_col)
		draw_string(font, pos2, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, 240.0, 34, col)


func _draw_shadow(pos: Vector2, radius: float) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, radius, Color(0.25, 0.35, 0.65, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
