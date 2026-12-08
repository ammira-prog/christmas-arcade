extends Control
## The Christmas Arcade main menu: three game cards, snow, and music/sound switches.
## It only decides WHICH game to open. The games never depend on this script.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Snowfall = preload("res://scripts/ui/snowfall.gd")

const CARD_MAX_WIDTH: float = 640.0

var _margin: MarginContainer
var _music_btn: Button
var _sfx_btn: Button
var _progress: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIKit.make_background(self)

	var snow = Snowfall.new()
	snow.flake_count = 80
	add_child(snow)

	_margin = MarginContainer.new()
	add_child(_margin)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_top", 40)
	_margin.add_theme_constant_override("margin_bottom", 30)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	_margin.add_child(column)

	var title: Label = UIKit.make_label("A CHRISTMAS ARCADE", 52, UIKit.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var subtitle: Label = UIKit.make_label("made with a little love & lots of silliness", 24, UIKit.COL_LAVENDER)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var cards: Array = [
		{"key": "penguin", "title": "Operation: Slippery Penguin", "image": "res://assets/ui/card_penguin.png", "scene": Game.PENGUIN_SCENE},
		{"key": "jigsaw", "title": "Christmas Jigsaw", "image": "res://assets/ui/card_jigsaw.png", "scene": Game.JIGSAW_SCENE},
		{"key": "hunt", "title": "The Christmas Hunt", "image": "res://assets/ui/card_hunt.png", "scene": Game.HUNT_SCENE},
	]
	var index: int = 0
	for c in cards:
		var card: Control = _make_card(str(c["key"]), str(c["title"]), str(c["image"]), str(c["scene"]))
		column.add_child(card)
		card.modulate.a = 0.0
		var tween: Tween = create_tween()
		tween.tween_property(card, "modulate:a", 1.0, 0.45).set_delay(0.12 * index)
		index += 1

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	var settings: HBoxContainer = HBoxContainer.new()
	settings.add_theme_constant_override("separation", 16)
	column.add_child(settings)
	_music_btn = UIKit.make_button("", "soft", 24, Vector2(0, 62))
	_music_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_btn.pressed.connect(_on_music_pressed)
	settings.add_child(_music_btn)
	_sfx_btn = UIKit.make_button("", "soft", 24, Vector2(0, 62))
	_sfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_btn.pressed.connect(_on_sfx_pressed)
	settings.add_child(_sfx_btn)
	var info_btn: Button = UIKit.make_button("i", "soft", 30, Vector2(62, 62))
	info_btn.pressed.connect(_show_credits)
	settings.add_child(info_btn)

	_refresh_settings()
	_refresh_progress()
	get_viewport().size_changed.connect(_update_margins)
	_update_margins()
	AudioManager.play_music()


func _update_margins() -> void:
	var width: float = get_viewport_rect().size.x
	var side: int = int(maxf(28.0, (width - CARD_MAX_WIDTH) / 2.0))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)


func _make_card(key: String, title: String, image_path: String, scene_path: String) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.style_box(Color(0.12, 0.15, 0.36, 0.93), UIKit.COL_LAVENDER, 28, 3, 10))

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var image: TextureRect = TextureRect.new()
	image.texture = load(image_path)
	image.custom_minimum_size = Vector2(0, 190)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.clip_contents = true
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(image)

	var title_label: Label = UIKit.make_label(title, 32, UIKit.COL_GOLD)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title_label)

	var progress_label: Label = UIKit.make_label("", 23, UIKit.COL_ICE, false)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(progress_label)
	_progress[key] = progress_label

	# An invisible button on top of the card makes the whole card clickable.
	var button: Button = Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	button.pressed.connect(_on_card_pressed.bind(scene_path))
	button.button_down.connect(_set_card_pressed.bind(panel, true))
	button.button_up.connect(_set_card_pressed.bind(panel, false))
	panel.add_child(button)
	return panel


func _set_card_pressed(panel: Control, is_down: bool) -> void:
	panel.self_modulate = Color(0.82, 0.82, 0.95) if is_down else Color(1, 1, 1)


func _on_card_pressed(scene_path: String) -> void:
	AudioManager.play_sfx("click")
	Game.change_scene(scene_path)


func _refresh_progress() -> void:
	var best: int = int(SaveManager.get_value("penguin", "high_score", 0))
	(_progress["penguin"] as Label).text = "Best score: %d" % best

	var jig_done: bool = bool(SaveManager.get_value("jigsaw", "completed", false))
	var placed: Array = SaveManager.get_value("jigsaw", "placed", [])
	if jig_done:
		var best_time: float = float(SaveManager.get_value("jigsaw", "best_time", 0.0))
		(_progress["jigsaw"] as Label).text = "Completed!  Best time %s" % UIKit.fmt_time(best_time)
	else:
		(_progress["jigsaw"] as Label).text = "%d / 100 pieces placed" % placed.size()

	var found: Array = SaveManager.get_value("hunt", "found", [])
	if bool(SaveManager.get_value("hunt", "completed", false)):
		(_progress["hunt"] as Label).text = "Completed!  24 / 24 found"
	else:
		(_progress["hunt"] as Label).text = "%d / 24 objects found" % found.size()


