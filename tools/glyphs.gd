extends SceneTree
## Forges the interface's symbols (see GlyphIcon) in the logo's steel, with bronze as the second
## metal, and lays them out on assets/ui/glyphs.png:
##   tools/unseen.py --path . --script tools/glyphs.gd      (then godot --import)
## Every symbol is drawn on 100 x 100 units and fills them: strokes are 13 to 16 wide.

const Forge := preload("res://tools/forge.gd")
const GAP := 3.2    ## the room a piece has round it when it lies over others
const RIDGE := 8.0  ## so far in from its edges a piece is hewn off

var _pieces: Array[Dictionary] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	var rows := ceili(GlyphIcon.KINDS.size() / float(GlyphIcon.COLUMNS))
	var sheet := Image.create_empty(GlyphIcon.COLUMNS * GlyphIcon.CELL, rows * GlyphIcon.CELL, false, Image.FORMAT_RGBA8)
	for i in GlyphIcon.KINDS.size():
		_pieces.clear()
		call("_" + GlyphIcon.KINDS[i])
		var img: Image = await Forge.bake(self, _material(), Vector2i.ONE * GlyphIcon.CELL, 4)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % GlyphIcon.COLUMNS, i / GlyphIcon.COLUMNS) * GlyphIcon.CELL)
	var path := "res://assets/ui/glyphs.png"
	print(path, " ", error_string(sheet.save_png(path)))
	quit()


func _material() -> ShaderMaterial:
	var edges := PackedVector4Array()
	var pieces := PackedVector4Array()
	var ridges := PackedFloat32Array()
	for piece in _pieces:
		var own: PackedVector4Array = Forge.edges(piece.shape)
		pieces.append(Vector4(edges.size(), edges.size() + own.size(), piece.metal, piece.gap))
		ridges.append(piece.ridge)
		edges.append_array(own)
	assert(edges.size() <= 1024 and pieces.size() <= 8)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/glyphs.gdshader")
	mat.set_shader_parameter("piece_count", pieces.size())
	edges.resize(1024)
	pieces.resize(8)
	ridges.resize(8)
	mat.set_shader_parameter("edges", edges)
	mat.set_shader_parameter("pieces", pieces)
	mat.set_shader_parameter("ridges", ridges)
	mat.set_shader_parameter("origin", -Vector2.ONE * 100.0 * GlyphIcon.MARGIN)
	mat.set_shader_parameter("extent", Vector2.ONE * 100.0 * (1.0 + 2.0 * GlyphIcon.MARGIN))
	return mat


func _steel(piece: Array[PackedVector2Array], worn := 1.8, ridge := RIDGE, gap := GAP, metal := 0.0) -> void:
	_pieces.append({"shape": Forge.worn(piece, worn) if worn > 0.0 else piece, "metal": metal, "ridge": ridge, "gap": gap})


func _bronze(piece: Array[PackedVector2Array], worn := 1.8, ridge := RIDGE, gap := GAP) -> void:
	_steel(piece, worn, ridge, gap, 1.0)


## Turned round the middle by some degrees, and made larger.
func _turned(piece: Array[PackedVector2Array], degrees: float, size := 1.0) -> Array[PackedVector2Array]:
	var by := Transform2D(deg_to_rad(degrees), Vector2(size, size), 0.0, Vector2(50, 50)) * Transform2D(0.0, Vector2(-50, -50))
	return Forge.moved(piece, by)


# ------------------------------------------------------------ the bar at the bottom

## Production: an anvil with an ingot on it.
func _production() -> void:
	_steel(Forge.shape([Vector2(1, 36), Vector2(28, 32), Vector2(97, 32), Vector2(97, 45), Vector2(84, 52), Vector2(68, 57), Vector2(66, 70),
		Vector2(83, 82), Vector2(83, 93), Vector2(23, 93), Vector2(23, 82), Vector2(40, 70), Vector2(38, 58), Vector2(20, 51)]), 2.2)
	_bronze(Forge.shape([Vector2(44, 11), Vector2(80, 11), Vector2(87, 28), Vector2(37, 28)]), 1.6, 6.0)


