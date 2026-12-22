class_name Thumbnails
extends Node
## Renders icons for the build menu and resources by photographing the models in small 3D
## worlds of their own (SubViewports), several side by side so it only takes a few frames. Done
## when the `ready_all` signal is emitted; before that, get_icon() returns null and the UI shows
## text instead. The icons are kept while the program runs: the next game has them at once.

signal ready_all

const SIZE := 256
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
				_frame(_lanes[i].camera, node)
			# Brighter light all round, and more for towers (dark stone reads poorly on the dark UI).
			var tower_icon: bool = SimTowerTypes.TYPES.has(key) or BuildCatalog.by_id(key).get("kind", -1) == SimGrid.Cell.TOWER
			_lanes[i].sun.light_energy = 2.4 * ICON_LIGHT.get(key, 1.0) * (1.25 if tower_icon else 1.0)
		# The first photo shows how large each one is; then the camera moves in until it fills the picture.
		await RenderingServer.frame_post_draw
		for i in now.size():
			if not now[i][0].begins_with("monster_"):
				_fill_picture(_lanes[i].camera, _photo(_lanes[i]).get_used_rect())
		await RenderingServer.frame_post_draw
		for i in now.size():
			var img := _photo(_lanes[i])
			img.generate_mipmaps()  # shown at many sizes, most of them small
			_icons[now[i][0]] = ImageTexture.create_from_image(img)
			nodes[i].free()
	for lane in _lanes:
		lane.viewport.queue_free()
	_lanes.clear()
	ready_all.emit()


static func _photo(lane: Dictionary) -> Image:
	return (lane.viewport as SubViewport).get_texture().get_image()


## Moves an icon's camera so that what it sees (`used`, in pixels) fills the picture.
static func _fill_picture(camera: Camera3D, used: Rect2i) -> void:
	if used.size.x <= 0 or used.size.y <= 0:
		return
	var per_pixel := camera.size / SIZE
	var off := (Vector2(used.get_center()) - Vector2(SIZE, SIZE) / 2.0) * per_pixel
	camera.position += camera.basis.x * off.x - camera.basis.y * off.y
	camera.size = maxf(used.size.x, used.size.y) * per_pixel * 1.06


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


## Dark icons get more light so they read on the dark UI.
const ICON_LIGHT := {"item_iron": 1.2, "item_iron_bar": 1.6, "item_steel": 1.2, "item_boulder": 1.2, "factory": 1.3, "academy": 1.3}


## Looks at a model from above at an angle, near enough to see all of it.
static func _frame(camera: Camera3D, node: Node3D) -> void:
	var box := _bounds(node)
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	camera.size = radius * 2.1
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