func _refresh_settings() -> void:
	_music_btn.text = "Music: %s" % ("On" if AudioManager.music_on else "Off")
	_sfx_btn.text = "Sounds: %s" % ("On" if AudioManager.sfx_on else "Off")


func _on_music_pressed() -> void:
	AudioManager.set_music_on(not AudioManager.music_on)
	AudioManager.play_sfx("click")
	_refresh_settings()


func _on_sfx_pressed() -> void:
	AudioManager.set_sfx_on(not AudioManager.sfx_on)
	AudioManager.play_sfx("click")
	_refresh_settings()


# ============================== CREDITS CARD ==============================

const CREDITS_TEXT: String = "[center][font_size=30][color=#ffd36b]MUSIC CREDITS[/color][/font_size][/center]\n\n" \
	+ "[font_size=22][color=#b8a6ee]Penguin Game[/color][/font_size]\n" \
	+ "[url=https://pixabay.com/music/search/jingle%20bells%20roybushband/]\"Jingle Bells\" — Roybushband[/url]\n\n" \
	+ "[font_size=22][color=#b8a6ee]Jigsaw Puzzle[/color][/font_size]\n" \
	+ "[url=https://pixabay.com/music/search/merry%20xmas%20angelika728/]\"Merry Xmas\" — Angelika728[/url]\n\n" \
	+ "[font_size=22][color=#b8a6ee]Hidden Object Game[/color][/font_size]\n" \
	+ "[url=https://pixabay.com/music/search/joyful%20christmas%20whimsical%20pizzicatto%20sonican/]\"Joyful Christmas – Whimsical Pizzicatto\" — Sonican[/url]\n\n" \
	+ "[font_size=20]Music sourced from [url=https://pixabay.com/music/]Pixabay[/url] and used under the [url=https://pixabay.com/service/license-summary/]Pixabay Content License[/url].[/font_size]"

var _credits: Control = null


func _show_credits() -> void:
	if _credits != null:
		return
	AudioManager.play_sfx("click")
	var vp: Vector2 = get_viewport_rect().size
	_credits = Control.new()
	_credits.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_credits)
	_credits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.14, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.style_box(UIKit.COL_PANEL, UIKit.COL_GOLD, 32, 4, 26))
	panel.custom_minimum_size = Vector2(minf(vp.x - 48.0, 620.0), 0)
	center.add_child(panel)

	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(vp.y * 0.68, 880.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var inner: VBoxContainer = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 16)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	var title: Label = UIKit.make_label("Merry Christmas!", 46, Color(1.0, 0.3, 0.36))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(title)

	var note: Label = UIKit.make_label("This Christmas arcade is exclusively made for the Boss by the Silly Goose~", 27, UIKit.COL_ICE, false)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL      # justified
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(note)

	var enjoy: Label = UIKit.make_label("Enjoy,", 27, UIKit.COL_ICE, false)
	enjoy.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	inner.add_child(enjoy)

	var sign_label: Label = UIKit.make_label("AGB · 2026", 34, Color(0.7, 0.72, 1.0))   # periwinkle
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	inner.add_child(sign_label)

	var divider: ColorRect = ColorRect.new()
	divider.color = Color(0.72, 0.65, 0.93, 0.5)
	divider.custom_minimum_size = Vector2(0, 2)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(divider)

	var credits: RichTextLabel = RichTextLabel.new()
	credits.bbcode_enabled = true
	credits.fit_content = true
	credits.scroll_active = false
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits.add_theme_font_size_override("normal_font_size", 24)
	credits.add_theme_color_override("default_color", UIKit.COL_ICE)
	credits.text = CREDITS_TEXT
	credits.meta_clicked.connect(_on_credit_link)
	inner.add_child(credits)

	var close_btn: Button = UIKit.make_button("Close", "primary", 30, Vector2(0, 70))
	close_btn.pressed.connect(_close_credits)
	outer.add_child(close_btn)

	_credits.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_credits, "modulate:a", 1.0, 0.25)


func _on_credit_link(meta: Variant) -> void:
	OS.shell_open(str(meta))


func _close_credits() -> void:
	AudioManager.play_sfx("click")
	if _credits != null:
		_credits.queue_free()
		_credits = null
