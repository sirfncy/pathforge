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


const BRONZE := Color(0.62, 0.46, 0.26)       ## metal trim on panels and buttons (Diablo-like)


## Panel. The main dark panels get a thin bronze trim and a soft drop shadow; other boxes
## only get a border when a width is given (e.g. for selection).
static func panel_box(bg: Color = WOOD, border: Color = GOLD, width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if width > 0:
		sb.border_color = border
		sb.set_border_width_all(width)
	elif bg == WOOD:
		sb.bg_color = Color(0.05, 0.04, 0.035, 0.9)
		sb.border_color = Color(BRONZE, 0.55)
		sb.set_border_width_all(1)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 6
	sb.set_corner_radius_all(4 if bg == WOOD else 6)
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

	var styles := game_button_styles(Color(0.16, 0.13, 0.11))
	for state in styles:
		t.set_stylebox(state, "Button", styles[state])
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



static var _button_cache := {}

## Game-style button, in the spirit of Diablo: a dark beveled plate with a bronze rim,
## a highlight along the top edge and a darker bottom. Hover lights the rim gold;
## pressed sinks the plate and tints it with the accent. Returns state -> StyleBox.
static func game_button_styles(base: Color) -> Dictionary:
	var key := base.to_html()
	if _button_cache.has(key):
		return _button_cache[key]
	var out := {
		"normal": _bevel_box(base, BRONZE, false),
		"hover": _bevel_box(base.lightened(0.18), Color(1.0, 0.8, 0.42), false),
		"pressed": _bevel_box(base.lerp(GOLD, 0.45), Color(1.0, 0.72, 0.35), true),
		"hover_pressed": _bevel_box(base.lerp(GOLD, 0.55), Color(1.0, 0.82, 0.45), true),
		"disabled": _bevel_box(Color(base.darkened(0.45), 0.85), Color(BRONZE.darkened(0.5), 0.6), false),
	}
	_button_cache[key] = out
	return out


static func _bevel_box(fill: Color, rim: Color, sunk: bool) -> StyleBoxTexture:
	const S := 48
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		var v := y / float(S - 1)
		# Light from above: brighter top, darker bottom (flipped when pressed in).
		var shade := lerpf(1.35, 0.7, v) if not sunk else lerpf(0.75, 1.15, v)
		for x in S:
			var edge := mini(mini(x, y), mini(S - 1 - x, S - 1 - y))
			var c: Color
			if edge == 0:
				c = Color(0, 0, 0, 0.9)  # hard outer line
			elif edge <= 2:
				# The metal rim: lit on the top/left, shaded on the bottom/right.
				var lit := 1.25 if (y <= 2 or x <= 2) and not sunk else 0.8
				c = Color(rim.r * lit, rim.g * lit, rim.b * lit, rim.a)
			elif edge == 3:
				c = Color(0, 0, 0, 0.85)  # inner groove
			else:
				c = Color(fill.r * shade, fill.g * shade, fill.b * shade, fill.a)
				if edge == 4 and y == 4 and not sunk:
					c = c.lightened(0.25)  # a thin highlight under the top rim
			img.set_pixel(x, y, c)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.set_texture_margin_all(6)
	sb.set_content_margin_all(8)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb
