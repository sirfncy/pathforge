class_name WaveBanner
extends VBoxContainer
## The announcement across the screen when a wave starts: its number, who comes and their
## traits, on a dark band that fades out to the sides.

const SECONDS := 3.2

var _number: Label
var _name: Label
var _traits: HBoxContainer
var _age := SECONDS


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_top = -210
	offset_bottom = -210  # as tall as its text
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", -4)
	_number = WavePanel.caption("")
	_number.add_theme_font_size_override("font_size", 24)
	add_child(_number)
	_name = WavePanel.label(66, Color.WHITE)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_name.add_theme_constant_override("shadow_offset_y", 3)
	_name.add_theme_constant_override("shadow_offset_x", 0)
	add_child(_name)
	_traits = HBoxContainer.new()
	_traits.alignment = BoxContainer.ALIGNMENT_CENTER
	_traits.add_theme_constant_override("separation", 22)
	add_child(_traits)
	visible = false


func announce(wave: int, info: Dictionary) -> void:
	var boss: bool = info.get("boss", false)
	_number.text = "WAVE %d  –  BOSS" % (wave + 1) if boss else "WAVE %d" % (wave + 1)
	_name.text = WavePanel.plural(info).to_upper()
	for c in _traits.get_children():
		_traits.remove_child(c)
		c.queue_free()
	for tr in SimTraits.MONSTER_ORDER:
		if info.get("traits", []).has(tr):
			_traits.add_child(WavePanel.mark(tr, true, 1.5))
	_age = 0.0
	set_process(true)


func dismiss() -> void:
	_age = SECONDS


func _process(delta: float) -> void:
	_age += delta
	visible = _age < SECONDS
	if not visible:
		set_process(false)
		return
	modulate.a = smoothstep(0.0, 0.25, _age) * (1.0 - smoothstep(SECONDS - 0.7, SECONDS, _age))
	pivot_offset = size / 2.0
	scale = Vector2.ONE * (1.0 + 0.3 * pow(1.0 - clampf(_age / 0.35, 0.0, 1.0), 3.0))
	queue_redraw()


func _draw() -> void:
	var reach := maxf(size.x * 0.5 + 220.0, 420.0)
	var mid := size.x / 2.0
	var dark := Color(0.03, 0.02, 0.015, 0.62)
	var none := Color(dark, 0.0)
	for side: float in [-1.0, 1.0]:
		var top := -14.0
		var end := size.y + 14.0
		draw_polygon(PackedVector2Array([Vector2(mid, top), Vector2(mid + side * reach, top), Vector2(mid + side * reach, end), Vector2(mid, end)]),
			PackedColorArray([dark, none, none, dark]))
		for y: float in [top, end]:  # a thin bronze line above and below
			draw_polyline_colors(PackedVector2Array([Vector2(mid, y), Vector2(mid + side * reach * 0.8, y)]),
				PackedColorArray([Color(UiTheme.BRONZE.lightened(0.2), 0.9), Color(UiTheme.BRONZE, 0.0)]), 1.5, true)
