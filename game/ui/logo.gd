class_name PathforgeLogo
extends Control
## The Pathforge logo: a hexagonal maze round the glowing core of the forge, next to the name
## in DIN Condensed. The mark and the app icon are drawn by design/logo/make.py.

const MARK := preload("res://assets/ui/logo_mark.svg")
const STEEL := Color(0.867, 0.89, 0.918)
const SHADOW := Color(0, 0, 0, 0.7)
const MARK_HEIGHT := 140.0

var _name_label: Label


func _init(scale_factor := 1.0) -> void:
	custom_minimum_size = Vector2(560, 150) * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # a large mark, scaled down smoothly
	var s := scale_factor
	var spaced := FontVariation.new()
	spaced.base_font = UiTheme.title_font()
	spaced.spacing_glyph = int(6 * s)
	_name_label = Label.new()
	_name_label.text = "PATHFORGE"
	_name_label.add_theme_font_override("font", spaced)
	_name_label.add_theme_font_size_override("font_size", int(104 * s))
	_name_label.add_theme_color_override("font_color", STEEL)
	_name_label.add_theme_color_override("font_shadow_color", SHADOW)
	_name_label.add_theme_constant_override("shadow_offset_x", int(3 * s))
	_name_label.add_theme_constant_override("shadow_offset_y", int(4 * s))
	# Centred vertically on the mark.
	_name_label.position = Vector2(162, 11) * s  # DIN sits high in its line box
	_name_label.size = Vector2(400, 150) * s
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_name_label)


func _draw() -> void:
	var s := custom_minimum_size.y / 150.0
	var mark_size := Vector2(MARK_HEIGHT * MARK.get_width() / MARK.get_height(), MARK_HEIGHT) * s
	var at := Vector2(70, 75) * s - mark_size / 2.0
	draw_texture_rect(MARK, Rect2(at + Vector2(3, 4) * s, mark_size), false, SHADOW)
	draw_texture_rect(MARK, Rect2(at, mark_size), false)
