class_name UiTheme
extends RefCounted
## How the interface looks: plates of dark oak and iron in cast bronze rims, trays pressed into
## them, light grey text. Red is the only accent: what is chosen, and what is dangerous.
## The plates are pictures baked by tools/ui_art.gd; run it after changing PLATES.

const ACCENT := Color(0.88, 0.2, 0.17)        ## the game's red (#e0332b)
const BRONZE := Color(0.62, 0.46, 0.26)
const TEXT := Color(0.93, 0.92, 0.9)
const TEXT_DIM := Color(0.64, 0.62, 0.59)
const GOOD := Color(0.95, 0.8, 0.54)          ## as it should be: light bronze
const BAD := Color(1.0, 0.42, 0.36)

const OAK := Vector3(0.108, 0.082, 0.062)
const IRON := Vector3(0.17, 0.142, 0.118)
const RED := Vector3(0.33, 0.062, 0.045)
const PIT := Vector3(0.026, 0.02, 0.016)

## Every plate: what tools/ui_art.gdshader paints (lengths in interface units), `keep` = the part
## along each edge that is never stretched, `tiled` = the middle repeats instead of stretching.
const PLATES := {
	"panel": {"size": Vector2(224, 224), "keep": 36, "tiled": true, "pad": 14.0, "radius": 9.0, "rim": 2.6,
		"raised": 0.0, "face": OAK, "shade": 0.0, "oak": 1.0, "corner": 25.0, "line": 9.0, "shadow": 0.55},
	"bar": {"size": Vector2(180, 104), "keep": 14, "tiled": true, "pad": 10.0, "radius": 8.0, "rim": 2.0,
		"raised": 0.0, "face": OAK, "shade": 0.0, "oak": 0.9, "cover": 0.95, "shadow": 0.5},
	"tray": {"size": Vector2(64, 64), "keep": 14, "pad": 2.0, "radius": 7.0, "raised": -1.0, "face": PIT, "shade": 0.0, "cover": 0.6},
	"slot": {"size": Vector2(48, 48), "keep": 11, "pad": 2.0, "radius": 7.0, "rim": 1.3, "bright": 0.62,
		"raised": -1.0, "face": Vector3(0.05, 0.04, 0.033), "shade": -0.25, "spot": 0.035},
	"button": {"size": Vector2(72, 48), "keep": 13, "pad": 5.0, "radius": 8.0, "rim": 1.9, "face": IRON, "shade": 0.3, "iron": 0.2, "shadow": 0.5},
	"button_on": {"size": Vector2(72, 48), "keep": 13, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 1.4,
		"raised": 0.0, "face": RED, "shade": -0.2, "iron": 0.22, "shadow": 0.4},
	"button_off": {"size": Vector2(72, 48), "keep": 13, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 0.42,
		"raised": 0.0, "face": Vector3(0.082, 0.069, 0.058), "shade": 0.1, "iron": 0.2, "shadow": 0.25},
	"button_done": {"size": Vector2(72, 48), "keep": 13, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 1.2,
		"raised": 0.0, "face": Vector3(0.33, 0.24, 0.14), "shade": 0.15, "iron": 0.2, "shadow": 0.4},
	"red": {"size": Vector2(72, 48), "keep": 13, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 1.1, "face": RED, "shade": 0.3, "iron": 0.2, "shadow": 0.5},
	"tile": {"size": Vector2(84, 84), "keep": 14, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 0.9,
		"face": Vector3(0.115, 0.094, 0.077), "shade": 0.2, "iron": 0.18, "spot": 0.115, "shadow": 0.45},
	"tile_on": {"size": Vector2(84, 84), "keep": 14, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 1.45,
		"raised": 0.0, "face": Vector3(0.3, 0.055, 0.04), "shade": -0.1, "iron": 0.2, "spot": 0.12, "shadow": 0.4},
	"tile_off": {"size": Vector2(84, 84), "keep": 14, "pad": 5.0, "radius": 8.0, "rim": 1.9, "bright": 0.45,
		"raised": 0.0, "face": Vector3(0.075, 0.062, 0.052), "shade": 0.1, "iron": 0.18, "spot": 0.03, "shadow": 0.25},
	"tag": {"size": Vector2(36, 20), "keep": 8, "pad": 2.0, "radius": 5.0, "rim": 1.1, "bright": 0.85,
		"raised": 0.0, "face": Vector3(0.07, 0.056, 0.045), "shade": 0.1, "shadow": 0.3},
	"tag_red": {"size": Vector2(36, 20), "keep": 8, "pad": 2.0, "radius": 5.0, "rim": 1.1, "bright": 1.1,
		"raised": 0.0, "face": RED, "shade": 0.1, "shadow": 0.4},
	"groove": {"size": Vector2(36, 16), "keep": 7, "pad": 2.0, "radius": 5.0, "rim": 1.1, "bright": 0.6, "raised": -1.0, "face": PIT, "shade": 0.0},
	"fill": {"size": Vector2(24, 12), "keep": 4, "pad": 0.0, "radius": 3.5, "face": Vector3(0.6, 0.44, 0.255), "shade": 0.36, "iron": 0.12},
	"fill_red": {"size": Vector2(24, 12), "keep": 4, "pad": 0.0, "radius": 3.5, "face": Vector3(0.74, 0.165, 0.125), "shade": 0.36, "iron": 0.12},
	"knob": {"size": Vector2(10, 40), "keep": 4, "pad": 1.0, "radius": 4.0, "face": Vector3(0.42, 0.315, 0.19), "shade": 0.1, "iron": 0.15, "shadow": 0.4},
}
const DENSITY := 2  ## pixels per interface unit
const LIT := Color(1.38, 1.36, 1.32)  ## under the mouse
const SHEET := 1024

