extends "res://tools/staged.gd"
## The posters: the pictures behind the title screen and the loading screen (assets/ui/title_backdrop.png,
## loading_backdrop.webp) and those at the top of the web page (site/img: title, tall). They are staged on the small map with the game's own
## pieces: works that feed every tower, a wall whose towers shoot for real, and creatures that stand
## where they are told to. tools/pictures.sh makes them all.
## Trying things out: … --script tools/poster.gd -- --monster-gallery --try=<file.jpg>
## [--only=title|web|tall|loading] [--moments=<how many, three ticks apart>]

const DUSK := preload("res://tools/dusk_sky.gdshader")
const SIZE := Vector2i(2560, 1440)
const LAND := 2  ## the layer of what the towers and the creatures stand on: it gets less of the sun
const AIR := 4   ## and that of the forest and of what flies: dark against the sky

## The set. A wall with towers keeps the monsters' road (row 15) away from the works.
const WALLS := [  # [from, to]
	[Vector2i(3, 17), Vector2i(27, 17)], [Vector2i(3, 12), Vector2i(25, 12)],
]
const TOWERS := {
	Vector2i(24, 17): "thunder", Vector2i(22, 17): "rockfall", Vector2i(20, 17): "volley", Vector2i(17, 17): "ranger",
	Vector2i(13, 17): "arrow", Vector2i(9, 17): "ranger",
	Vector2i(21, 12): "ranger", Vector2i(17, 12): "arrow", Vector2i(13, 12): "volley", Vector2i(8, 12): "arrow",
}
const LINES := [  # see staged.gd
	[ITEM.AETHER_ENERGY, [Vector2i(30, 18), Vector2i(24, 18), Vector2i(24, 17)], []],
	[ITEM.WOOD, [Vector2i(30, 25), Vector2i(25, 25), Vector2i(25, 24)], []],
	[ITEM.ARROW, [Vector2i(25, 22), Vector2i(25, 19), Vector2i(21, 19), Vector2i(21, 18), Vector2i(9, 18), Vector2i(9, 17)],
		[Vector2i(20, 18), Vector2i(17, 18), Vector2i(13, 18)]],
	[ITEM.STONE, [Vector2i(13, 21), Vector2i(20, 21)], []],
	[ITEM.BOULDER, [Vector2i(22, 21), Vector2i(22, 17)], [], [Vector2i(22, 19)]],
	[ITEM.IRON, [Vector2i(14, 26), Vector2i(19, 26), Vector2i(19, 25)], []],
	[ITEM.IRON_BAR, [Vector2i(22, 24), Vector2i(22, 29)], []],
	[ITEM.ARROW, [Vector2i(30, 11), Vector2i(8, 11), Vector2i(8, 12)], [Vector2i(21, 11), Vector2i(17, 11), Vector2i(13, 11)]],
]
const MINES := {  ## [what lies in the ground, the way the mine faces]
	Vector2i(12, 21): [ORE.STONE, 0], Vector2i(13, 20): [ORE.STONE, 1], Vector2i(13, 22): [ORE.STONE, 3],
	Vector2i(13, 26): [ORE.IRON, 0], Vector2i(14, 27): [ORE.IRON, 3],
}
const WORKS := [  # [kind, place, direction, recipe]
	[CELL.FACTORY, Vector2i(25, 24), 3, "arrows"], [CELL.FACTORY, Vector2i(20, 21), 0, "boulders"],
	[CELL.SMELTER, Vector2i(19, 24), 0, "iron_bars"], [CELL.TOWN_HALL, Vector2i(5, 20), 0, ""],
]
const CLEARED := [Rect2i(24, 12, 2, 2), Rect2i(24, 19, 2, 2), Rect2i(17, 25, 2, 2), Rect2i(12, 27, 2, 2), Rect2i(12, 18, 2, 2)]  ## ore that lies in the way

