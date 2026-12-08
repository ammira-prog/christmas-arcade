extends Node2D
## GAME 2 - CHRISTMAS JIGSAW
## One picture cut into exactly 100 interlocking pieces (10 x 10).
##
## How the pieces get their shape:
##  * Every edge between two neighbours is ONE curve with a round "knob".
##  * One piece sticks the knob out, the other piece has the matching hole.
##  * Each piece is a Polygon2D (a flat shape) that shows only its own part of the picture.
## All piece positions are measured in picture pixels; the "board" node scales everything
## to fit the screen, so the puzzle works on any screen size.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Overlay = preload("res://scripts/ui/overlay_panel.gd")

const TEX: Texture2D = preload("res://assets/jigsaw/christmas_party.png")
const COLS: int = 10
const ROWS: int = 10
const PUZZLE_SEED: int = 20261225
const KNOB_SCALE: float = 1.2
const CURVE_STEPS: int = 12
const SNAP_FRACTION: float = 0.34      # how close (as a fraction of a piece) counts as "in place"
const HUD_HEIGHT: float = 134.0

# One knob, described as 6 curves. Numbers are (along the edge, outward) in "piece units".
const KNOB: Array = [
	[Vector2(0.34, 0.0), Vector2(0.43, 0.0), Vector2(0.44, 0.06), Vector2(0.43, 0.10)],
	[Vector2(0.43, 0.10), Vector2(0.41, 0.14), Vector2(0.36, 0.17), Vector2(0.36, 0.21)],
	[Vector2(0.36, 0.21), Vector2(0.36, 0.26), Vector2(0.42, 0.29), Vector2(0.50, 0.29)],
	[Vector2(0.50, 0.29), Vector2(0.58, 0.29), Vector2(0.64, 0.26), Vector2(0.64, 0.21)],
	[Vector2(0.64, 0.21), Vector2(0.64, 0.17), Vector2(0.59, 0.14), Vector2(0.57, 0.10)],
	[Vector2(0.57, 0.10), Vector2(0.56, 0.06), Vector2(0.57, 0.0), Vector2(0.66, 0.0)],
]


class Piece extends Node2D:
	var index: int = 0
	var home: Vector2 = Vector2.ZERO          # where this piece belongs (picture pixels)
	var outline: PackedVector2Array = PackedVector2Array()
	var placed: bool = false
	var shadow: Polygon2D
	var body: Polygon2D
	var line: Line2D


var cw: float = 108.0       # width of one grid cell in picture pixels
var ch: float = 144.0       # height of one grid cell
var shape_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var h_edges: Array = []     # horizontal edges, left to right
var v_edges: Array = []     # vertical edges, top to bottom

var view: Vector2 = Vector2(720, 1280)
var board_rect: Rect2 = Rect2()
var tray_rect: Rect2 = Rect2()
var board: Node2D
var placed_layer: Node2D
var loose_layer: Node2D
var pieces: Array = []
var placed_count: int = 0
var dragging: Piece = null
var drag_offset: Vector2 = Vector2.ZERO
var elapsed: float = 0.0
var finished: bool = false
var _save_timer: float = 0.0

var ui: CanvasLayer
var hud_margin: MarginContainer
var counter_label: Label
var overlay: Control = null
var preview: Control = null


func _ready() -> void:
	rng.randomize()
	cw = float(TEX.get_width()) / float(COLS)
	ch = float(TEX.get_height()) / float(ROWS)
	_build_background()
	board = Node2D.new()
	add_child(board)
	placed_layer = Node2D.new()
	board.add_child(placed_layer)
	loose_layer = Node2D.new()
	board.add_child(loose_layer)
	_build_ui()
	_build_edges()
	get_viewport().size_changed.connect(_on_resized)
	_update_layout()
	_build_pieces()
	_load_progress()
	AudioManager.play_music("jigsaw")


func _build_background() -> void:
	var bg_layer: CanvasLayer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	var root: Control = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.make_background(root)


# ============================== PIECE SHAPES ==============================