static var _spots := {}  ## plate -> its place on the picture, in pixels
static var _art: ImageTexture


## Where a plate lies on the picture: side by side, row after row.
static func art_rect(id: String) -> Rect2:
	if _spots.is_empty():
		var at := Vector2(4, 4)
		var tall := 0.0
		for key in PLATES:
			var size: Vector2 = (PLATES[key].size + Vector2.ONE * 2.0 * PLATES[key].pad) * DENSITY
			if at.x + size.x > SHEET:
				at = Vector2(4, at.y + tall + 4)
				tall = 0.0
			_spots[key] = Rect2(at, size)
			at.x += size.x + 4
			tall = maxf(tall, size.y)
	return _spots[id]


static func art_size() -> Vector2i:
	art_rect("panel")
	var end := 0.0
	for key in _spots:
		end = maxf(end, _spots[key].end.y)
	return Vector2i(SHEET, ceili((end + 4) / 4.0) * 4)


## A plate as a style box, with room for the content at its sides (x) and above and below it (y).
## A "+" after its name: with more light on it.
static func plate(id: String, x := 12.0, y := -1.0) -> StyleBoxTexture:
	if _art == null:
		var img: Image = load("res://assets/ui/plates.png")
		_art = ImageTexture.create_from_image(img)
		_art.set_size_override(img.get_size() / DENSITY)
	var lit := id.ends_with("+")
	id = id.trim_suffix("+")
	var spec: Dictionary = PLATES[id]
	var spot := art_rect(id)
	var sb := StyleBoxTexture.new()
	if lit:
		sb.modulate_color = LIT
	sb.texture = _art
	sb.region_rect = Rect2(spot.position / DENSITY, spot.size / DENSITY)
	sb.set_texture_margin_all(spec.keep + spec.pad)
	sb.set_expand_margin_all(spec.pad)
	if spec.get("tiled", false):
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	pad(sb, x, y)
	return sb


static func pad(sb: StyleBox, x: float, y := -1.0) -> void:
	y = x if y < 0.0 else y
	sb.content_margin_left = x
	sb.content_margin_right = x
	sb.content_margin_top = y
	sb.content_margin_bottom = y


