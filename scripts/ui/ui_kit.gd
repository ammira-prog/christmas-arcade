extends RefCounted
## Small helpers shared by every screen, so buttons and labels look the same everywhere.
## Use it like this:  const UIKit = preload("res://scripts/ui/ui_kit.gd")

const COL_NIGHT: Color = Color(0.09, 0.11, 0.27)
const COL_ICE: Color = Color(0.93, 0.97, 1.0)
const COL_GOLD: Color = Color(1.0, 0.82, 0.42)
const COL_LAVENDER: Color = Color(0.72, 0.65, 0.93)
const COL_PANEL: Color = Color(0.12, 0.15, 0.35, 0.95)


static func style_box(bg: Color, border: Color, radius: int, border_w: int = 3, margin: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_button(text: String, kind: String = "soft", font_size: int = 26, min_size: Vector2 = Vector2(0, 64)) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	var bg: Color
	var bg_hover: Color
	var bg_press: Color
	var border: Color
	var fg: Color
	if kind == "primary":
		bg = Color(1.0, 0.8, 0.38)
		bg_hover = Color(1.0, 0.87, 0.55)
		bg_press = Color(0.9, 0.66, 0.26)
		border = Color(1.0, 0.95, 0.8)
		fg = Color(0.25, 0.15, 0.4)
	else:
		bg = Color(0.2, 0.25, 0.52, 0.92)
		bg_hover = Color(0.28, 0.34, 0.64, 0.95)
		bg_press = Color(0.13, 0.17, 0.4, 0.95)
		border = Color(0.72, 0.65, 0.93)
		fg = Color(1, 1, 1)
	b.add_theme_stylebox_override("normal", style_box(bg, border, 22))
	b.add_theme_stylebox_override("hover", style_box(bg_hover, border, 22))
	b.add_theme_stylebox_override("pressed", style_box(bg_press, border, 22))
	b.add_theme_stylebox_override("disabled", style_box(Color(0.3, 0.32, 0.45, 0.75), border, 22))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(color_name, fg)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	return b


static func make_label(text: String, font_size: int = 28, color: Color = Color(0.93, 0.97, 1.0), outline: bool = true) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.1, 0.28, 0.95))
		l.add_theme_constant_override("outline_size", maxi(4, int(font_size / 5.0)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func fmt_time(seconds: float) -> String:
	var total: int = int(seconds)
	var mins: int = int(floor(total / 60.0))
	var secs: int = total - mins * 60
	return "%d:%02d" % [mins, secs]


static func night_gradient() -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.08, 0.1, 0.26), Color(0.3, 0.28, 0.58), Color(0.62, 0.62, 0.86)])
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	t.width = 8
	t.height = 256
	return t


static func make_background(parent: Control) -> TextureRect:
	var bg: TextureRect = TextureRect.new()
	bg.texture = night_gradient()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return bg
