class_name Thumbnails
extends Node
## Renders icons for the build menu and resources by photographing the models in small 3D
## worlds of their own (SubViewports), several side by side so it only takes a few frames. Done
## when the `ready_all` signal is emitted; before that, get_icon() returns null and the UI shows
## text instead. The icons are kept while the program runs: the next game has them at once.

signal ready_all

const SIZE := 128
const LANES := 8  ## photos taken in the same frame

static var _icons := {}   # key -> Texture2D

var _lanes: Array[Dictionary] = []  ## {viewport, stage, camera, sun}


func get_icon(key: String) -> Texture2D:
	return _icons.get(key)


## grid_view is needed to build the building models the same way as in the game.
func generate(grid_view: GridView) -> void:
	if not _icons.is_empty() or DisplayServer.get_name() == "headless":  # made already, or no graphics
		ready_all.emit()
		return
	var env := Lighting.make_environment()  # the same daylight as in the game
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_energy = 0.9  # a little more in the shadows: the icons lie on a dark panel
	env.tonemap_exposure = 1.0  # and what glows keeps its colour
	for i in LANES:
		_lanes.append(_make_lane(env))

	var jobs := _jobs(grid_view)
	for first in range(0, jobs.size(), LANES):
		var now := jobs.slice(first, first + LANES)
		var nodes: Array[Node3D] = []
		for i in now.size():
			var key: String = now[i][0]
			var node: Node3D = now[i][1].call()  # built only now, so the game starts sooner
			nodes.append(node)
			_lanes[i].stage.add_child(node)
			if key.begins_with("monster_"):
				_frame_portrait(_lanes[i].camera, node, PORTRAIT[key.trim_prefix("monster_")])
			else:
				_frame(_lanes[i].camera, node, ICON_ZOOM.get(key, 1.0))
			# Brighter light all round, and more for towers (dark stone reads poorly on the dark UI).
			var tower_icon: bool = SimTowerTypes.TYPES.has(key) or BuildCatalog.by_id(key).get("kind", -1) == SimGrid.Cell.TOWER
			_lanes[i].sun.light_energy = 2.4 * ICON_LIGHT.get(key, 1.0) * (1.25 if tower_icon else 1.0)
		await RenderingServer.frame_post_draw
		for i in now.size():
			var img := (_lanes[i].viewport as SubViewport).get_texture().get_image()
			if not now[i][0].begins_with("monster_"):
				img = _centred(img)
			if now[i][0].begins_with("titem_"):
				img = _lol_frame(img, TowerItemView.color_of(now[i][0].trim_prefix("titem_")))
			_icons[now[i][0]] = ImageTexture.create_from_image(img)
			nodes[i].free()
	for lane in _lanes:
		lane.viewport.queue_free()
	_lanes.clear()
	ready_all.emit()


func _make_lane(env: Environment) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_color = Color(1.0, 0.9, 0.74)
	viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	var stage := Node3D.new()
	viewport.add_child(stage)
	add_child(viewport)
	return {"viewport": viewport, "stage": stage, "camera": camera, "sun": sun}


## Every icon as [key, function that builds its model]. What shows first comes first: the
## resources and the wave at the top, then the build menu, then items and tower upgrades.
func _jobs(grid_view: GridView) -> Array:
	var item := func(i: int, turn: float) -> Node3D:  # as it lies on a belt
		var root := Node3D.new()
		Kit.show(ItemView.mesh_of(i), root).rotation.y = turn
		return root
	var jobs := [
		["item_wood", item.bind(SimBuilding.Item.WOOD, 0.5)],
		["item_stone", grid_view.stone_preview],  # light grey stone, not coal
		["item_mineral", grid_view.mineral_preview],
		["item_iron", grid_view.stone_preview.bind(Color(0.66, 0.4, 0.28))],  # a light rust, so it reads on the dark UI
		["item_aether", item.bind(SimBuilding.Item.AETHER, 0.0)],
	]
	for look in MonsterView.LOOKS:
		jobs.append(["monster_" + look.model, _monster.bind(look.model)])
	for e in BuildCatalog.ENTRIES:
		jobs.append([e.id, grid_view.make_preview.bind(e.id, 1, true)])
	jobs.append_array([
		["item_arrow", item.bind(SimBuilding.Item.ARROW, 0.8)],
		["item_boulder", item.bind(SimBuilding.Item.BOULDER, 0.0)],
		["item_fire_arrow", item.bind(SimBuilding.Item.FIRE_ARROW, 0.8)],
		["item_heavy_boulder", item.bind(SimBuilding.Item.HEAVY_BOULDER, 0.0)],
		["item_aether_arrow", item.bind(SimBuilding.Item.AETHER_ARROW, 0.8)],
		["item_aether_boulder", item.bind(SimBuilding.Item.AETHER_BOULDER, 0.0)],
		["item_iron_bar", _ingots],
		["item_steel", item.bind(SimBuilding.Item.STEEL, 0.6)],
		["item_aether_bolt", item.bind(SimBuilding.Item.AETHER_BOLT, 0.0)],
		["item_aether_glass", item.bind(SimBuilding.Item.AETHER_GLASS, 0.0)],
		["item_aether_energy", item.bind(SimBuilding.Item.AETHER_ENERGY, 0.0)],
		["wave", _monster.bind("Orc")],  # a wave to beat
	])
	for it in SimItems.ORDER:  # tower items
		jobs.append(["titem_" + it, TowerItemView.make_charm.bind(it)])
	for t in SimTowerTypes.TYPES:
		if BuildCatalog.by_id(t).is_empty():
			jobs.append([t, Towers.make.bind(t)])  # icons for the upgrades
	return jobs