## Every picture: the camera, what it looks at, its field of view, how long the battle has gone
## on (ticks), and the creatures: [wave, place, the way it faces (degrees, 0 = to the camera),
## moment of its stride, size, and for those in the air how they dive and bank]. And if it is not
## dusk: the second of the day, and how much of the last light there is on the land.
const PICTURES := {
	# Behind the title screen, whose menu covers the left third.
	"title": {
		"camera": Vector3(30.5, 2.9, 19.2), "at": Vector3(20.0, 1.05, 19.4), "fov": 44.0, "wait": 69,
		"cast": [
			[8, Vector3(23.4, 0, 15.3), -24.0, 2.1, 1.3],
			[6, Vector3(20.6, 0, 15.5), -10.0, 0.0, 1.1],
			[1, Vector3(24.4, 0, 16.2), -24.0, 1.0, 1.0],
			[1, Vector3(22.4, 0, 14.2), -20.0, 3.4, 1.0],
			[4, Vector3(18.6, 0, 14.4), -10.0, 1.2, 1.0],
			[7, Vector3(16.6, 0, 15.9), 0.0, 0.4, 1.0],
			[8, Vector3(14.0, 0, 15.2), 0.0, 3.9, 1.1],
			[9, Vector3(14.5, 3.1, 14.9), -52.0, 0.8, 0.86, Vector2(8, 14)],
		],
	},
	# At the top of the web page, whose text stands in the middle.
	"web": {
		"camera": Vector3(31.0, 3.1, 19.8), "at": Vector3(20.0, 1.0, 20.6), "fov": 50.0, "wait": 69,
		"cast": [
			[8, Vector3(23.9, 0, 15.6), -26.0, 2.1, 1.3],
			[6, Vector3(20.6, 0, 15.5), -10.0, 0.0, 1.1],
			[1, Vector3(25.0, 0, 16.2), -24.0, 1.0, 1.0],
			[1, Vector3(22.6, 0, 14.2), -20.0, 3.4, 1.0],
			[4, Vector3(18.6, 0, 14.4), -10.0, 1.2, 1.0],
			[7, Vector3(16.6, 0, 15.9), 0.0, 0.4, 1.0],
			[8, Vector3(14.0, 0, 15.2), 0.0, 3.9, 1.1],
			[9, Vector3(14.5, 4.0, 13.4), -52.0, 0.8, 0.9, Vector2(8, 14)],
		],
	},
	# The same on a phone, held upright: only the middle of the picture is used, and most of it
	# is sky, for the text.
	"tall": {
		"camera": Vector3(31.5, 2.9, 18.4), "at": Vector3(20.0, 5.9, 17.6), "fov": 72.0, "wait": 65,
		"cast": [
			[8, Vector3(22.7, 0, 16.0), -14.0, 2.1, 1.25],
			[6, Vector3(19.8, 0, 15.5), -10.0, 0.0, 1.1],
			[7, Vector3(16.6, 0, 15.9), 0.0, 0.4, 1.0],
			[9, Vector3(23.3, 8.5, 17.4), -50.0, 0.8, 0.6, Vector2(4, 14)],
		],
	},
	# While a game is loaded: at night on the monsters' road, looking the way they come from. The logo
	# and the bar stand in the sky. The last one, as it changes the light.
	"loading": {
		"camera": Vector3(28.1, 1.8, 14.75), "at": Vector3(12.0, 8.45, 15.3), "fov": 69.0, "wait": 69, "time": 250.0, "last_light": 0.6,
		"cast": [
			[8, Vector3(19.9, 0, 15.0), 0.0, 2.1, 1.4],
			[6, Vector3(16.8, 0, 15.9), -8.0, 0.0, 1.1],
			[6, Vector3(15.8, 0, 14.3), 6.0, 2.0, 1.1],
			[7, Vector3(13.6, 0, 15.4), 0.0, 0.4, 1.1],
			[4, Vector3(18.6, 0, 13.7), -4.0, 1.2, 1.1],
			[9, Vector3(13.5, 12.6, 3.4), -58.0, 0.8, 1.15, Vector2(8, 14)],
		],
	},
}

var _camera := Camera3D.new()
var _last_light: DirectionalLight3D
var _actors: Array[Node3D] = []


func _run() -> void:
	await create_timer(1.0).timeout
	_main = current_scene
	for n: GeometryInstance3D in _main.find_children("*", "GeometryInstance3D", true, false):
		var many := n as MultiMeshInstance3D
		var forest := many != null and many.multimesh.mesh.surface_get_material(0) == Foliage.material()
		n.layers = AIR if forest else LAND
	_main._hud.hide()
	_main._monster_view.visible = false  # the creatures of the picture are posed by _cast
	_main.add_child(_camera)
	_lay_out()
	_light_up()
	await create_timer(4.0).timeout  # shaders, and the light on the land
	for id: String in PICTURES:
		if _arg("only") != "" and _arg("only") != id:
			continue
		if _arg("try") == "" and root.size != SIZE:  # the system may have fitted the window to the screen
			root.mode = Window.MODE_WINDOWED
			root.size = SIZE
		_cast([])
		await _ticks(90)  # every tower is loaded again
		_cast(PICTURES[id].cast)
		_main._light.show_time(PICTURES[id].get("time", 0.0))
		_last_light.light_energy = PICTURES[id].get("last_light", 1.25)
		_aim(PICTURES[id])
		await _ticks(PICTURES[id].wait)
		for i in maxi(int(_arg("moments")), 1):
			_hang(await _photo(), id, i)
			await _ticks(3)
	quit()


