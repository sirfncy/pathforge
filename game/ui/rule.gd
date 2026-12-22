class_name Rule
extends Control
## A fine bronze line. Under a title it fades out both ways from a small diamond; beside a
## heading (`beside`) it runs from the text and fades out to the right.

var _beside := false


func _init(beside := false) -> void:
	_beside = beside
	custom_minimum_size.y = 9
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var y := size.y / 2.0
	var full := Color(UiTheme.BRONZE, 0.75)
	var gone := Color(UiTheme.BRONZE, 0.0)
	if _beside:
		draw_polyline_colors([Vector2(0, y), Vector2(size.x, y)], [full, gone], 1.0)
		return
	var x := size.x / 2.0
	draw_polyline_colors([Vector2(0, y), Vector2(x - 8, y)], [gone, full], 1.0)
	draw_polyline_colors([Vector2(x + 8, y), Vector2(size.x, y)], [full, gone], 1.0)
	draw_colored_polygon([Vector2(x - 4, y), Vector2(x, y - 4), Vector2(x + 4, y), Vector2(x, y + 4)], UiTheme.BRONZE.lightened(0.2))