func _monster(model: String) -> Node3D:
	return MonsterView.scene(model).instantiate()


## Iron bars: a little pyramid of them.
func _ingots() -> Node3D:
	var ingots := Node3D.new()
	for k in 3:
		Kit.show(ItemView.mesh_of(SimBuilding.Item.IRON_BAR), ingots, "", Vector3(0, 0.1 * (k / 2), [-0.125, 0.125, 0.0][k]))
	return ingots


## Place the camera at an angle from above so the model fills the image.
## Icons that read too small (or off centre) get zoomed in a little.
const ICON_ZOOM := {"item_stone": 0.72, "item_mineral": 0.72, "item_iron": 0.72, "wave": 0.6, "harvester": 0.92, "armory": 0.85, "town_hall": 0.9, "splitter": 0.72, "storehouse": 0.78, "miner": 0.78}
## Dark icons get more light so they read on the dark UI.
const ICON_LIGHT := {"item_iron": 1.2, "item_iron_bar": 1.6, "item_steel": 1.2, "item_boulder": 1.2, "factory": 1.3, "academy": 1.3}


## Tower item icons in the style of a MOBA item shop: the item over a deep radial glow in
## its own colour, a dark vignette, a bevelled gold frame and a soft inner highlight.
static func _lol_frame(item: Image, tint: Color) -> Image:
	var n := item.get_width()
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) / 2.0
	for y in n:
		for x in n:
			var d := (Vector2(x, y) - c).length() / (n * 0.5)
			var bg := tint.darkened(0.55).lerp(Color(0.03, 0.02, 0.03), clampf(d * 0.9, 0.0, 1.0))
			bg = bg.lerp(tint.lightened(0.2), clampf(0.45 - d, 0.0, 0.45))  # the glow behind it
			out.set_pixel(x, y, Color(bg, 1.0))
	# The item, scaled down a little so the frame never covers it.
	var small := item.duplicate() as Image
	small.resize(int(n * 0.86), int(n * 0.86), Image.INTERPOLATE_LANCZOS)
	var off := Vector2i((n - small.get_width()) / 2, (n - small.get_height()) / 2)
	out.blend_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), off)
	# Bevelled gold frame: bright top-left, dark bottom-right, a thin dark line inside.
	var gold := Color(0.85, 0.66, 0.3)
	for y in n:
		for x in n:
			var e := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			if e <= 4:
				var lit := 1.25 if (x < n - y) else 0.7
				var g := Color(gold.r * lit, gold.g * lit, gold.b * lit)
				if e == 0 or e == 4:
					g = g.darkened(0.55)
				out.set_pixel(x, y, g)
			elif e == 5:
				out.set_pixel(x, y, Color(0, 0, 0, 1))
	return out


## Moves the drawn part of an icon to the middle of the image (the camera looks down at an
## angle, so models otherwise sit low or high in their square).
static func _centred(img: Image) -> Image:
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return img
	var out := Image.create(img.get_width(), img.get_height(), false, img.get_format())
	var at := (Vector2i(img.get_width(), img.get_height()) - used.size) / 2
	out.blit_rect(img, used, at)
	return out


static func _frame(camera: Camera3D, node: Node3D, zoom: float) -> void:
	var box := _bounds(node)
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	camera.size = radius * 2.1 * zoom
	var dir := Vector3(1.0, 0.9, 1.2).normalized()
	camera.position = center + dir * 10.0
	camera.look_at(center, Vector3.UP)


## Portraits: where the face is (its height, as a share of the monster's) and how much of the
## monster's height the picture covers.
const PORTRAIT := {"GreenBlob": [0.5, 1.4], "Mushnub": [0.5, 1.1], "GreenSpikyBlob": [0.55, 1.3], "Armabee": [0.6, 1.0],
	"Dino": [0.67, 0.62], "Orc": [0.68, 0.6], "Yeti": [0.72, 0.56], "Ghost": [0.68, 0.72], "Demon": [0.68, 0.62], "Dragon_Evolved": [0.72, 0.66]}


## A monster from the front, a little from the side, on its face.
static func _frame_portrait(camera: Camera3D, node: Node3D, face: Array) -> void:
	var box := _bounds(node)
	var center := box.get_center()
	center.y = box.position.y + box.size.y * float(face[0])
	camera.size = box.size.y * float(face[1])
	camera.position = center + Vector3(0.45, 0.3, 1.0).normalized() * 10.0
	camera.look_at(center, Vector3.UP)


static func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := node.global_transform.affine_inverse() * m.global_transform
		var b := t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