## Logistics: a crate on a belt.
func _logistics() -> void:
	var belt := Forge.worn(Forge.box(Vector2(2, 56), Vector2(98, 90)), 15.0)
	_steel(Forge.with_hole(belt, Forge.worn(Forge.box(Vector2(12, 66), Vector2(88, 80)), 6.5)), 0.0, 5.0)
	for x: float in [21.0, 50.0, 79.0]:
		_bronze(Forge.disc(Vector2(x, 73), 6.2), 0.0, 4.0, 0.0)
	var crate := Forge.box(Vector2(26, 5), Vector2(74, 51))
	for corner: Array in [[Vector2(35, 14), Vector2(35, 36), Vector2(56, 14)], [Vector2(65, 42), Vector2(65, 20), Vector2(44, 42)]]:
		crate = Forge.with_hole(crate, Forge.shape(corner))
	_bronze(crate, 1.4, 4.5)


## Defense: a tower.
func _defense() -> void:
	_steel(Forge.shape([Vector2(27, 34), Vector2(73, 34), Vector2(76, 78), Vector2(84, 82), Vector2(84, 94), Vector2(16, 94), Vector2(16, 82), Vector2(24, 78)]), 1.6)
	_steel(Forge.shape([Vector2(12, 5), Vector2(29, 5), Vector2(29, 15), Vector2(41.5, 15), Vector2(41.5, 5), Vector2(58.5, 5), Vector2(58.5, 15),
		Vector2(71, 15), Vector2(71, 5), Vector2(88, 5), Vector2(88, 32), Vector2(77, 40), Vector2(23, 40), Vector2(12, 32)]), 1.6)
	var arch: Array[Vector2] = [Vector2(62, 95), Vector2(38, 95)]
	for i in 13:
		arch.append(Vector2(50 - cos(PI * i / 12) * 12.0, 67 - sin(PI * i / 12) * 12.0))
	_bronze(Forge.shape(arch), 1.0, 5.0)


## Special: a crown.
func _special() -> void:
	_steel(Forge.shape([Vector2(14, 72), Vector2(5, 27), Vector2(28, 45), Vector2(50, 12), Vector2(72, 45), Vector2(95, 27), Vector2(86, 72)]), 1.6)
	_bronze(Forge.box(Vector2(12, 74), Vector2(88, 91)), 2.0, 7.0)
	for at: Vector2 in [Vector2(6.5, 22), Vector2(50, 9.5), Vector2(93.5, 22)]:
		_bronze(Forge.disc(at, 7.2), 0.0, 5.0)


## Build: a smith's hammer.
func _build() -> void:
	_bronze(_turned(Forge.box(Vector2(43, 30), Vector2(56, 108)), 45), 2.0)
	_steel(_turned(Forge.shape([Vector2(15, 11), Vector2(29, 11), Vector2(32, 14), Vector2(61, 14), Vector2(88, 24), Vector2(88, 31), Vector2(61, 42),
		Vector2(32, 42), Vector2(29, 45), Vector2(15, 45)]), 45), 1.6)


## Demolish: a bin with a lid.
func _trash() -> void:
	var bin := Forge.shape([Vector2(18, 32), Vector2(82, 32), Vector2(75, 95), Vector2(25, 95)])
	for x: float in [35.0, 50.0, 65.0]:
		var lean := (x - 50.0) * 0.1
		bin = Forge.with_hole(bin, Forge.shape([Vector2(x - 3.4, 45), Vector2(x + 3.4, 45), Vector2(x + 3.0 - lean, 82), Vector2(x - 3.0 - lean, 82)]))
	_steel(bin, 1.6, 4.5)
	_bronze(Forge.stroke([Vector2(36, 18), Vector2(36, 7.5), Vector2(64, 7.5), Vector2(64, 18)], 8.0), 1.4, 4.0)
	_steel(Forge.box(Vector2(8, 15), Vector2(92, 28)), 2.4, 6.0)


# ------------------------------------------------------------ marks on buttons

func _menu() -> void:
	for y: float in [21.0, 50.0, 79.0]:
		_steel(Forge.box(Vector2(8, y - 8), Vector2(92, y + 8)), 2.6)


func _close() -> void:
	_steel(Forge.unite(Forge.stroke([Vector2(12, 12), Vector2(88, 88)], 17), Forge.stroke([Vector2(88, 12), Vector2(12, 88)], 17)), 1.8)


func _plus() -> void:
	_steel(Forge.unite(Forge.stroke([Vector2(50, 6), Vector2(50, 94)], 17), Forge.stroke([Vector2(6, 50), Vector2(94, 50)], 17)), 1.8)


func _down() -> void:
	_steel(Forge.stroke([Vector2(9, 32), Vector2(50, 73), Vector2(91, 32)], 17), 1.8)