func _build_edges() -> void:
	shape_rng.seed = PUZZLE_SEED
	h_edges = []
	for r in range(ROWS + 1):
		var row: Array = []
		for c in range(COLS):
			var sign_val: int = 0
			if r > 0 and r < ROWS:
				sign_val = 1 if shape_rng.randf() < 0.5 else -1
			row.append(_make_edge(Vector2(c * cw, r * ch), Vector2.RIGHT, Vector2.UP, cw, sign_val))
		h_edges.append(row)
	v_edges = []
	for r in range(ROWS):
		var row2: Array = []
		for c in range(COLS + 1):
			var sign_val2: int = 0
			if c > 0 and c < COLS:
				sign_val2 = 1 if shape_rng.randf() < 0.5 else -1
			row2.append(_make_edge(Vector2(c * cw, r * ch), Vector2.DOWN, Vector2.LEFT, ch, sign_val2))
		v_edges.append(row2)


## Builds the points of one edge. sign_val: +1 = knob sticks out to the "normal" side,
## -1 = knob sticks out to the other side, 0 = flat (outer border of the puzzle).
func _make_edge(start: Vector2, dir: Vector2, normal: Vector2, length: float, sign_val: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(start)
	if sign_val == 0:
		pts.append(start + dir * length)
		return pts
	var m: float = minf(cw, ch)
	var shift: float = shape_rng.randf_range(-0.05, 0.05)
	var hs: float = shape_rng.randf_range(0.92, 1.08) * KNOB_SCALE
	var ws: float = shape_rng.randf_range(0.94, 1.06) * KNOB_SCALE
	var side: float = float(sign_val)
	var first: bool = true
	for seg in KNOB:
		var p0: Vector2 = seg[0]
		var p1: Vector2 = seg[1]
		var p2: Vector2 = seg[2]
		var p3: Vector2 = seg[3]
		if first:
			pts.append(_knob_point(start, dir, normal, length, m, shift, hs, ws, side, p0))
			first = false
		for step in range(1, CURVE_STEPS + 1):
			var t: float = float(step) / float(CURVE_STEPS)
			var mt: float = 1.0 - t
			var uv: Vector2 = p0 * (mt * mt * mt) + p1 * (3.0 * mt * mt * t) + p2 * (3.0 * mt * t * t) + p3 * (t * t * t)
			pts.append(_knob_point(start, dir, normal, length, m, shift, hs, ws, side, uv))
	pts.append(start + dir * length)
	return pts


func _knob_point(start: Vector2, dir: Vector2, normal: Vector2, length: float, m: float, shift: float, hs: float, ws: float, side: float, uv: Vector2) -> Vector2:
	var along: float = length * 0.5 + ((uv.x - 0.5) * ws + shift) * m
	var across: float = uv.y * m * hs
	return start + dir * along + normal * (side * across)


func _reversed(src: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i in range(src.size() - 1, -1, -1):
		out.append(src[i])
	return out


func _piece_outline_absolute(r: int, c: int) -> PackedVector2Array:
	var top: PackedVector2Array = h_edges[r][c]
	var right: PackedVector2Array = v_edges[r][c + 1]
	var bottom: PackedVector2Array = _reversed(h_edges[r + 1][c])
	var left: PackedVector2Array = _reversed(v_edges[r][c])
	var pts: PackedVector2Array = PackedVector2Array()
	for arr in [top, right, bottom, left]:
		for i in range(arr.size() - 1):   # the last point is the first point of the next edge
			pts.append(arr[i])
	return pts


func _create_piece(r: int, c: int) -> Piece:
	var piece: Piece = Piece.new()
	piece.index = r * COLS + c
	piece.home = Vector2(c * cw, r * ch)
	var absolute: PackedVector2Array = _piece_outline_absolute(r, c)
	var local: PackedVector2Array = PackedVector2Array()
	for pt in absolute:
		local.append(pt - piece.home)
	piece.outline = local

	var shadow: Polygon2D = Polygon2D.new()
	shadow.polygon = local
	shadow.color = Color(0, 0, 0, 0.4)
	shadow.position = Vector2(9, 12)
	shadow.visible = false
	piece.add_child(shadow)
	piece.shadow = shadow

	var body: Polygon2D = Polygon2D.new()
	body.texture = TEX
	body.polygon = local
	body.uv = absolute          # picture pixels: this is what cuts the piece out of the picture
	piece.add_child(body)
	piece.body = body

	var line: Line2D = Line2D.new()
	line.points = local
	line.closed = true
	line.width = 2.6
	line.default_color = Color(0.04, 0.06, 0.2, 0.7)
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.antialiased = true
	piece.add_child(line)
	piece.line = line
	return piece


func _build_pieces() -> void:
	for p in pieces:
		p.queue_free()
	pieces.clear()
	placed_count = 0
	var order: Array = []
	for i in ROWS * COLS:
		order.append(i)
	order.shuffle()
	for i in order:
		var r: int = int(i / COLS)
		var c: int = int(i % COLS)
		var piece: Piece = _create_piece(r, c)
		piece.position = piece.home
		loose_layer.add_child(piece)
		pieces.append(piece)
	pieces.sort_custom(func(a, b): return a.index < b.index)


# ============================== LAYOUT ==============================

func _update_layout() -> void:
	view = get_viewport_rect().size
	var margin: float = 18.0
	var aspect: float = float(COLS) * cw / (float(ROWS) * ch)
	if view.x < view.y:
		# tall screen (phone): board on top, tray for loose pieces underneath
		var bh: float = minf(view.y * 0.56, (view.x - 2.0 * margin) / aspect)
		var bw: float = bh * aspect
		board_rect = Rect2((view.x - bw) / 2.0, HUD_HEIGHT, bw, bh)
		var tray_top: float = board_rect.end.y + 16.0
		tray_rect = Rect2(margin, tray_top, view.x - 2.0 * margin, view.y - tray_top - margin)
	else:
		# wide screen (PC): board on the left, tray on the right
		var bh2: float = view.y - HUD_HEIGHT - margin
		var bw2: float = minf(bh2 * aspect, view.x * 0.55)
		bh2 = bw2 / aspect
		board_rect = Rect2(margin + 10.0, HUD_HEIGHT, bw2, bh2)
		var tray_left: float = board_rect.end.x + 24.0
		tray_rect = Rect2(tray_left, HUD_HEIGHT, view.x - tray_left - margin, view.y - HUD_HEIGHT - margin)
	var s: float = board_rect.size.x / (float(COLS) * cw)
	board.scale = Vector2(s, s)
	board.position = board_rect.position
	queue_redraw()


func _on_resized() -> void:
	_update_layout()
	for p in pieces:
		var piece: Piece = p
		if not piece.placed:
			_keep_on_screen(piece, true)


func _piece_screen_center(piece: Piece) -> Vector2:
	return board.position + (piece.position + Vector2(cw, ch) * 0.5) * board.scale.x


func _scatter(piece: Piece) -> void:
	var s: float = board.scale.x
	var half: Vector2 = Vector2(cw, ch) * s * 0.5
	var area: Rect2 = tray_rect.grow_individual(-half.x, -half.y, -half.x, -half.y)
	if area.size.x < 10.0 or area.size.y < 10.0:
		area = tray_rect
	var spot: Vector2 = Vector2(
		rng.randf_range(area.position.x, area.end.x),
		rng.randf_range(area.position.y, area.end.y))
	piece.position = (spot - board.position) / s - Vector2(cw, ch) * 0.5


func _keep_on_screen(piece: Piece, rescatter_if_lost: bool) -> void:
	var c: Vector2 = _piece_screen_center(piece)
	var lo: Vector2 = Vector2(24.0, HUD_HEIGHT)
	var hi: Vector2 = Vector2(view.x - 24.0, view.y - 24.0)
	if rescatter_if_lost and (c.x < 0.0 or c.y < 0.0 or c.x > view.x or c.y > view.y):
		_scatter(piece)
		return
	var clamped: Vector2 = c.clamp(lo, hi)
	piece.position += (clamped - c) / board.scale.x


func _draw() -> void:
	var frame: Rect2 = board_rect.grow(10.0)
	draw_rect(frame, Color(0.07, 0.09, 0.24, 0.75))
	draw_rect(board_rect, Color(0.15, 0.19, 0.42, 0.85))
	draw_texture_rect(TEX, board_rect, false, Color(1, 1, 1, 0.12))
	draw_rect(frame, Color(1.0, 0.82, 0.42, 0.9), false, 3.0)
	draw_rect(tray_rect.grow(6.0), Color(0.05, 0.07, 0.2, 0.35))


# ============================== UI ==============================

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud_margin = MarginContainer.new()
	hud_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_margin.add_theme_constant_override("margin_top", 12)
	hud_margin.add_theme_constant_override("margin_left", 14)
	hud_margin.add_theme_constant_override("margin_right", 14)
	ui.add_child(hud_margin)
	hud_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	hud_margin.add_child(column)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var buttons: Array = [
		["Menu", "_on_menu_pressed"], ["Preview", "_on_preview_pressed"],
		["Shuffle", "_on_shuffle_pressed"], ["Restart", "_on_restart_pressed"],
	]
	for b in buttons:
		var btn: Button = UIKit.make_button(str(b[0]), "soft", 24, Vector2(0, 62))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(Callable(self, str(b[1])))
		row.add_child(btn)

	counter_label = UIKit.make_label("", 28, UIKit.COL_GOLD)
	counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(counter_label)


func _update_counter() -> void:
	counter_label.text = "Pieces: %d / %d      %s" % [placed_count, ROWS * COLS, UIKit.fmt_time(elapsed)]


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("click")
	_save_progress()
	Game.go_to_menu()


func _on_shuffle_pressed() -> void:
	AudioManager.play_sfx("click")
	if finished:
		return
	var loose: Array = []
	for p in pieces:
		var piece: Piece = p
		if not piece.placed:
			loose.append(piece)
	loose.shuffle()
	for piece2 in loose:
		_scatter(piece2)
		loose_layer.move_child(piece2, -1)
	_save_progress()


func _on_restart_pressed() -> void:
	AudioManager.play_sfx("click")
	_show_overlay("Start over?", "All pieces will be mixed up again.", [
		{"id": "restart", "text": "Yes, restart", "kind": "primary"},
		{"id": "cancel", "text": "Keep playing", "kind": "soft"},
	])


func _on_preview_pressed() -> void:
	AudioManager.play_sfx("click")
	if preview != null:
		return
	preview = Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.14, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pic: TextureRect = TextureRect.new()
	pic.texture = TEX
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 36)
	var hint: Label = UIKit.make_label("Tap anywhere to close", 28, UIKit.COL_GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	preview.gui_input.connect(_on_preview_input)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		preview.queue_free()
		preview = null


func _show_overlay(title: String, message: String, buttons: Array, celebrate: bool = false) -> void:
	_close_overlay()
	dragging = null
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
		"restart", "again":
			_close_overlay()
			_new_puzzle()
		"cancel":
			_close_overlay()
		"menu":
			_save_progress()
			Game.go_to_menu()


# ============================== PLAYING ==============================

func _process(delta: float) -> void:
	if finished or overlay != null or preview != null:
		return
	elapsed += delta
	_save_timer += delta
	if _save_timer > 15.0:
		_save_timer = 0.0
		_save_progress()
	_update_counter()


func _unhandled_input(event: InputEvent) -> void:
	if finished or overlay != null or preview != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_try_pick()
		else:
			_drop()
	elif event is InputEventMouseMotion and dragging != null:
		_drag()


func _try_pick() -> void:
	var local_mouse: Vector2 = board.get_local_mouse_position()
	var found: Piece = null
	var children: Array = loose_layer.get_children()
	# Top-most piece first, so overlapping pieces behave naturally.
	for i in range(children.size() - 1, -1, -1):
		var piece: Piece = children[i]
		if Geometry2D.is_point_in_polygon(local_mouse - piece.position, piece.outline):
			found = piece
			break
	if found == null:
		# Forgiving fallback for fingers: pick the top-most piece whose middle is close.
		var reach: float = minf(cw, ch) * 0.42
		for i in range(children.size() - 1, -1, -1):
			var piece2: Piece = children[i]
			if (piece2.position + Vector2(cw, ch) * 0.5).distance_to(local_mouse) < reach:
				found = piece2
				break
	if found == null:
		return
	dragging = found
	drag_offset = found.position - local_mouse
	loose_layer.move_child(found, -1)
	found.shadow.visible = true


func _drag() -> void:
	var local_mouse: Vector2 = board.get_local_mouse_position()
	dragging.position = local_mouse + drag_offset
	_keep_on_screen(dragging, false)


func _drop() -> void:
	if dragging == null:
		return
	var piece: Piece = dragging
	dragging = null
	piece.shadow.visible = false
	var reach: float = minf(cw, ch) * SNAP_FRACTION
	if piece.position.distance_to(piece.home) <= reach:
		_place_piece(piece, true)
		if placed_count >= ROWS * COLS:
			_finish(true)
	_save_progress()


func _place_piece(piece: Piece, with_effects: bool) -> void:
	piece.placed = true
	piece.position = piece.home
	if piece.get_parent() != placed_layer:
		piece.get_parent().remove_child(piece)
		placed_layer.add_child(piece)
	piece.position = piece.home
	piece.line.default_color = Color(0.04, 0.06, 0.2, 0.22)
	placed_count += 1
	_update_counter()
	if with_effects:
		AudioManager.play_sfx("snap")
		piece.body.color = Color(1.7, 1.7, 1.5, 1.0)
		var tween: Tween = create_tween()
		tween.tween_property(piece.body, "color", Color(1, 1, 1, 1), 0.45)


func _finish(celebrate: bool) -> void:
	finished = true
	dragging = null
	if celebrate:
		AudioManager.play_sfx("win")
	var best: float = float(SaveManager.get_value("jigsaw", "best_time", 0.0))
	if celebrate and (best <= 0.0 or elapsed < best):
		SaveManager.set_value("jigsaw", "best_time", elapsed, false)
	SaveManager.set_value("jigsaw", "completed", true, false)
	_save_progress()
	_show_overlay("Puzzle complete!", "All 100 pieces are in place.\nTime: %s\nMerry Christmas!" % UIKit.fmt_time(elapsed), [
		{"id": "again", "text": "New puzzle", "kind": "primary"},
		{"id": "menu", "text": "Main menu", "kind": "soft"},
	], celebrate)


func _new_puzzle() -> void:
	finished = false
	elapsed = 0.0
	_save_timer = 0.0
	dragging = null
	SaveManager.set_value("jigsaw", "completed", false, false)
	SaveManager.set_value("jigsaw", "placed", [], false)
	SaveManager.set_value("jigsaw", "loose", {}, false)
	SaveManager.set_value("jigsaw", "elapsed", 0.0, false)
	SaveManager.save_data()
	_build_pieces()
	for p in pieces:
		_scatter(p)
	_update_counter()


# ============================== SAVING ==============================

func _save_progress() -> void:
	var placed_list: Array = []
	var loose: Dictionary = {}
	for p in pieces:
		var piece: Piece = p
		if piece.placed:
			placed_list.append(piece.index)
		else:
			loose[str(piece.index)] = [snappedf(piece.position.x, 0.1), snappedf(piece.position.y, 0.1)]
	SaveManager.set_value("jigsaw", "placed", placed_list, false)
	SaveManager.set_value("jigsaw", "loose", loose, false)
	SaveManager.set_value("jigsaw", "elapsed", elapsed, false)
	SaveManager.save_data()


func _load_progress() -> void:
	elapsed = float(SaveManager.get_value("jigsaw", "elapsed", 0.0))
	var placed_set: Dictionary = {}
	for v in SaveManager.get_value("jigsaw", "placed", []):
		placed_set[int(v)] = true
	var loose: Dictionary = SaveManager.get_value("jigsaw", "loose", {})
	for p in pieces:
		var piece: Piece = p
		if placed_set.has(piece.index):
			_place_piece(piece, false)
		elif loose.has(str(piece.index)):
			var xy: Array = loose[str(piece.index)]
			piece.position = Vector2(float(xy[0]), float(xy[1]))
			_keep_on_screen(piece, true)
		else:
			_scatter(piece)
	_update_counter()
	if placed_count >= ROWS * COLS:
		_finish(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if pieces.size() > 0:
			_save_progress()
