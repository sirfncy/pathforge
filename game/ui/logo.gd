class_name PathforgeLogo
extends TextureRect
## The Pathforge logo: a hexagonal maze with a glowing road to the core of the forge, and the name
## in letters hewn from the same steel. tools/logo.gd bakes it, and the app's icon.

const PICTURE := preload("res://assets/ui/logo.png")


func _init(height: float) -> void:
	texture = PICTURE
	expand_mode = EXPAND_IGNORE_SIZE
	custom_minimum_size = Vector2(height * PICTURE.get_width() / PICTURE.get_height(), height)
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # a large picture, scaled down smoothly
