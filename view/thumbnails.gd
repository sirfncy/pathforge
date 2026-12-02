class_name Thumbnails
extends Node
## Renders icons for the build menu and resources by photographing the models
## in a small 3D world of its own (SubViewport). Done when the `ready_all` signal is emitted;
## before that, get_icon() returns null and the UI shows text instead.

signal ready_all

const SIZE := 128

var _icons := {}   # key -> Texture2D
var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D


func get_icon(key: String) -> Texture2D:
	return _icons.get(key)


func is_ready() -> bool:
	return not _icons.is_empty()


## grid_view is needed to build the building models the same way as in the game.
func generate(grid_view: GridView) -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Same muted, cold look as the game so the icons don't stand out as bright and cheerful.
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.5
	env.adjustment_brightness = 0.85
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.05
	sun.light_color = Color(0.85, 0.86, 0.9)
	_viewport.add_child(sun)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport.add_child(_camera)
	_stage = Node3D.new()
	_viewport.add_child(_stage)

	if DisplayServer.get_name() == "headless":
		ready_all.emit()  # no rendering without graphics
		return

	var jobs := []
	for e in BuildCatalog.ENTRIES:
		var prev: Node3D = grid_view.make_preview(e.id, 1, true)
		if e.id == "fence":  # the icon in a warmer, clearer brick brown than the muted wall
			Models.naturalize(prev, Color(0.62, 0.45, 0.31), 0.15, 0.5)
		jobs.append([e.id, prev])
	jobs.append(["item_mineral", grid_view.mineral_preview()])
	jobs.append(["item_wood", _item("nature/log_stack", Color(1, 1, 1))])
	var stone := grid_view.stone_preview()
	Models.tint(stone, Color(0.72, 0.71, 0.68))  # light grey stone, not coal
	jobs.append(["item_stone", stone])
	jobs.append(["item_arrow", _item("td/weapon-ammo-arrow", Color(1, 1, 1))])
	jobs.append(["item_boulder", _item("td/weapon-ammo-boulder", Color(1, 1, 1))])
	jobs.append(["item_fire_arrow", _item("td/weapon-ammo-arrow", ItemView.MAGIC)])
	jobs.append(["item_heavy_boulder", _item("td/weapon-ammo-boulder", ItemView.MAGIC)])
	var crystal := MeshInstance3D.new()
	crystal.mesh = Models.crystal_cluster_mesh(ItemView.AETHER, 0.3, 2.4)
	var crystal_root := Node3D.new()
	crystal_root.add_child(crystal)
	jobs.append(["item_aether", crystal_root])
	jobs.append(["item_aether_arrow", _item("td/weapon-ammo-arrow", ItemView.AETHER)])
	jobs.append(["item_aether_boulder", _item("td/weapon-ammo-boulder", ItemView.AETHER)])
	var iron_ore := grid_view.stone_preview()
	Models.tint(iron_ore, Color(0.8, 0.5, 0.36))  # a light rust, so it reads on the dark UI
	jobs.append(["item_iron", iron_ore])
	var ingots := Node3D.new()  # iron bars: a little pyramid of stubby ingots
	for k in 3:
		var bar := MeshInstance3D.new()
		bar.mesh = ItemView.ingot_mesh(ItemView.IRON_BAR)
		bar.position = Vector3([-0.08, 0.08, 0.0][k], 0.1 * (k / 2), 0)
		ingots.add_child(bar)
	jobs.append(["item_iron_bar", ingots])
	var beams := Node3D.new()  # steel: long blue-black bars stacked crosswise
	for k in 4:
		var bar := MeshInstance3D.new()
		bar.mesh = ItemView.steel_mesh()
		bar.position = Vector3(0, 0.06 * (k / 2), [-0.06, 0.06][k % 2]) if k < 2 else Vector3([-0.06, 0.06][k % 2], 0.06, 0)
		bar.rotation.y = 0.0 if k < 2 else PI / 2.0
		beams.add_child(bar)
	jobs.append(["item_steel", beams])
	for pair in [["item_aether_bolt", Models.crystal_cluster_mesh(ItemView.AETHER, 0.3, 3.0)], ["item_aether_glass", ItemView.powder_jar_mesh(2.0)], ["item_aether_energy", ItemView.energy_cell_mesh(2.0)]]:
		var holder := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = pair[1]
		holder.add_child(mi)
		jobs.append([pair[0], holder])
	jobs.append(["wave", (load("res://assets/monsters/Orc.gltf") as PackedScene).instantiate()])  # a wave to beat
	for it in SimItems.ORDER:  # tower items
		jobs.append(["titem_" + it, TowerItemView.make_charm(it)])
	for t in SimTowerTypes.TYPES:
		if BuildCatalog.by_id(t).is_empty():
			jobs.append([t, Models.tower(t)])  # icons for the upgrades

	for job in jobs:
		var node: Node3D = job[1]
		_stage.add_child(node)
		_frame(node, ICON_ZOOM.get(job[0], 1.0))
		# Brighter light all round, and more for towers (dark stone reads poorly on the dark UI).
		var tower_icon: bool = SimTowerTypes.TYPES.has(job[0]) or BuildCatalog.by_id(job[0]).get("kind", -1) == SimGrid.Cell.TOWER
		_sun.light_energy = 1.4 * ICON_LIGHT.get(job[0], 1.0) * (1.35 if tower_icon else 1.0)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _viewport.get_texture().get_image()
		if job[0].begins_with("titem_"):
			img = _lol_frame(_centred(img), TowerItemView.color_of(job[0].trim_prefix("titem_")))
		else:
			img = _centred(img)
		_icons[job[0]] = ImageTexture.create_from_image(img)
		node.queue_free()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ready_all.emit()


func _item(model: String, tint: Color) -> Node3D:
	var n := Models.make(model)
	if tint != Color(1, 1, 1):
		Models.tint(n, tint, 0.3)
	return n


## Place the camera at an angle from above so the model fills the image.
## Icons that read too small (or off centre) get zoomed in a little.
const ICON_ZOOM := {"item_stone": 0.72, "item_mineral": 0.72, "item_iron": 0.72, "wave": 0.6, "harvester": 0.92, "armory": 0.85, "town_hall": 0.9, "splitter": 0.72, "storehouse": 0.78, "miner": 0.78}
## Dark icons get more light so they read on the dark UI.
const ICON_LIGHT := {"item_iron": 1.6, "item_iron_bar": 1.9, "item_steel": 1.5, "fence": 1.0, "wall_hole": 1.6, "pipe": 2.0, "wave": 2.4, "belt": 2.6, "splitter": 2.2, "item_stone": 1.8, "item_mineral": 2.6}
var _sun: DirectionalLight3D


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


func _frame(node: Node3D, zoom := 1.0) -> void:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := node.global_transform.affine_inverse() * m.global_transform
		var b := t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var center := box.get_center()
	var radius := box.size.length() * 0.5
	_camera.size = radius * 2.1 * zoom
	var dir := Vector3(1.0, 0.9, 1.2).normalized()
	_camera.position = center + dir * 10.0
	_camera.look_at(center, Vector3.UP)