func _hang(img: Image, id: String, moment: int) -> void:
	if _arg("try") != "":
		_keep(img, id, 0, moment)
	elif img.get_size() != SIZE:
		push_error("%s is %s, not %s" % [id, img.get_size(), SIZE])
	elif id == "title":
		print("title_backdrop ", error_string(img.save_png("res://assets/ui/title_backdrop.png")))
	elif id == "loading":  # the first thing to show, so it is a small file
		img.convert(Image.FORMAT_RGB8)
		print("loading_backdrop ", error_string(img.save_webp("res://assets/ui/loading_backdrop.webp", true, 0.92)))
	elif id == "web":
		save(img, "title", 2560)
		save(img, "title-small", 1280)
	else:
		var side := img.get_height() * 10 / 16
		save(img.get_region(Rect2i((img.get_width() - side) / 2, 0, side, img.get_height())), "tall", 900)


func _lay_out() -> void:
	_clear(func(c: Vector2i) -> bool: return CLEARED.any(func(r: Rect2i) -> bool: return r.has_point(c)))
	var works := WORKS.duplicate()
	for c: Vector2i in MINES:
		_main.world.grid.set_resource(c, MINES[c][0])
		works.append([CELL.MINER, c, MINES[c][1], ""])
	for run: Array in WALLS:
		_wall(run[0], run[1])
	_build(TOWERS, LINES, works)


## Dusk: the last light lies low over the land, and behind the forest the sky still glows. What the
## picture is about is lit from the camera's side, as in the game, so that it stands out against it.
func _light_up() -> void:
	var light: Lighting = _main._light
	light.show_time(0.0)
	light.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.sun.directional_shadow_max_distance = 60.0
	light.sun.light_volumetric_fog_energy = 1.3
	light.sun.light_cull_mask = 1
	var low := light.sun.duplicate() as DirectionalLight3D
	low.light_cull_mask = LAND
	low.rotation_degrees = Vector3(-9.0, -78.0, 0)
	low.light_color = Color(1.0, 0.6, 0.32)
	low.light_volumetric_fog_energy = 0.0
	_main.add_child(low)
	_last_light = low
	var sky := Sky.new()
	sky.sky_material = ShaderMaterial.new()
	sky.sky_material.shader = DUSK
	sky.sky_material.set_shader_parameter("sunset", Vector2(-1.0, -0.22))
	var env := light.env
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.9, 0.78, 0.68)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_sky_affect = 0.0
	env.tonemap_exposure = 1.0
	env.ssil_enabled = true
	var frame := CanvasLayer.new()
	frame.layer = 100
	frame.add_child(Vignette.new())
	_main.add_child(frame)
	for f in [[Vector3(27.6, 2.4, 17.6), Color(1.0, 0.58, 0.26), 6.0, 8.5]]:
		var lamp := OmniLight3D.new()
		lamp.position = f[0]
		lamp.light_color = f[1]
		lamp.light_energy = f[2]
		lamp.omni_range = f[3]
		lamp.light_cull_mask = 1 | LAND
		lamp.shadow_enabled = true
		lamp.light_volumetric_fog_energy = 0.2
		_main.add_child(lamp)


## The creatures take their places. Those on the ground are in the game, so the towers aim at them.
func _cast(cast: Array) -> void:
	for a in _actors:
		a.queue_free()
	_actors.clear()
	_main.world.monsters.clear()
	for i in cast.size():
		var c: Array = cast[i]
		var wave: int = c[0]
		var beast := Beast.of(MonsterView.kind_of(wave))
		if c[1].y == 0.0:
			var m := SimMonster.new(300000 + i, Vector2i(int(c[1].x), int(c[1].z)), 0, 1 << 30)
			m.wave = wave
			_main.world.monsters.append(m)
		var body := beast.body()
		body.position = c[1] + Vector3(0, beast.fly if c[1].y == 0.0 else 0.0, 0)
		body.rotation_degrees.y = 90.0 + c[2]
		if c.size() > 5:
			body.rotation_degrees.x = c[5].x
			body.rotation_degrees.z = c[5].y
		body.scale = Vector3.ONE * float(MonsterView.LOOKS[wave][1]) * float(c[4])
		body.set_instance_shader_parameter("walk", c[3])
		if c[1].y > 0.0:
			body.layers = AIR
		_main.add_child(body)
		_actors.append(body)


func _aim(p: Dictionary) -> void:
	_camera.fov = p.fov
	_camera.near = 0.1
	_camera.far = 250.0
	_camera.position = p.camera
	_camera.look_at(p.at)
	var lens := CameraAttributesPractical.new()  # what is far away, and right in front, is a little soft
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 17.0
	lens.dof_blur_far_transition = 18.0
	lens.dof_blur_near_enabled = true
	lens.dof_blur_near_distance = 2.6
	lens.dof_blur_near_transition = 1.6
	lens.dof_blur_amount = 0.05
	_camera.attributes = lens
	_camera.make_current()