## What a button looks like in each state: [normal, hover, pressed, disabled].
const BUTTONS := {
	"button": ["button", "button+", "button_on", "button_off"],
	"red": ["red", "red+", "button_on", "button_off"],
	"chosen": ["button_on", "button_on+", "button_on", "button_off"],
	"tile": ["tile", "tile+", "tile_on", "tile_off"],
	"tile_chosen": ["tile_on", "tile_on+", "tile_on", "tile_off"],
	"card": ["panel", "panel+", "panel+", "panel"],
	"slot": ["slot", "slot", "slot", "slot"],
	"bare": ["", "button+", "button_on", ""],
	# Research: finished, under way, not yet possible.
	"done": ["button_done", "button_done", "button_done", "button_done"],
	"target": ["button_on", "button_on", "button_on", "button_on"],
	"locked": ["button_off", "button_off", "button_off", "button_off"],
}
static var _dress := {}


## Gives a button the look of one of BUTTONS. (Setting a box lays the button out again, so only
## when it changes.)
static func dress(b: Button, look: String) -> void:
	if b.get_meta("look", "") == look:
		return
	b.set_meta("look", look)
	var styles := button_styles(look)
	for state in styles:
		b.add_theme_stylebox_override(state, styles[state])


static func button_styles(look: String) -> Dictionary:
	if not _dress.has(look):
		var boxes := []
		for id in BUTTONS[look]:
			boxes.append(plate(id, 10, 6) if id != "" else StyleBoxEmpty.new())
		_dress[look] = {"normal": boxes[0], "hover": boxes[1], "pressed": boxes[2], "hover_pressed": boxes[2], "disabled": boxes[3]}
	return _dress[look]


## Body text: Avenir Next – clean and readable. On Windows Segoe UI, a little heavier to match it.
static func font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Avenir Next", "Avenir", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"])
	f.font_weight = 600 if OS.has_feature("windows") else 400
	return f


static var _title_font: Font
const TITLE_BASELINE_OFFSET := 0.12

## Headings and big numbers: DIN Condensed – narrow and industrial (Bahnschrift on Windows).
static func title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["DIN Condensed", "Bahnschrift", "Avenir Next Condensed", "Arial Narrow", "sans-serif"])
		f.font_weight = 700
		f.font_stretch = 75  # Bahnschrift has every width: take the narrow one
		# DIN Condensed sits high in its line box (a large descender area); nudge the glyphs
		# down so text is vertically centred in buttons and highlights.
		var v := FontVariation.new()
		v.base_font = f
		v.baseline_offset = 0.0 if OS.has_feature("windows") else TITLE_BASELINE_OFFSET
		_title_font = v
	return _title_font


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", plate("bar"))
	t.set_stylebox("panel", "Panel", plate("bar"))

	var styles := button_styles("button")
	for kind in ["Button", "OptionButton"]:
		for state in styles:
			t.set_stylebox(state, kind, styles[state])
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())
		t.set_color("font_color", kind, TEXT)
		for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(state, kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color(TEXT_DIM, 0.55))
	t.set_icon("arrow", "OptionButton", GlyphIcon.picture("down", Vector2i(15, 15)))
	t.set_constant("arrow_margin", "OptionButton", 12)
	t.set_stylebox("panel", "PopupMenu", plate("bar", 8, 8))
	t.set_stylebox("hover", "PopupMenu", plate("button_on", 6, 4))
	t.set_constant("v_separation", "PopupMenu", 8)

	t.set_stylebox("panel", "TooltipPanel", plate("bar", 12, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)

	t.set_stylebox("background", "ProgressBar", plate("groove", 2, 2))
	t.set_stylebox("fill", "ProgressBar", plate("fill", 0, 0))
	t.set_color("font_color", "ProgressBar", TEXT)

	t.set_stylebox("normal", "LineEdit", plate("slot", 12, 6))
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	t.set_stylebox("read_only", "LineEdit", plate("slot", 12, 6))

	for kind in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", kind, plate("tray", 4, 4))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(state, kind, plate("knob", 4, 4))
	t.set_stylebox("slider", "HSlider", plate("groove", 4, 4))
	t.set_stylebox("grabber_area", "HSlider", plate("fill", 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", plate("fill", 0, 3))

	var sep := StyleBoxLine.new()
	sep.color = Color(BRONZE, 0.4)
	sep.grow_begin = -3
	sep.grow_end = -3
	sep.vertical = true
	t.set_stylebox("separator", "VSeparator", sep)
	return t
