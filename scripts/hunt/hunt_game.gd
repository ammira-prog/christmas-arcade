extends Control
## GAME 3 - THE CHRISTMAS HUNT
## One big picture, exactly 24 hidden objects. Tap them in the picture, or use Hint.
## Wrong taps cost nothing. The list of objects lives in res://data/hunt_data.gd.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Overlay = preload("res://scripts/ui/overlay_panel.gd")
const HuntView = preload("res://scripts/hunt/hunt_view.gd")
const HuntData = preload("res://data/hunt_data.gd")

const SCENE_TEX: Texture2D = preload("res://assets/hunt/scene.png")
const CHECK_TEX: Texture2D = preload("res://assets/ui/check.png")
const TOP_BAR_HEIGHT: float = 92.0
const HINT_SECONDS: float = 3.5
const HINT_COOLDOWN: float = 5.0
const HINT_RADIUS: float = 190.0

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var found: Dictionary = {}            # object id -> true
var rows: Dictionary = {}             # object id -> {"panel": PanelContainer, "icon": TextureRect, "label": Label}
var selected_id: String = ""
var elapsed: float = 0.0
var finished: bool = false
var hint_cooldown: float = 0.0
var _save_timer: float = 0.0

var view: HuntView
var top_bar: HBoxContainer
var counter_label: Label
var hint_button: Button
var list_panel: PanelContainer
var grid: GridContainer
var overlay: Control = null


func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.make_background(self)

	view = HuntView.new()
	add_child(view)
	view.set_picture(SCENE_TEX)
	view.tapped.connect(_on_view_tapped)

	_build_list()
	_build_top_bar()

	get_viewport().size_changed.connect(_layout)
	_layout()
	_load_progress()
	AudioManager.play_music("hunt")


# ============================== UI ==============================

func _build_top_bar() -> void:
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	add_child(top_bar)

	var menu_btn: Button = UIKit.make_button("Menu", "soft", 22, Vector2(104, 64))
	menu_btn.pressed.connect(_on_menu_pressed)
	top_bar.add_child(menu_btn)

	counter_label = UIKit.make_label("Found 0 / 24", 26, UIKit.COL_GOLD)
	counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(counter_label)

	hint_button = UIKit.make_button("Hint", "primary", 22, Vector2(104, 64))
	hint_button.pressed.connect(_on_hint_pressed)
	top_bar.add_child(hint_button)

	var plus_btn: Button = UIKit.make_button("+", "soft", 30, Vector2(60, 64))
	plus_btn.pressed.connect(_on_zoom.bind(1.4))
	top_bar.add_child(plus_btn)

	var minus_btn: Button = UIKit.make_button("-", "soft", 30, Vector2(60, 64))
	minus_btn.pressed.connect(_on_zoom.bind(1.0 / 1.4))
	top_bar.add_child(minus_btn)

	var restart_btn: Button = UIKit.make_button("Redo", "soft", 22, Vector2(96, 64))
	restart_btn.pressed.connect(_on_restart_pressed)
	top_bar.add_child(restart_btn)


func _build_list() -> void:
	list_panel = PanelContainer.new()
	list_panel.add_theme_stylebox_override("panel", UIKit.style_box(Color(0.08, 0.1, 0.27, 0.96), UIKit.COL_LAVENDER, 18, 3, 8))
	add_child(list_panel)
	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	list_panel.add_child(grid)

	for obj in HuntData.OBJECTS:
		var id: String = str(obj["id"])
		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(0, 42)
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.gui_input.connect(_on_row_input.bind(id))
		var box: HBoxContainer = HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(box)
		var icon: TextureRect = TextureRect.new()
		icon.visible = false   # no picture hints: the icon only appears (as a check mark) once found
		icon.custom_minimum_size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var label: Label = UIKit.make_label(str(obj["name"]), 16, UIKit.COL_ICE, false)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(label)
		grid.add_child(panel)
		rows[id] = {"panel": panel, "icon": icon, "label": label}
		_style_row(id)