func _check() -> void:
	_steel(Forge.stroke([Vector2(8, 53), Vector2(38, 82), Vector2(92, 19)], 18), 1.8)


func _todo() -> void:
	_steel(Forge.ring(Vector2(50, 50), 33, 15), 0.0)


## Take: up and out of a tray.
func _arrow() -> void:
	_steel(_an_arrow(), 1.8)


func _arrow_left() -> void:
	_steel(_turned(_an_arrow(), -90), 1.8)


func _arrow_right() -> void:
	_steel(_turned(_an_arrow(), 90), 1.8)


func _an_arrow() -> Array[PackedVector2Array]:
	return Forge.unite(Forge.box(Vector2(40, 40), Vector2(60, 92)), Forge.shape([Vector2(50, 7), Vector2(90, 52), Vector2(10, 52)]))


## What has been learnt.
func _star() -> void:
	var out: Array[Vector2] = []
	for i in 10:
		out.append(Vector2(50, 54) + Vector2.from_angle(TAU * i / 10 - PI / 2.0) * (48.0 if i % 2 == 0 else 21.0))
	_bronze(Forge.shape(out), 1.0, 24.0)


func _take() -> void:
	_bronze(Forge.stroke([Vector2(11, 58), Vector2(11, 88), Vector2(89, 88), Vector2(89, 58)], 14), 1.8, 7.0)
	_steel(Forge.unite(Forge.box(Vector2(42.5, 30), Vector2(57.5, 74)), Forge.shape([Vector2(50, 4), Vector2(80, 38), Vector2(20, 38)])), 1.8)


## A die showing five.
func _dice() -> void:
	var die := Forge.worn(Forge.box(Vector2(8, 8), Vector2(92, 92)), 13.0)
	for at: Vector2 in [Vector2(50, 50), Vector2(28, 28), Vector2(72, 28), Vector2(28, 72), Vector2(72, 72)]:
		die = Forge.with_hole(die, Forge.disc(at, 8.0))
	_steel(die, 0.0, 6.0)


## A switch: a knob in a groove, which is red when it is on.
func _switch(on: bool) -> void:
	var rim := Forge.worn(Forge.box(Vector2(0, 23), Vector2(100, 77)), 26.5)
	var groove := Forge.worn(Forge.box(Vector2(7, 30), Vector2(93, 70)), 19.5)
	if on:
		_steel(groove, 0.0, 4.0, 0.0, 2.0)
	_bronze(Forge.with_hole(rim, groove), 0.0, 3.5, 0.0)
	_steel(Forge.disc(Vector2(73 if on else 27, 50), 16.0), 0.0, 9.0)


func _switch_off() -> void:
	_switch(false)


func _switch_on() -> void:
	_switch(true)


# ------------------------------------------------------------ figures, and what a tower aims at

## Lives, and the monster with the most health.
func _heart_of(size: float, at: Vector2) -> Array[PackedVector2Array]:
	var out := PackedVector2Array()
	for i in 90:
		var t := TAU * i / 90
		out.append(at + Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * size)
	return [out]


func _aim_strongest() -> void:
	_steel(_heart_of(2.92, Vector2(50, 45)), 1.0, 10.0)


## The one with the least health: the same heart, all but empty.
func _aim_weakest() -> void:
	_bronze(_heart_of(1.0, Vector2(50, 47)), 0.0, 5.0)
	_steel(Forge.with_hole(_heart_of(2.92, Vector2(50, 45)), _heart_of(1.95, Vector2(50, 46))), 1.0, 6.0)


## The one furthest along the road, and the way goods flow.
func _aim_first() -> void:
	for x: float in [14.0, 48.0]:
		_steel(Forge.stroke([Vector2(x, 12), Vector2(x + 34, 50), Vector2(x, 88)], 16), 1.8)


func _aim_nearest() -> void:
	var sight := Forge.ring(Vector2(50, 50), 31, 13)
	for i in 4:
		sight = Forge.unite(sight, _turned(Forge.box(Vector2(43.5, 1), Vector2(56.5, 30)), 90.0 * i))
	_steel(sight, 0.8, 6.5)
	_bronze(Forge.disc(Vector2(50, 50), 7.5), 0.0, 5.0)


