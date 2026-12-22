class_name Medallion
extends Control
## A monster's portrait in a round metal frame, which doubles as a clock (see the shader).

const SHADER := preload("res://game/ui/shaders/medallion.gdshader")
static var _blank: Texture2D

var picture: Texture2D:
	set(p):
		if p != picture:
			picture = p
			queue_redraw()
var clock := 0.0:  ## 0…1: how much of the frame is lit
	set(c):
		if not is_equal_approx(c, clock):
			clock = c
			(material as ShaderMaterial).set_shader_parameter("clock", c)


func _init(diameter: float) -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER
	(material as ShaderMaterial).set_shader_parameter("width", 3.0 / (diameter * 0.5))
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))


func _draw() -> void:
	draw_texture_rect(picture if picture != null else _blank, Rect2(Vector2.ZERO, size), false)