func _style_row(id: String) -> void:
	var r: Dictionary = rows[id]
	var panel: PanelContainer = r["panel"]
	var icon: TextureRect = r["icon"]
	var label: Label = r["label"]
	if found.has(id):
		panel.add_theme_stylebox_override("panel", UIKit.style_box(Color(0.16, 0.45, 0.3, 0.95), Color(0.5, 1.0, 0.65), 12, 2, 4))
		icon.texture = CHECK_TEX
		icon.visible = true
		label.add_theme_color_override("font_color", Color(0.78, 1.0, 0.85))
	else:
		var border: Color = UIKit.COL_GOLD if id == selected_id else Color(0.3, 0.35, 0.62)
		panel.add_theme_stylebox_override("panel", UIKit.style_box(Color(0.14, 0.17, 0.38, 0.95), border, 12, 3 if id == selected_id else 2, 4))
		icon.texture = null
		icon.visible = false
		label.add_theme_color_override("font_color", UIKit.COL_ICE)


func _layout() -> void:
	var vs: Vector2 = get_viewport_rect().size
	var landscape: bool = vs.x > vs.y
	top_bar.position = Vector2(10, 12)
	top_bar.size = Vector2(vs.x - 20.0 if not landscape else vs.x - 20.0, TOP_BAR_HEIGHT - 20.0)
	var rows_count: int
	if landscape:
		grid.columns = 2
		var panel_w: float = 560.0
		list_panel.position = Vector2(vs.x - panel_w - 8.0, TOP_BAR_HEIGHT)
		list_panel.size = Vector2(panel_w, vs.y - TOP_BAR_HEIGHT - 8.0)
		view.position = Vector2(0, TOP_BAR_HEIGHT)
		view.size = Vector2(vs.x - panel_w - 16.0, vs.y - TOP_BAR_HEIGHT - 8.0)
	else:
		grid.columns = 3
		rows_count = int(ceil(float(HuntData.OBJECTS.size()) / 3.0))
		var panel_h: float = float(rows_count) * 47.0 + 24.0
		list_panel.position = Vector2(8, vs.y - panel_h - 8.0)
		list_panel.size = Vector2(vs.x - 16.0, panel_h)
		view.position = Vector2(0, TOP_BAR_HEIGHT)
		view.size = Vector2(vs.x, vs.y - TOP_BAR_HEIGHT - panel_h - 16.0)


# ============================== PLAYING ==============================

func _process(delta: float) -> void:
	if finished or overlay != null:
		return
	elapsed += delta
	_save_timer += delta
	if _save_timer > 15.0:
		_save_timer = 0.0
		_save_progress()
	if hint_cooldown > 0.0:
		hint_cooldown = maxf(0.0, hint_cooldown - delta)
		hint_button.disabled = hint_cooldown > 0.0
		hint_button.text = "Hint" if hint_cooldown <= 0.0 else str(int(ceil(hint_cooldown)))


func _on_view_tapped(image_pos: Vector2) -> void:
	if finished or overlay != null:
		return
	var best_id: String = ""
	var best_score: float = 999.0
	var best_area: Array = []
	for obj in HuntData.OBJECTS:
		var id: String = str(obj["id"])
		if found.has(id):
			continue
		for area in obj["areas"]:
			var center: Vector2 = Vector2(float(area[0]), float(area[1]))
			# Make small objects easier to hit when the picture is zoomed out.
			var reach: float = maxf(float(area[2]), 30.0 / view.zoom)
			var d: float = image_pos.distance_to(center)
			if d <= reach and d / reach < best_score:
				best_score = d / reach
				best_id = id
				best_area = area
	if best_id == "":
		AudioManager.play_sfx("wrong")
		view.add_ripple(image_pos)
		return
	_mark_found(best_id, Vector2(float(best_area[0]), float(best_area[1])), float(best_area[2]), true)


func _mark_found(id: String, pos: Vector2, radius: float, with_effects: bool) -> void:
	found[id] = true
	view.markers.append({"pos": pos, "r": radius})
	view.queue_redraw()
	if selected_id == id:
		selected_id = ""
	_style_row(id)
	_update_counter()
	if with_effects:
		AudioManager.play_sfx("found")
		_save_progress()
		if found.size() >= HuntData.OBJECTS.size():
			_finish(true)


func _update_counter() -> void:
	counter_label.text = "Found %d / %d" % [found.size(), HuntData.OBJECTS.size()]


func _on_row_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if found.has(id) or finished:
			return
		var old: String = selected_id
		selected_id = "" if selected_id == id else id
		AudioManager.play_sfx("click")
		if old != "" and rows.has(old):
			_style_row(old)
		_style_row(id)


