class_name Ui
extends RefCounted
## The small pieces every panel is put together from (how they look: UiTheme).

static var _caption_font: Font


static func row(gap: int, centred_in := false) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.alignment = BoxContainer.ALIGNMENT_CENTER if centred_in else BoxContainer.ALIGNMENT_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func column(gap: int) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A panel in one of the theme's plates, with room round its content.
static func panel(plate: String, x: float, y := -1.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.plate(plate, x, y))
	return p


static func text(words: String, color := UiTheme.TEXT_DIM, px := 14) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


## Text in the font of headings and figures.
static func heading(words: String, px: int, color := UiTheme.TEXT) -> Label:
	var l := text(words, color, px)
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


## A small caption in capitals: bronze, widely set.
static func caption(words: String, px := 12) -> Label:
	if _caption_font == null:
		var wide := FontVariation.new()
		wide.base_font = UiTheme.title_font()
		wide.spacing_glyph = 1
		_caption_font = wide
	var l := heading(words, px, UiTheme.BRONZE.lightened(0.35))
	l.add_theme_font_override("font", _caption_font)
	return l


static func centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func button(side: Vector2, look := "button") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = side
	UiTheme.dress(b, look)
	return b


## A button with a word on it.
static func word_button(word: String, pressed: Callable, side := Vector2(270, 48), px := 24, look := "button") -> Button:
	var b := button(side, look)
	b.text = word
	b.add_theme_font_override("font", UiTheme.title_font())
	b.add_theme_font_size_override("font_size", px)
	b.pressed.connect(pressed)
	return b


## A button with only a symbol on it.
static func glyph_button(glyph: String, side: Vector2, px: float, color := UiTheme.TEXT) -> Button:
	var b := button(side)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var g := GlyphIcon.new(glyph, px)
	g.color = color
	b.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	g.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.grow_vertical = Control.GROW_DIRECTION_BOTH
	return b


## Lays something over the whole of a button.
static func fill(b: Button, content: Control, margin := 6) -> void:
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)


## The top of a window: its name, and a button that closes it.
static func window_head(words: String, close: Callable) -> HBoxContainer:
	var top := row(12)
	var head := heading(words, 38)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(head)
	var b := glyph_button("close", Vector2(42, 42), 16)
	b.pressed.connect(close)
	top.add_child(b)
	return top
