class_name GlyphIcon
extends Control
## Small vector icons drawn in code (no image files needed): hammer, pickaxe, rotate,
## help, back, pause and play. Drawn flat in light grey; an outline can be enabled.

@export var kind := "build"
var color := Color(0.92, 0.94, 0.97)
var outline := Color(0, 0, 0, 0)  ## transparent = flat icon without outline


func _init(p_kind := "build", p_size := 34.0) -> void:
	kind = p_kind
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	# Draw everything twice: a thick dark outline first, then the gold shape.
	for pass_i in 2:
		if pass_i == 0 and outline.a <= 0.0:
			continue
		var w_add := 3.0 if pass_i == 0 else 0.0
		var c := outline if pass_i == 0 else color
		match kind:
			"build": _hammer(o, s, c, w_add)
			"demolish": _pickaxe(o, s, c, w_add)
			"trash": _trash(o, s, c, w_add)
			"menu": _menu(o, s, c, w_add)
			"rotate": _rotate(o, s, c, w_add)
			"help": _help(o, s, c, w_add)
			"back": _back(o, s, c, w_add)
			"pause": _pause(o, s, c, w_add)
			"play": _play(o, s, c, w_add)
			"logistics": _logistics(o, s, c, w_add)
			"production": _production(o, s, c, w_add)
			"defense": _defense(o, s, c, w_add)
			"special": _special(o, s, c, w_add)
			"aim_strongest": _heart(o, s, c, w_add)
			"drop": _drop(o, s, Color(0.45, 0.78, 1.0) if pass_i == 1 else c, w_add)
			"aim_nearest": _crosshair(o, s, c, w_add)
			"take": _take(o, s, c, w_add)
			"check": _check(o, s, c, w_add)
			"todo": _todo(o, s, c, w_add)
			"close": _close(o, s, c, w_add)
			"plus": _plus(o, s, c, w_add)
			"dice": _dice(o, s, c, w_add)
			"down": _down(o, s, c, w_add)
			"stat_damage": _sword(o, s, c, w_add)
			"stat_speed": _bolt(o, s, c, w_add)
			"stat_range": _rings(o, s, c, w_add)
			"aim_first": _chevrons(o, s, c, w_add)
			"armored": _armor(o, s, c, w_add)
			"stealth": _unseen(o, s, c, w_add)
			"regen": _healing(o, s, c, w_add)
			"immune": _ward(o, s, c, w_add)
			"boss": _skull(o, s, c, w_add)


func _p(o: Vector2, s: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * s


## Logistics: a solid conveyor belt with chevrons cut out of it, showing the direction.
func _logistics(o: Vector2, s: float, c: Color, w: float) -> void:
	var r := Rect2(_p(o, s, 0.06, 0.28), Vector2(0.88, 0.44) * s)
	if w > 0.0:
		draw_rect(r.grow(w * 0.5), c)
	draw_rect(r, c)
	var dark := Color(0.08, 0.09, 0.1) if w == 0.0 else c
	for x in [0.22, 0.45, 0.68]:
		draw_colored_polygon(PackedVector2Array([_p(o, s, x, 0.36), _p(o, s, x + 0.1, 0.36), _p(o, s, x + 0.2, 0.5),
			_p(o, s, x + 0.1, 0.64), _p(o, s, x, 0.64), _p(o, s, x + 0.1, 0.5)]), dark)


## Production: a factory – sawtooth roof, a chimney and a puff of smoke.
func _production(o: Vector2, s: float, c: Color, w: float) -> void:
	var body := PackedVector2Array([_p(o, s, 0.08, 0.88), _p(o, s, 0.08, 0.5), _p(o, s, 0.3, 0.36),
		_p(o, s, 0.3, 0.5), _p(o, s, 0.52, 0.36), _p(o, s, 0.52, 0.5), _p(o, s, 0.68, 0.5),
		_p(o, s, 0.68, 0.14), _p(o, s, 0.82, 0.14), _p(o, s, 0.82, 0.5), _p(o, s, 0.92, 0.5),
		_p(o, s, 0.92, 0.88)])
	if w > 0.0:
		draw_polyline(body + PackedVector2Array([body[0]]), c, w + 1.0, true)
	draw_colored_polygon(body, c)
	var dark := Color(0.08, 0.09, 0.1) if w == 0.0 else c
	for x in [0.17, 0.39]:
		draw_rect(Rect2(_p(o, s, x, 0.62), Vector2(0.1, 0.12) * s), dark)
	draw_circle(_p(o, s, 0.8, 0.06), s * 0.05, c)
	draw_circle(_p(o, s, 0.9, 0.0), s * 0.035, c)


## Defense: a shield.
func _defense(o: Vector2, s: float, c: Color, w: float) -> void:
	var pts := PackedVector2Array([_p(o, s, 0.5, 0.08), _p(o, s, 0.86, 0.2), _p(o, s, 0.8, 0.58),
		_p(o, s, 0.5, 0.92), _p(o, s, 0.2, 0.58), _p(o, s, 0.14, 0.2)])
	if w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), c, w + 1.0, true)
	draw_colored_polygon(pts, c)
	draw_line(_p(o, s, 0.5, 0.2), _p(o, s, 0.5, 0.8), Color(0.08, 0.09, 0.1) if w == 0.0 else c, s * 0.07, true)


