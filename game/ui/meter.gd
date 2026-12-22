class_name Meter
extends Control
## A slim bar that glides to its value; what was just lost stays pale for a moment.

const GLIDE := 6.0    ## per second
const LAG := 1.6

var value := 1.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		set_process(true)
var color := UiTheme.BRONZE
var _shown := 1.0
var _pale := 1.0
var _box := StyleBoxFlat.new()


func _init(length: float, height := 8.0) -> void:
	custom_minimum_size = Vector2(length, height)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_corner_radius_all(int(height / 2.0))
	_box.corner_detail = 6


## Shows a value at once (a new wave).
func jump(v: float) -> void:
	value = v
	_shown = value
	_pale = value
	queue_redraw()


func _process(delta: float) -> void:
	_shown = lerpf(_shown, value, 1.0 - exp(-GLIDE * delta))
	_pale = maxf(lerpf(_pale, value, 1.0 - exp(-LAG * delta)), _shown)
	if absf(_pale - value) + absf(_shown - value) < 0.002:
		_shown = value
		_pale = value
		set_process(false)
	queue_redraw()


func _draw() -> void:
	_part(1.0, Color(0, 0, 0, 0.55))
	_part(_pale, Color(1.0, 0.86, 0.7, 0.75))
	_part(_shown, color)
	if _shown > 0.0:  # a line of light along the top
		var x := size.x * _shown - size.y * 0.6
		if x > size.y * 0.6:
			draw_line(Vector2(size.y * 0.6, size.y * 0.3), Vector2(x, size.y * 0.3), Color(1, 1, 1, 0.28), size.y * 0.16, true)


func _part(share: float, c: Color) -> void:
	if share <= 0.0:
		return
	_box.bg_color = c
	draw_style_box(_box, Rect2(0, 0, maxf(size.x * share, size.y), size.y))