## Damage: a sword.
func _stat_damage() -> void:
	_steel(_turned(Forge.shape([Vector2(50, -14), Vector2(60, 2), Vector2(59, 66), Vector2(41, 66), Vector2(40, 2)]), 45), 0.6, 10.0)
	_bronze(_turned(Forge.box(Vector2(44.5, 74), Vector2(55.5, 101)), 45), 0.8, 5.5)
	_bronze(_turned(Forge.shape([Vector2(19, 61), Vector2(50, 65), Vector2(81, 61), Vector2(81, 72), Vector2(50, 77), Vector2(19, 72)]), 45), 1.4, 5.5)
	_bronze(_turned(Forge.disc(Vector2(50, 107), 8.5), 45), 0.0, 6.0)


## Attack speed: a bolt of lightning.
func _stat_speed() -> void:
	_steel(Forge.shape([Vector2(70, 0), Vector2(9, 58), Vector2(42, 58), Vector2(27, 100), Vector2(91, 40), Vector2(57, 40)]), 1.2, 10.0)


## Range: rings spreading from the middle.
func _stat_range() -> void:
	_steel(Forge.ring(Vector2(50, 50), 42, 11), 0.0, 5.5)
	_steel(Forge.ring(Vector2(50, 50), 24, 10), 0.0, 5.0)
	_bronze(Forge.disc(Vector2(50, 50), 9.5), 0.0, 6.0)


## Water.
func _drop() -> void:
	var out: Array[Vector2] = [Vector2(50, 2)]
	for i in 61:
		var a := lerpf(-0.42, PI + 0.42, i / 60.0)
		out.append(Vector2(50, 64) + Vector2(cos(a), sin(a)) * 32.0)
	_steel(Forge.shape(out), 0.8, 13.0)


# ------------------------------------------------------------ what monsters are

func _armored() -> void:
	_steel(Forge.shape([Vector2(50, 2), Vector2(70, 11), Vector2(92, 14), Vector2(90, 44), Vector2(80, 68), Vector2(66, 85), Vector2(50, 97),
		Vector2(34, 85), Vector2(20, 68), Vector2(10, 44), Vector2(8, 14), Vector2(30, 11)]), 1.2, 30.0)


## Stealth: an eye, crossed out.
func _stealth() -> void:
	var lids: Array[Array] = []
	for grow: float in [0.0, 1.0]:
		var line: Array[Vector2] = []
		for i in 48:
			var x := -1.0 + i / 12.0 if i < 24 else 1.0 - (i - 24) / 12.0
			line.append(Vector2(50 + (50 - 17 * grow) * x, 50 + (32 - 11.5 * grow) * (1.0 - x * x) * (-1.0 if i < 24 else 1.0)))
		lids.append(line)
	_steel(Forge.with_hole(Forge.shape(lids[0]), Forge.shape(lids[1])), 0.0, 6.0)
	_steel(Forge.disc(Vector2(50, 50), 11.5), 0.0, 7.0)
	_steel(Forge.stroke([Vector2(14, 90), Vector2(86, 10)], 13), 1.4, 6.5, 8.0)


## Regen: a heart that mends.
func _regen() -> void:
	var cross := Forge.unite(Forge.box(Vector2(43, 25), Vector2(57, 69)), Forge.box(Vector2(28, 40), Vector2(72, 54)))
	_steel(Forge.with_hole(_heart_of(3.0, Vector2(50, 45)), cross), 1.0, 5.0)


## Immune: a star of warding, with a small one beside it.
func _immune() -> void:
	for star: Array in [[Vector2(43, 56), 43.0, 12.5], [Vector2(83, 17), 17.0, 5.5]]:
		var out: Array[Vector2] = []
		for i in 8:
			out.append(star[0] + Vector2.from_angle(TAU * i / 8) * (star[1] if i % 2 == 0 else star[2] * 1.15))
		_steel(Forge.shape(out), 0.5, 20.0)


## Splits: cracked in two, and the halves come apart.
func _split() -> void:
	var crack: Array[Vector2] = [Vector2(50, -6), Vector2(39, 20), Vector2(59, 41), Vector2(41, 62), Vector2(60, 82), Vector2(50, 106)]
	for side: float in [-1.0, 1.0]:
		var half := PackedVector2Array(crack)
		half.append_array([Vector2(50 + 70 * side, 106), Vector2(50 + 70 * side, -6)])
		var piece: Array[PackedVector2Array] = []
		for p in Geometry2D.intersect_polygons(Forge.disc(Vector2(50, 50), 41)[0], half):
			piece.append(p)
		_steel(Forge.moved(piece, Transform2D(deg_to_rad(9.0 * side), Vector2(50, 50)) * Transform2D(0.0, Vector2(-50 + 8.5 * side, -50))), 1.6, 11.0, 0.0)


