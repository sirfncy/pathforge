class_name Thumbnails
extends Node
## Renders icons for the build menu and resources by photographing the models in small 3D
## worlds of their own (SubViewports), several side by side so it only takes a few frames. Done
## when the `ready_all` signal is emitted; before that, get_icon() returns null and the UI shows
## text instead. The icons are kept while the program runs: the next game has them at once.

signal ready_all
signal came(share: float)  ## so much of them is there

const SIZE := 256
const LANES := 8  ## photos taken in the same frame
const FITS := 6   ## times that the cameras may move at the most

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
				_frame_portrait(_lanes[i].camera, node, Beast.of(key.trim_prefix("monster_")))
			else:
				_frame(_lanes[i].camera, node, HEIGHT.get(key, 0.9))
			# Brighter light all round, and more for towers and monsters (dark ones read poorly on the dark UI).
			var dark: bool = key.begins_with("monster_") or SimTowerTypes.TYPES.has(key) or BuildCatalog.by_id(key).get("kind", -1) == SimGrid.Cell.TOWER
			_lanes[i].sun.light_energy = 2.4 * ICON_LIGHT.get(key, 1.0) * (1.25 if dark else 1.0)
		# The first photo shows how large each one is; then the camera moves in until it fills the picture.
		# What is cut off by an edge after all is taken again (the first photo of a new camera may be of nothing).
		for attempt in FITS:
			await RenderingServer.frame_post_draw
			var fits := true
			for i in now.size():
				if not now[i][0].begins_with("monster_"):
					fits = _fill_picture(_lanes[i].camera, _photo(_lanes[i]).get_used_rect(), attempt == 0) and fits
			if fits and attempt > 0:
				break
		for i in now.size():
			var img := _photo(_lanes[i])
			img.generate_mipmaps()  # shown at many sizes, most of them small
			_icons[now[i][0]] = ImageTexture.create_from_image(img)
			nodes[i].free()
		came.emit(minf(float(first + LANES) / jobs.size(), 1.0))
	for lane in _lanes:
		lane.viewport.queue_free()
	_lanes.clear()
	ready_all.emit()


func working() -> bool:
	return not _lanes.is_empty()


static func _photo(lane: Dictionary) -> Image:
	return (lane.viewport as SubViewport).get_texture().get_image()


## Moves an icon's camera so that what it sees (`used`, in pixels) fills the picture. False: it had to be moved.
static func _fill_picture(camera: Camera3D, used: Rect2i, first: bool) -> bool:
	if used.size.x <= 0 or used.size.y <= 0:
		return false
	var cut := used.position.x <= 0 or used.position.y <= 0 or used.end.x >= SIZE or used.end.y >= SIZE
	if not first and not cut and maxi(used.size.x, used.size.y) > SIZE * 0.88:
		return true
	var per_pixel := camera.size / SIZE
	var off := (Vector2(used.get_center()) - Vector2(SIZE, SIZE) / 2.0) * per_pixel
	camera.position += camera.basis.x * off.x - camera.basis.y * off.y
	camera.size = maxf(used.size.x, used.size.y) * per_pixel * (1.6 if cut else 1.06)  # cut: from farther off, to see all of it
	return false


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
	for kind in Beast.KINDS:
		jobs.append(["monster_" + kind, _monster.bind(kind)])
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
		["wave", _monster.bind("horned")],  # a wave to beat
	])
	for it in SimItems.ORDER:  # tower items
		jobs.append(["titem_" + it, _charm.bind(it)])
	for t in SimTowerTypes.TYPES:
		if BuildCatalog.by_id(t).is_empty():
			jobs.append([t, Towers.make.bind(t)])  # icons for the upgrades
	return jobs


## A tower item, turned so that it faces the camera.
func _charm(item: String) -> Node3D:
	var root := Node3D.new()
	Kit.show(Charms.mesh_of(item), root).rotation.y = 0.62
	return root


func _monster(kind: String) -> Node3D:
	var root := Node3D.new()
	root.add_child(Beast.of(kind).body())
	return root


## Iron bars: a little pyramid of them.
func _ingots() -> Node3D:
	var ingots := Node3D.new()
	for k in 3:
		Kit.show(ItemView.mesh_of(SimBuilding.Item.IRON_BAR), ingots, "", Vector3(0, 0.1 * (k / 2), [-0.125, 0.125, 0.0][k]))
	return ingots


## Dark icons get more light so they read on the dark UI.
const ICON_LIGHT := {"item_iron": 1.2, "item_iron_bar": 1.6, "item_steel": 1.2, "item_boulder": 1.2, "factory": 1.3, "academy": 1.3, "portal": 1.7}

## What lies flat on the ground is seen from higher up.
const HEIGHT := {"portal": 2.2}


## Looks at a model from above at an angle, near enough to see all of it.
static func _frame(camera: Camera3D, node: Node3D, height := 0.9) -> void:
	var box := _bounds(node)
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	camera.size = radius * 2.1
	var dir := Vector3(1.0, height, 1.2).normalized()
	camera.position = center + dir * 10.0
	camera.look_at(center, Vector3.UP)


## A monster from the front, a little from the side, on its face.
static func _frame_portrait(camera: Camera3D, node: Node3D, beast: Beast) -> void:
	camera.size = beast.face_size
	camera.position = beast.face + beast.face_from.normalized() * 10.0
	camera.look_at(beast.face, Vector3.UP)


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