## Special: a five-pointed star.
func _special(o: Vector2, s: float, c: Color, w: float) -> void:
	var ctr := _p(o, s, 0.5, 0.53)
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		var r := 0.44 if i % 2 == 0 else 0.19
		pts.append(ctr + Vector2(cos(a), sin(a)) * r * s)
	if w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), c, w + 1.0, true)
	draw_colored_polygon(pts, c)


func _hammer(o: Vector2, s: float, c: Color, w: float) -> void:
	# Handle from bottom-left to the head, head as a rotated rectangle.
	draw_line(_p(o, s, 0.2, 0.85), _p(o, s, 0.58, 0.42), c, s * 0.11 + w, true)
	var head := PackedVector2Array([_p(o, s, 0.38, 0.3), _p(o, s, 0.62, 0.08), _p(o, s, 0.9, 0.38), _p(o, s, 0.67, 0.6)])
	if w > 0.0:
		draw_polyline(head + PackedVector2Array([head[0]]), c, w + 1.0, true)
	draw_colored_polygon(head, c)


func _pickaxe(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_line(_p(o, s, 0.22, 0.88), _p(o, s, 0.62, 0.36), c, s * 0.1 + w, true)
	# Curved head.
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var a := lerpf(PI * 1.05, PI * 1.95, t)
		pts.append(_p(o, s, 0.58, 0.62) + Vector2(cos(a), sin(a)) * s * 0.42)
	draw_polyline(pts, c, s * 0.12 + w, true)


## Menu: three rounded bars.
func _menu(o: Vector2, s: float, c: Color, w: float) -> void:
	for y: float in [0.25, 0.5, 0.75]:
		draw_line(_p(o, s, 0.15, y), _p(o, s, 0.85, y), c, s * 0.12 + w, true)


## Trash can: lid with a handle, a tapered body with two slits.
func _trash(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_line(_p(o, s, 0.16, 0.24), _p(o, s, 0.84, 0.24), c, s * 0.09 + w, true)  # lid
	draw_polyline(PackedVector2Array([_p(o, s, 0.4, 0.22), _p(o, s, 0.4, 0.12), _p(o, s, 0.6, 0.12), _p(o, s, 0.6, 0.22)]),
		c, s * 0.07 + w, true)  # handle
	var body := PackedVector2Array([_p(o, s, 0.24, 0.33), _p(o, s, 0.76, 0.33), _p(o, s, 0.7, 0.9), _p(o, s, 0.3, 0.9), _p(o, s, 0.24, 0.33)])
	draw_polyline(body, c, s * 0.08 + w, true)
	for x: float in [0.43, 0.57]:
		draw_line(_p(o, s, x, 0.44), _p(o, s, x, 0.78), c, s * 0.06 + w, true)


func _rotate(o: Vector2, s: float, c: Color, w: float) -> void:
	var center := _p(o, s, 0.5, 0.52)
	draw_arc(center, s * 0.3, deg_to_rad(-60), deg_to_rad(230), 24, c, s * 0.1 + w, true)
	var tip := center + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * s * 0.3
	var head := PackedVector2Array([tip + Vector2(s * 0.17, s * 0.02), tip + Vector2(-s * 0.08, -s * 0.14), tip + Vector2(-s * 0.02, s * 0.16)])
	if w > 0.0:
		draw_polyline(head + PackedVector2Array([head[0]]), c, w + 1.0, true)
	draw_colored_polygon(head, c)


func _help(o: Vector2, s: float, c: Color, w: float) -> void:
	var center := _p(o, s, 0.5, 0.5)
	draw_arc(center, s * 0.4, 0, TAU, 32, c, s * 0.07 + w, true)
	draw_arc(_p(o, s, 0.5, 0.38), s * 0.13, deg_to_rad(200), deg_to_rad(400), 16, c, s * 0.08 + w, true)
	draw_line(_p(o, s, 0.5, 0.5), _p(o, s, 0.5, 0.6), c, s * 0.08 + w, true)
	draw_circle(_p(o, s, 0.5, 0.73), s * 0.05 + w * 0.5, c)


func _back(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_line(_p(o, s, 0.25, 0.5), _p(o, s, 0.8, 0.5), c, s * 0.1 + w, true)
	draw_polyline(PackedVector2Array([_p(o, s, 0.5, 0.22), _p(o, s, 0.22, 0.5), _p(o, s, 0.5, 0.78)]), c, s * 0.1 + w, true)


## Water: a drop.
func _drop(o: Vector2, s: float, c: Color, w: float) -> void:
	var pts := PackedVector2Array([_p(o, s, 0.5, 0.1)])
	for i in 13:
		var a := PI * i / 12.0
		pts.append(_p(o, s, 0.5 + cos(a) * 0.26, 0.62 + sin(a) * 0.26))
	if w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), c, w + 1.0, true)
	draw_colored_polygon(pts, c)


## Most hit points: a heart.
func _heart(o: Vector2, s: float, c: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var t := TAU * i / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(_p(o, s, 0.5 + x / 40.0, 0.48 + y / 40.0))
	if w > 0.0:
		draw_polyline(pts, c, w + 1.0, true)
	draw_colored_polygon(pts, c)


## Take an item: an arrow lifting it up out of a tray.
func _take(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_polyline(PackedVector2Array([_p(o, s, 0.18, 0.6), _p(o, s, 0.18, 0.84), _p(o, s, 0.82, 0.84), _p(o, s, 0.82, 0.6)]), c, s * 0.09 + w, true)
	draw_line(_p(o, s, 0.5, 0.66), _p(o, s, 0.5, 0.2), c, s * 0.1 + w, true)
	draw_polyline(PackedVector2Array([_p(o, s, 0.3, 0.38), _p(o, s, 0.5, 0.16), _p(o, s, 0.7, 0.38)]), c, s * 0.1 + w, true)


## Done: a tick.
func _check(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_polyline(PackedVector2Array([_p(o, s, 0.1, 0.54), _p(o, s, 0.38, 0.82), _p(o, s, 0.9, 0.2)]), c, s * 0.16 + w, true)


## Still to be done: a small ring.
func _todo(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_arc(_p(o, s, 0.5, 0.5), s * 0.32, 0, TAU, 24, c, s * 0.12 + w, true)


func _close(o: Vector2, s: float, c: Color, w: float) -> void:
	for y: float in [0.12, 0.88]:
		draw_line(_p(o, s, 0.12, y), _p(o, s, 0.88, 1.0 - y), c, s * 0.15 + w, true)


func _plus(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_line(_p(o, s, 0.5, 0.1), _p(o, s, 0.5, 0.9), c, s * 0.14 + w, true)
	draw_line(_p(o, s, 0.1, 0.5), _p(o, s, 0.9, 0.5), c, s * 0.14 + w, true)


## A die showing five.
func _dice(o: Vector2, s: float, c: Color, w: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = c
	box.set_corner_radius_all(int(s * 0.2))
	draw_style_box(box, Rect2(_p(o, s, 0.08, 0.08) - Vector2(w, w) / 2.0, Vector2(0.84, 0.84) * s + Vector2(w, w)))
	if w == 0.0:
		for at in [Vector2(0.5, 0.5), Vector2(0.29, 0.29), Vector2(0.71, 0.29), Vector2(0.29, 0.71), Vector2(0.71, 0.71)]:
			draw_circle(_p(o, s, at.x, at.y), s * 0.085, Color(0.1, 0.08, 0.07), true, -1.0, true)


func _down(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_polyline(PackedVector2Array([_p(o, s, 0.14, 0.34), _p(o, s, 0.5, 0.7), _p(o, s, 0.86, 0.34)]), c, s * 0.13 + w, true)


## Damage: a sword, point up.
func _sword(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_colored_polygon(PackedVector2Array([_p(o, s, 0.5, 0.06), _p(o, s, 0.59, 0.18), _p(o, s, 0.57, 0.64),
		_p(o, s, 0.43, 0.64), _p(o, s, 0.41, 0.18)]), c)
	draw_line(_p(o, s, 0.24, 0.66), _p(o, s, 0.76, 0.66), c, s * 0.1 + w, true)
	draw_line(_p(o, s, 0.5, 0.66), _p(o, s, 0.5, 0.86), c, s * 0.1 + w, true)
	draw_circle(_p(o, s, 0.5, 0.91), s * 0.06 + w / 2.0, c)


## Attack speed: a lightning bolt.
func _bolt(o: Vector2, s: float, c: Color, w: float) -> void:
	var pts := PackedVector2Array([_p(o, s, 0.6, 0.04), _p(o, s, 0.2, 0.56), _p(o, s, 0.47, 0.56),
		_p(o, s, 0.38, 0.96), _p(o, s, 0.8, 0.4), _p(o, s, 0.53, 0.4)])
	if w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), c, w + 1.0, true)
	draw_colored_polygon(pts, c)


## Range: rings spreading from a dot.
func _rings(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_circle(_p(o, s, 0.5, 0.5), s * 0.1 + w / 2.0, c)
	draw_arc(_p(o, s, 0.5, 0.5), s * 0.25, 0.0, TAU, 28, c, s * 0.07 + w, true)
	draw_arc(_p(o, s, 0.5, 0.5), s * 0.41, 0.0, TAU, 36, c, s * 0.06 + w, true)


## Nearest: a crosshair.
func _crosshair(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_arc(_p(o, s, 0.5, 0.5), s * 0.28, 0.0, TAU, 28, c, s * 0.08 + w, true)
	for d in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		draw_line(_p(o, s, 0.5 + d.x * 0.12, 0.5 + d.y * 0.12), _p(o, s, 0.5 + d.x * 0.42, 0.5 + d.y * 0.42), c, s * 0.08 + w, true)
	draw_circle(_p(o, s, 0.5, 0.5), s * 0.05 + w / 2.0, c)


## Furthest along the road: two chevrons pointing ahead.
func _chevrons(o: Vector2, s: float, c: Color, w: float) -> void:
	for x0 in [0.22, 0.48]:
		draw_polyline(PackedVector2Array([_p(o, s, x0, 0.22), _p(o, s, x0 + 0.26, 0.5), _p(o, s, x0, 0.78)]), c, s * 0.1 + w, true)


## Armored: a shield, its right half in shadow.
func _armor(o: Vector2, s: float, c: Color, w: float) -> void:
	var left := PackedVector2Array([_p(o, s, 0.5, 0.06), _p(o, s, 0.5, 0.95), _p(o, s, 0.3, 0.8), _p(o, s, 0.17, 0.6), _p(o, s, 0.12, 0.38), _p(o, s, 0.12, 0.18), _p(o, s, 0.32, 0.15)])
	var right := PackedVector2Array()
	for q in left:
		right.append(Vector2(2.0 * (o.x + 0.5 * s) - q.x, q.y))
	for half in [left, right]:
		if w > 0.0:
			draw_polyline(half, c, w + 1.0, true)
		draw_colored_polygon(half, c if half == left or w > 0.0 else c.darkened(0.38))


## Stealth: an eye, crossed out.
func _unseen(o: Vector2, s: float, c: Color, w: float) -> void:
	var lid := PackedVector2Array()
	for i in 21:
		var x := -1.0 + i / 10.0
		lid.append(_p(o, s, 0.5 + 0.44 * x, 0.5 - 0.27 * (1.0 - x * x)))
	for i in range(1, 21):
		var x := 1.0 - i / 10.0
		lid.append(_p(o, s, 0.5 + 0.44 * x, 0.5 + 0.27 * (1.0 - x * x)))
	draw_polyline(lid, c, s * 0.09 + w, true)
	draw_circle(_p(o, s, 0.5, 0.5), s * 0.13 + w / 2.0, c)
	if w == 0.0:
		draw_line(_p(o, s, 0.24, 0.92), _p(o, s, 0.84, 0.16), Color(0.08, 0.07, 0.06), s * 0.24)  # a gap round the stroke
	draw_line(_p(o, s, 0.17, 0.86), _p(o, s, 0.83, 0.14), c, s * 0.1 + w, true)


## Regen: a heart with a plus.
func _healing(o: Vector2, s: float, c: Color, w: float) -> void:
	_heart(o - Vector2(s, s) * 0.08, s * 1.16, c, w)
	if w == 0.0:
		var dark := Color(0.1, 0.07, 0.05)
		draw_line(_p(o, s, 0.5, 0.3), _p(o, s, 0.5, 0.66), dark, s * 0.13)
		draw_line(_p(o, s, 0.32, 0.48), _p(o, s, 0.68, 0.48), dark, s * 0.13)


## Boss: a skull.
func _skull(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_circle(_p(o, s, 0.5, 0.42), s * 0.36 + w / 2.0, c)
	draw_rect(Rect2(_p(o, s, 0.31, 0.6) - Vector2(w, w) / 2.0, Vector2(0.38, 0.3) * s + Vector2(w, w)), c)
	if w > 0.0:
		return
	var dark := Color(0.1, 0.08, 0.07)
	for x: float in [0.36, 0.64]:
		draw_circle(_p(o, s, x, 0.45), s * 0.1, dark)
	draw_colored_polygon(PackedVector2Array([_p(o, s, 0.5, 0.55), _p(o, s, 0.56, 0.66), _p(o, s, 0.44, 0.66)]), dark)
	for x: float in [0.42, 0.5, 0.58]:
		draw_line(_p(o, s, x, 0.76), _p(o, s, x, 0.92), dark, s * 0.04)


## Immune: a star of warding, with a small one beside it.
func _ward(o: Vector2, s: float, c: Color, w: float) -> void:
	for star in [[0.44, 0.55, 0.43], [0.83, 0.18, 0.18]]:
		var pts := PackedVector2Array()
		for i in 32:
			var a := TAU * i / 32.0
			var r: float = star[2] * (0.26 + 0.74 * pow(absf(cos(2.0 * a)), 5.0))
			pts.append(_p(o, s, star[0] + cos(a) * r, star[1] + sin(a) * r))
		if w > 0.0:
			draw_polyline(pts + PackedVector2Array([pts[0]]), c, w + 1.0, true)
		draw_colored_polygon(pts, c)


func _pause(o: Vector2, s: float, c: Color, w: float) -> void:
	draw_rect(Rect2(_p(o, s, 0.28, 0.2) - Vector2(w, w) / 2, Vector2(s * 0.14 + w, s * 0.6 + w)), c)
	draw_rect(Rect2(_p(o, s, 0.58, 0.2) - Vector2(w, w) / 2, Vector2(s * 0.14 + w, s * 0.6 + w)), c)


func _play(o: Vector2, s: float, c: Color, w: float) -> void:
	var tri := PackedVector2Array([_p(o, s, 0.3, 0.18), _p(o, s, 0.8, 0.5), _p(o, s, 0.3, 0.82)])
	if w > 0.0:
		draw_polyline(tri + PackedVector2Array([tri[0]]), c, w + 1.0, true)
	draw_colored_polygon(tri, c)
