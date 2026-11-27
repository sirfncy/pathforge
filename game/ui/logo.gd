class_name PathforgeLogo
extends Control
## The Pathforge logo, drawn in code: a rust-orange cog with a winding path that runs
## through a gate in its middle, next to the name in DIN Condensed.

const RUST := Color(0.86, 0.42, 0.18)
const RUST_DARK := Color(0.42, 0.17, 0.07)
const STEEL := Color(0.85, 0.87, 0.9)

var _name_label: Label
var _tag_label: Label


func _init(scale_factor := 1.0) -> void:
	custom_minimum_size = Vector2(560, 150) * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := scale_factor
	var spaced := FontVariation.new()
	spaced.base_font = UiTheme.title_font()
	spaced.spacing_glyph = int(6 * s)
	_name_label = Label.new()
	_name_label.text = "PATHFORGE"
	_name_label.add_theme_font_override("font", spaced)
	_name_label.add_theme_font_size_override("font_size", int(104 * s))
	_name_label.add_theme_color_override("font_color", STEEL)
	_name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_name_label.add_theme_constant_override("shadow_offset_x", int(3 * s))
	_name_label.add_theme_constant_override("shadow_offset_y", int(4 * s))
	_name_label.position = Vector2(162, 2) * s
	add_child(_name_label)
	var tag_font := FontVariation.new()
	tag_font.base_font = UiTheme.title_font()
	tag_font.spacing_glyph = int(9 * s)
	_tag_label = Label.new()
	_tag_label.text = "BUILD  ·  FORGE  ·  ENDURE"
	_tag_label.add_theme_font_override("font", tag_font)
	_tag_label.add_theme_font_size_override("font_size", int(24 * s))
	_tag_label.add_theme_color_override("font_color", RUST)
	_tag_label.position = Vector2(168, 108) * s
	add_child(_tag_label)


func _draw() -> void:
	var s := custom_minimum_size.y / 150.0
	var c := Vector2(70, 75) * s
	var r_out := 64.0 * s
	var r_in := 50.0 * s
	# Cog: 10 teeth around a ring.
	var teeth := 10
	var pts := PackedVector2Array()
	for i in teeth * 4:
		var a := TAU * i / (teeth * 4.0) - PI / 2.0
		var r := r_out if (i % 4 == 1 or i % 4 == 2) else r_in + 6.0 * s
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, RUST)
	draw_polyline(pts + PackedVector2Array([pts[0]]), RUST_DARK, 2.0 * s, true)
	draw_circle(c, r_in - 2.0 * s, Color(0.06, 0.06, 0.07))
	# Gate: two pillars and a lintel at the top of the ring.
	var gate_w := 26.0 * s
	var gate_top := c + Vector2(0, -34) * s
	draw_rect(Rect2(gate_top + Vector2(-gate_w / 2 - 5 * s, 0), Vector2(6, 26) * s), STEEL)
	draw_rect(Rect2(gate_top + Vector2(gate_w / 2 - 1 * s, 0), Vector2(6, 26) * s), STEEL)
	draw_rect(Rect2(gate_top + Vector2(-gate_w / 2 - 8 * s, -6 * s), Vector2(gate_w + 16 * s, 6 * s)), STEEL)
	# Winding path from the bottom of the ring up through the gate.
	var path := PackedVector2Array([
		c + Vector2(-6, 46) * s, c + Vector2(-26, 30) * s, c + Vector2(18, 14) * s,
		c + Vector2(-20, -2) * s, c + Vector2(10, -16) * s, c + Vector2(0, -26) * s,
	])
	draw_polyline(path, RUST_DARK, 11.0 * s, true)
	draw_polyline(path, RUST, 6.0 * s, true)
	for i in path.size():
		draw_circle(path[i], 3.0 * s, RUST)
