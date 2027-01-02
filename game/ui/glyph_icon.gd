class_name GlyphIcon
extends Control
## A symbol of the interface: steel and bronze, forged by tools/glyphs.gd. All of them lie side
## by side on one picture, in this order.

const KINDS: Array[String] = ["production", "logistics", "defense", "special", "build", "trash", "menu", "close",
	"plus", "down", "check", "todo", "take", "dice", "drop", "aim_strongest",
	"aim_first", "aim_nearest", "stat_damage", "stat_speed", "stat_range", "armored", "stealth", "regen",
	"immune", "boss", "switch_off", "switch_on", "arrow", "arrow_left", "arrow_right", "star",
	"split", "mend", "gates", "roar", "brood", "ward", "aim_weakest"]
const COLUMNS := 8
const CELL := 128     ## pixels a symbol has on the picture, with the room round it
const MARGIN := 0.08  ## that room, for its shadow, as a share of the symbol's size
const SHEET := preload("res://assets/ui/glyphs.png")

var color := Color.WHITE  ## what it is tinted with
var kind: String:         ## which one it shows
	set(k):
		if kind != k:
			kind = k
			queue_redraw()


func _init(which: String, side: float) -> void:
	kind = which
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var whole := Vector2.ONE * minf(size.x, size.y) * (1.0 + 2.0 * MARGIN)
	draw_texture_rect_region(SHEET, Rect2((size - whole) / 2.0, whole), spot_of(kind), color)


## Where a symbol lies on the picture.
static func spot_of(which: String) -> Rect2:
	var i := KINDS.find(which)
	assert(i >= 0, "no such symbol: " + which)
	return Rect2(Vector2(i % COLUMNS, i / COLUMNS) * CELL, Vector2.ONE * CELL)


## A symbol as a picture of its own, for controls that want one. It fills the width; a picture
## that is lower than it is wide shows the middle of the symbol.
static func picture(which: String, side: Vector2i) -> ImageTexture:
	var spot := spot_of(which).grow_individual(0, -CELL * (1.0 - side.y / float(side.x)) / 2.0, 0, -CELL * (1.0 - side.y / float(side.x)) / 2.0)
	var img := SHEET.get_image().get_region(Rect2i(spot))
	img.resize(side.x * 3, side.y * 3, Image.INTERPOLATE_LANCZOS)  # sharp on a screen with many pixels
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(side)
	return tex