func _on_hint_pressed() -> void:
	if finished or hint_cooldown > 0.0:
		return
	var target: Dictionary = {}
	if selected_id != "":
		for obj in HuntData.OBJECTS:
			if str(obj["id"]) == selected_id:
				target = obj
	if target.is_empty():
		var remaining: Array = []
		for obj in HuntData.OBJECTS:
			if not found.has(str(obj["id"])):
				remaining.append(obj)
		if remaining.is_empty():
			return
		target = remaining[rng.randi() % remaining.size()]
	var area: Array = target["areas"][0]
	var center: Vector2 = Vector2(float(area[0]), float(area[1]))
	# The ring is NOT centred on the object, so you still have to look for it.
	var jitter: Vector2 = Vector2.from_angle(rng.randf() * TAU) * HINT_RADIUS * 0.35
	var ring_center: Vector2 = center + jitter
	view.ensure_visible(ring_center)
	view.show_hint(ring_center, HINT_RADIUS, HINT_SECONDS)
	hint_cooldown = HINT_COOLDOWN
	AudioManager.play_sfx("hint")


func _on_zoom(factor: float) -> void:
	AudioManager.play_sfx("click")
	view.zoom_center(factor)


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("click")
	_save_progress()
	Game.go_to_menu()


func _on_restart_pressed() -> void:
	AudioManager.play_sfx("click")
	_show_overlay("Start over?", "All 24 objects will be hidden again.", [
		{"id": "restart", "text": "Yes, restart", "kind": "primary"},
		{"id": "cancel", "text": "Keep playing", "kind": "soft"},
	])


func _show_overlay(title: String, message: String, buttons: Array, celebrate: bool = false) -> void:
	_close_overlay()
	var o = Overlay.new()
	o.setup(title, message, buttons, celebrate)
	o.chosen.connect(_on_overlay_choice)
	add_child(o)
	overlay = o


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _on_overlay_choice(id: String) -> void:
	match id:
		"restart", "again":
			_close_overlay()
			_new_game()
		"cancel":
			_close_overlay()
		"menu":
			_save_progress()
			Game.go_to_menu()


func _finish(celebrate: bool) -> void:
	finished = true
	if celebrate:
		AudioManager.play_sfx("win")
	var best: float = float(SaveManager.get_value("hunt", "best_time", 0.0))
	if celebrate and (best <= 0.0 or elapsed < best):
		SaveManager.set_value("hunt", "best_time", elapsed, false)
	SaveManager.set_value("hunt", "completed", true, false)
	_save_progress()
	_show_overlay("You found them all!", "All 24 hidden objects discovered.\nTime: %s\nMerry Christmas!" % UIKit.fmt_time(elapsed), [
		{"id": "again", "text": "Play again", "kind": "primary"},
		{"id": "menu", "text": "Main menu", "kind": "soft"},
	], celebrate)


func _new_game() -> void:
	finished = false
	found.clear()
	selected_id = ""
	elapsed = 0.0
	hint_cooldown = 0.0
	hint_button.disabled = false
	hint_button.text = "Hint"
	view.markers.clear()
	view.hint_time = 0.0
	view.set_picture(SCENE_TEX)
	for id in rows.keys():
		_style_row(str(id))
	SaveManager.set_value("hunt", "completed", false, false)
	SaveManager.set_value("hunt", "found", [], false)
	SaveManager.set_value("hunt", "elapsed", 0.0, false)
	SaveManager.save_data()
	_update_counter()


# ============================== SAVING ==============================

func _save_progress() -> void:
	var ids: Array = found.keys()
	SaveManager.set_value("hunt", "found", ids, false)
	SaveManager.set_value("hunt", "elapsed", elapsed, false)
	SaveManager.save_data()


func _load_progress() -> void:
	elapsed = float(SaveManager.get_value("hunt", "elapsed", 0.0))
	var saved: Array = SaveManager.get_value("hunt", "found", [])
	for obj in HuntData.OBJECTS:
		var id: String = str(obj["id"])
		if saved.has(id):
			var area: Array = obj["areas"][0]
			_mark_found(id, Vector2(float(area[0]), float(area[1])), float(area[2]), false)
	_update_counter()
	if found.size() >= HuntData.OBJECTS.size():
		_finish(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if rows.size() > 0:
			_save_progress()
