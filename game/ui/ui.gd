class_name Ui
extends RefCounted
## The small pieces every panel is put together from (how they look: UiTheme).

const STRIPES := preload("res://game/ui/shaders/stripes.gdshader")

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


## A big number in a few characters: 950, 26k, 1.8M.
static func short(n: int) -> String:
	if n < 10000:
		return str(n)
	return "%dk" % roundi(n / 1000.0) if n < 999500 else ("%.1fM" % (n / 1000000.0)).replace(".0M", "M")


## 1 … 39 in Roman numerals: I, IV, XVIII.
static func roman(n: int) -> String:
	return "X".repeat(n / 10) + ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"][n % 10]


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
	in_middle(g, b)
	return b


## Lays a symbol in the middle of something.
static func in_middle(g: GlyphIcon, on: Control) -> void:
	on.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	g.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.grow_vertical = Control.GROW_DIRECTION_BOTH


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


## A tall bar with its text inside; soft stripes glide along what is done.
## update(share 0..1, text).
static func big_bar(fill := "fill") -> Dictionary:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(360, 32)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.add_theme_stylebox_override("fill", UiTheme.plate(fill, 0))
	var stripes := ColorRect.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripes.material = ShaderMaterial.new()
	(stripes.material as ShaderMaterial).shader = STRIPES
	stripes.position = Vector2(3, 3)
	bar.add_child(stripes)
	var label := centred(text("", Color.WHITE))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	bar.add_child(label)
	return {"root": bar, "update": func(share: float, words: String) -> void:
		bar.value = share
		stripes.size = Vector2(maxf(bar.size.x * share - 6.0, 0.0), bar.size.y - 6.0)
		label.text = words}


## A colour or a box is only set when it changes: setting it makes Godot lay out the text again.
static func paint(l: Control, color: Color) -> void:
	if not l.has_theme_color_override("font_color") or l.get_theme_color("font_color") != color:
		l.add_theme_color_override("font_color", color)


## A small tag for a tower trait: the symbol of the monster trait it beats, and its name.
static func trait_chip(tr: String) -> PanelContainer:
	var chip := panel("tag", 8, 2)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.add_child(WavePanel.symbol(SimTraits.beaten_by(tr), SimTraits.TOWER[tr].name, true, 0.9))
	return chip


## A tower type's traits as a row of chips (empty when it has none).
static func trait_row(type: String) -> HBoxContainer:
	var chips := row(6)
	for tr in SimTraits.tower_traits(type):
		var chip := trait_chip(tr)
		chip.tooltip_text = SimTraits.TOWER[tr].desc
		chips.add_child(chip)
	return chips


## A small tag (LEVEL 2, TIER 1) beside a panel's title.
static func badge(words: String) -> Control:
	var p := panel("tag", 9, 2)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(centred(caption(words, 13)))
	return p
