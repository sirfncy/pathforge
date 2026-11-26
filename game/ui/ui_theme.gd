class_name UiTheme
extends RefCounted
## Gränssnittets tema i Warcraft 3-anda: mörkt trä, guldkanter och en serif-typsnitt.

const GOLD := Color(0.86, 0.7, 0.36)
const GOLD_DIM := Color(0.55, 0.44, 0.22)
const TEXT := Color(1.0, 0.93, 0.76)
const TEXT_DIM := Color(0.72, 0.66, 0.55)
const BAD := Color(1.0, 0.4, 0.32)
const GOOD := Color(0.5, 1.0, 0.55)
const WOOD := Color(0.1, 0.075, 0.05, 0.93)
const WOOD_LIGHT := Color(0.2, 0.15, 0.1, 0.95)


static func font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Palatino", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
	f.font_weight = 600
	return f


static func panel_box(bg: Color = WOOD, border: Color = GOLD, width: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 6
	return sb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 17
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.85))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())

	var normal := panel_box(WOOD_LIGHT, GOLD_DIM, 2)
	normal.set_content_margin_all(6)
	normal.shadow_size = 2
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = GOLD
	hover.bg_color = Color(0.28, 0.21, 0.13, 0.97)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.border_color = Color(1.0, 0.85, 0.45)
	pressed.bg_color = Color(0.36, 0.27, 0.14, 0.98)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	disabled.border_color = Color(0.3, 0.26, 0.2)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 1, 0.9))
	t.set_color("font_pressed_color", "Button", Color(1, 0.95, 0.7))
	t.set_color("font_disabled_color", "Button", TEXT_DIM)

	var tip := panel_box(Color(0.06, 0.05, 0.035, 0.96), GOLD, 1)
	tip.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", TEXT)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.04, 0.03)
	bar_bg.border_color = GOLD_DIM
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.85, 0.62, 0.22)
	bar_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", TEXT)
	return t
