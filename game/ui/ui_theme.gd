class_name UiTheme
extends RefCounted
## Clean, minimal interface theme in the spirit of Mindustry / Satisfactory:
## flat translucent dark panels without borders, rounded corners, light sans-serif text
## and a single blue accent colour.
##
## The constant names are kept from the earlier theme so the HUD code does not change:
## GOLD is now the accent colour and GOLD_DIM a subtle hairline.

const GOLD := Color(0.88, 0.2, 0.17)          ## accent: the game's red (#e0332b)
const GOLD_DIM := Color(1, 1, 1, 0.12)        ## hairlines and subtle frames
const TEXT := Color(0.93, 0.95, 0.97)
const TEXT_DIM := Color(0.6, 0.64, 0.69)
const BAD := Color(1.0, 0.42, 0.38)
const GOOD := Color(0.45, 0.9, 0.55)
const WOOD := Color(0.04, 0.05, 0.06, 0.84)   ## panel background
const WOOD_LIGHT := Color(1, 1, 1, 0.06)      ## button background


## Body text: Avenir Next – clean and readable (Segoe UI on Windows).
static func font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Avenir Next", "Avenir", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"])
	f.font_weight = 400
	return f


static var _title_font: Font
const TITLE_BASELINE_OFFSET := 0.12

## Headings and big numbers: DIN Condensed – narrow and industrial (Bahnschrift on Windows).
static func title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["DIN Condensed", "Bahnschrift", "Avenir Next Condensed", "Arial Narrow", "sans-serif"])
		f.font_weight = 700
		# DIN Condensed sits high in its line box (a large descender area); nudge the glyphs
		# down so text is vertically centred in buttons and highlights.
		var v := FontVariation.new()
		v.base_font = f
		v.baseline_offset = TITLE_BASELINE_OFFSET
		_title_font = v
	return _title_font


## Flat panel. A border is only drawn when a width is given (e.g. for selection).
static func panel_box(bg: Color = WOOD, border: Color = GOLD, width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if width > 0:
		sb.border_color = border
		sb.set_border_width_all(width)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	sb.anti_aliasing = true
	return sb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())

	var normal := panel_box(WOOD_LIGHT)
	normal.set_content_margin_all(6)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.13)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(GOLD, 0.35)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(1, 1, 1, 0.025)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(TEXT_DIM, 0.5))

	var tip := panel_box(Color(0.03, 0.035, 0.04, 0.94))
	tip.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", TEXT)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.08)
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GOLD
	bar_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", TEXT)

	var sep := StyleBoxLine.new()
	sep.color = GOLD_DIM
	sep.thickness = 1
	sep.vertical = true
	t.set_stylebox("separator", "VSeparator", sep)
	return t