## Healers: a cross that heals what is round it.
func _mend() -> void:
	_steel(Forge.unite(Forge.box(Vector2(42.5, 22), Vector2(57.5, 78)), Forge.box(Vector2(22, 42.5), Vector2(78, 57.5))), 1.6, 7.0)
	for side: float in [0.0, PI]:
		var arc: Array[Vector2] = []
		for i in 25:
			arc.append(Vector2(50, 50) + Vector2.from_angle(side + lerpf(-0.8, 0.8, i / 24.0)) * 44.0)
		_steel(Forge.stroke(arc, 10.5), 1.2, 5.0)


## Two ways in: they meet, and go on as one.
func _gates() -> void:
	var ways := Forge.unite(Forge.stroke([Vector2(15, 4), Vector2(15, 24), Vector2(50, 52), Vector2(50, 74)], 14),
		Forge.stroke([Vector2(85, 4), Vector2(85, 24), Vector2(50, 52)], 14))
	_steel(Forge.unite(ways, Forge.shape([Vector2(24, 66), Vector2(76, 66), Vector2(50, 98)])), 1.4, 6.5)


## Roar: a maw thrown open, and the sound that comes out of it.
func _roar() -> void:
	for side: float in [-1.0, 1.0]:
		var jaw: Array[Vector2] = []
		for at: Vector2 in [Vector2(1, 2), Vector2(3, 32), Vector2(20, 47), Vector2(59, 47), Vector2(54, 18), Vector2(43, 31), Vector2(35, 13), Vector2(26, 24), Vector2(17, 2)]:
			jaw.append(Vector2(at.x, 50 + at.y * side))
		_steel(Forge.shape(jaw), 0.8, 7.0, 0.0)
	for k in 2:
		var arc: Array[Vector2] = []
		for i in 25:
			arc.append(Vector2(24, 50) + Vector2.from_angle(lerpf(-0.42, 0.42, i / 24.0) * (1.0 + 0.25 * k)) * (47.0 + 23.0 * k))
		_steel(Forge.stroke(arc, 11.5), 1.2, 5.0)


## Brood: a large egg behind two small ones.
func _brood() -> void:
	for egg: Array in [[Vector2(50, 40), 30.0], [Vector2(25, 74), 19.0], [Vector2(75, 74), 19.0]]:
		var out: Array[Vector2] = []
		for i in 40:
			var way := Vector2.from_angle(TAU * i / 40)
			out.append(egg[0] + Vector2(way.x * (1.0 + 0.16 * way.y), way.y * (1.3 if way.y < 0.0 else 1.12)) * egg[1])
		_steel(Forge.shape(out), 0.6, 13.0 if egg[1] > 20.0 else 9.0)


## Ward: a shell closed round what it keeps from harm.
func _ward() -> void:
	for k in 3:
		var arc: Array[Vector2] = []
		for i in 25:
			arc.append(Vector2(50, 50) + Vector2.from_angle(-PI / 2 + TAU * k / 3 + lerpf(-0.86, 0.86, i / 24.0)) * 41.0)
		_steel(Forge.stroke(arc, 13.0), 1.2, 6.0)
	_steel(Forge.shape([Vector2(50, 27), Vector2(69, 50), Vector2(50, 73), Vector2(31, 50)]), 1.0, 12.0)


## Boss: a skull.
func _boss() -> void:
	var head := Forge.unite(Forge.disc(Vector2(50, 42), 44, 40), Forge.shape([Vector2(20, 60), Vector2(80, 60), Vector2(70, 78), Vector2(70, 98), Vector2(30, 98), Vector2(30, 78)]))
	for side: float in [-1.0, 1.0]:
		var eye: Array[Vector2] = []
		for at: Vector2 in [Vector2(9, 47), Vector2(33, 37), Vector2(35, 51), Vector2(27, 61), Vector2(13, 60)]:
			eye.append(Vector2(50 + at.x * side, at.y))
		head = Forge.with_hole(head, Forge.shape(eye))
	head = Forge.with_hole(head, Forge.shape([Vector2(50, 60), Vector2(57, 73), Vector2(43, 73)]))
	for x: float in [43.0, 57.0]:
		head = Forge.with_hole(head, Forge.box(Vector2(x - 2.6, 82), Vector2(x + 2.6, 94)))
	_steel(head, 1.6, 6.0)
