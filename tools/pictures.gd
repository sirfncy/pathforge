extends SceneTree
## Photographs the game for its title screen (assets/ui/title_backdrop.png) and for the web page
## (site/img), and cuts the page's plates out of the interface's sheet. Run it with
## tools/pictures.sh, which opens the maze scene (main.gd: --maze) in a hidden window.

const DUSK := preload("res://tools/dusk_sky.gdshader")
const SITE := "res://site/img/"
## From low down, with a horizon. name: [camera, what it looks at, field of view, second of the day]
const LOW := {
	"title": [Vector3(23, 5.4, 46.4), Vector3(13, 2.9, 31), 38.0, 208.0],
	"tall": [Vector3(20, 7.0, 46.0), Vector3(12.5, 3.4, 31), 62.0, 208.0],
}
## As in the game. name: [the middle of the picture, tiles from top to bottom, second of the day]
const HIGH := {
	"maze": [Vector2(14.5, 26.5), 17.0, 0.0],
	"works": [Vector2(11.5, 36.0), 9.0, 196.0],
	"night": [Vector2(14.0, 24.0), 10.0, 250.0],
}
const PLATES := ["panel", "button", "red"]

var _main: Node
var _camera := Camera3D.new()


func _initialize() -> void:
	change_scene_to_file("res://game/main.tscn")
	_run()


func _run() -> void:
	await create_timer(5.0).timeout  # shaders, icons and the first shots
	_main = current_scene
	var lives: int = _main.world.lives
	_main.world.lives = 1 << 30  # the battle goes on for all the pictures
	_main.add_child(_camera)
	_save_plates()
	var hud: Control = _main._hud
	for n in hud.get_children():
		if n is Label:  # the clock, the frame rate, the seed
			n.hide()
	var logo := await _logo()
	_save(logo, "logo", 900)
	for id: String in HIGH:
		var bare := id != "maze"  # one picture shows what the game looks like when played
		hud.visible = not bare
		_main._monster_view.show_bars = not bare
		if not bare:
			_main.world.lives = lives
		_save(await _photo_high(HIGH[id]), id, 1600)
		_main.world.lives = 1 << 30
	hud.hide()
	_main._monster_view.show_bars = false
	_set_dusk()
	var title := await _photo_low(LOW["title"])
	print("title ", error_string(title.save_png("res://assets/ui/title_backdrop.png")))
	_save(title, "title", 2560)
	_save(title, "title-small", 1280)
	var tall := await _photo_low(LOW["tall"])
	var side := tall.get_height() * 10 / 16
	_save(tall.get_region(Rect2i((tall.get_width() - side) / 2, 0, side, tall.get_height())), "tall", 900)
	_save_card(title, logo)
	var icon := Image.load_from_file("res://icon.png")
	icon.generate_mipmaps()
	icon.resize(180, 180, Image.INTERPOLATE_TRILINEAR)
	icon.save_png(SITE + "icon.png")
	quit()


## The land from low down has a horizon: sky behind the forest instead of the dark mist round
## the map, and a little haze.
func _set_dusk() -> void:
	var env: Environment = _main._light.env
	var sky := Sky.new()
	sky.sky_material = ShaderMaterial.new()
	sky.sky_material.shader = DUSK
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_light_color = Color(0.2, 0.11, 0.08)
	env.fog_sky_affect = 0.0
	for m: MeshInstance3D in _main.find_children("*", "MeshInstance3D", true, false):
		var mat := m.material_override as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path.ends_with("edge_fade.gdshader"):
			m.hide()


func _photo_low(v: Array) -> Image:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = v[2]
	_camera.near = 0.1
	_camera.far = 250.0
	_camera.position = v[0]
	_camera.look_at(v[1])
	_camera.make_current()
	_main._light.show_time(v[3])
	var env: Environment = _main._light.env
	env.fog_enabled = true
	env.fog_density = 0.008
	return await _photo()


func _photo_high(v: Array) -> Image:
	_main._rig.position = Vector3(v[0].x, 0, v[0].y)
	_main._rig.camera.size = v[1]
	_main._rig.fit_depth()
	_main._light.show_time(v[2])
	return await _photo()


func _photo() -> Image:
	await create_timer(1.0).timeout
	RenderingServer.force_draw(false)
	return root.get_texture().get_image()


## The logo as the title screen draws it.
func _logo() -> Image:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var logo := PathforgeLogo.new(2.4)
	view.size = Vector2i(logo.custom_minimum_size) + Vector2i(80, 0)  # the name is a little wider
	view.add_child(logo)
	root.add_child(view)
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var img := view.get_texture().get_image()
	view.queue_free()
	return img.get_region(img.get_used_rect())


## The picture shown where somebody links to the page: 1200 × 630.
func _save_card(title: Image, logo: Image) -> void:
	var card := title.duplicate() as Image
	card.resize(1200, 675, Image.INTERPOLATE_LANCZOS)
	card = card.get_region(Rect2i(0, 30, 1200, 630))
	card.convert(Image.FORMAT_RGBA8)
	var mark := logo.duplicate() as Image
	mark.resize(620, 620 * logo.get_height() / logo.get_width(), Image.INTERPOLATE_LANCZOS)
	mark.convert(Image.FORMAT_RGBA8)
	card.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), Vector2i(290, 44))
	card.convert(Image.FORMAT_RGB8)
	print("card ", error_string(card.save_jpg(SITE + "card.jpg", 0.86)))


## The plates of the page's panels and buttons, and the boards behind everything.
func _save_plates() -> void:
	var sheet: Image = load("res://assets/ui/plates.png")
	for id: String in PLATES:
		_save(sheet.get_region(Rect2i(UiTheme.art_rect(id))), id, 0)
	var spec: Dictionary = UiTheme.PLATES["panel"]
	var edge := int(spec.keep + spec.pad) * UiTheme.DENSITY
	_save(sheet.get_region(Rect2i(UiTheme.art_rect("panel")).grow(-edge)), "oak", 0)


## Photographs are squeezed hard; what has edges and holes (width 0, or the logo) is kept exact.
func _save(picture: Image, id: String, width: int) -> void:
	var img := picture.duplicate() as Image
	if width > 0 and width != img.get_width():
		img.resize(width, roundi(float(width) * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	var exact := width == 0 or id == "logo"
	print(id, " ", error_string(img.save_webp(SITE + id + ".webp", not exact, 0.8)))
