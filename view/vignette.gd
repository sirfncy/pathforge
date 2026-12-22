class_name Vignette
extends Control
## The corners of the picture are a little darker and cooler, so the eye stays in the middle.
## Drawn as rings round an empty middle: nothing is painted where there is nothing to see.

const TINT := Color(0.01, 0.02, 0.05)
const RINGS := [[0.62, 0.0], [0.85, 0.05], [1.1, 0.13], [1.5, 0.22]]  ## how far out (1 = the edge), how dark
const SEGMENTS := 48


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for r in RINGS.size():
		for i in SEGMENTS:
			points.append(size * 0.5 + Vector2.from_angle(TAU * i / SEGMENTS) * size * 0.5 * RINGS[r][0])
			colors.append(Color(TINT, RINGS[r][1]))
			if r > 0:
				var a := r * SEGMENTS + i
				var b := r * SEGMENTS + (i + 1) % SEGMENTS
				indices.append_array([a - SEGMENTS, a, b, a - SEGMENTS, b, b - SEGMENTS])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)
