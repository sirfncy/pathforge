class_name SoftBox
extends StyleBox
## The plate of a button: rounded, with a thin metal rim, a soft light over its upper half and a
## little shadow under it. Drawn with vectors, so it is sharp at every interface size.

const RADIUS := 11
const RIM := 2.0

var _plate: StyleBoxFlat
var _sunk := false


static func make(fill: Color, rim: Color, sunk := false) -> SoftBox:
	var b := SoftBox.new()
	b._sunk = sunk
	b._plate = StyleBoxFlat.new()
	b._plate.bg_color = Color(fill.r * 0.85, fill.g * 0.85, fill.b * 0.85, fill.a)
	b._plate.border_color = rim
	b._plate.set_border_width_all(int(RIM))
	b._plate.set_corner_radius_all(RADIUS)
	b._plate.corner_detail = 8
	b._plate.shadow_color = Color(0, 0, 0, 0.0 if sunk else 0.35)
	b._plate.shadow_size = 3
	b._plate.shadow_offset = Vector2(0, 1.5)
	b.set_content_margin_all(8)
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	return b


func _draw(canvas: RID, rect: Rect2) -> void:
	_plate.draw(canvas, rect)
	# The light: strongest along the top, gone at the bottom (the other way when pressed in).
	var inner := rect.grow(-RIM - 0.5)
	var r := minf(RADIUS - RIM, minf(inner.size.x, inner.size.y) / 2.0)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for corner in 4:
		var mid := Vector2(inner.end.x - r if corner in [0, 3] else inner.position.x + r,
			inner.end.y - r if corner < 2 else inner.position.y + r)
		for i in 5:
			var p := mid + Vector2.from_angle((corner + i / 4.0) * PI / 2.0) * r
			var down := (p.y - inner.position.y) / inner.size.y
			points.append(p)
			colors.append(Color(0, 0, 0, 0.3 * (1.0 - down)) if _sunk else Color(1, 1, 1, 0.14 * (1.0 - down)))
	RenderingServer.canvas_item_add_polygon(canvas, points, colors)
