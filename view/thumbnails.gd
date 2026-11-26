class_name Thumbnails
extends Node
## Renderar ikoner för byggmenyn och resurserna genom att fotografera modellerna
## i en egen liten 3D-värld (SubViewport). Klart när signalen `ready_all` skickas;
## innan dess returnerar get_icon() null och gränssnittet visar text i stället.

signal ready_all

const SIZE := 128

var _icons := {}   # nyckel -> Texture2D
var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D


func get_icon(key: String) -> Texture2D:
	return _icons.get(key)


func is_ready() -> bool:
	return not _icons.is_empty()


## grid_view behövs för att bygga byggnadsmodellerna på samma sätt som i spelet.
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
	env.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.3
	_viewport.add_child(sun)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport.add_child(_camera)
	_stage = Node3D.new()
	_viewport.add_child(_stage)

	if DisplayServer.get_name() == "headless":
		ready_all.emit()  # ingen rendering utan grafik
		return

	var jobs := []
	for e in BuildCatalog.ENTRIES:
		jobs.append([e.id, grid_view.make_preview(e.id, 1)])
	jobs.append(["item_mineral", _item("td/detail-crystal-large", Color(0.45, 0.95, 1.0))])
	jobs.append(["item_metal", _item("nature/rock_largeC", Color(0.85, 0.55, 0.35))])
	jobs.append(["item_ammo", _item("td/weapon-ammo-arrow", Color(1, 1, 1))])
	jobs.append(["item_shell", _item("td/weapon-ammo-cannonball", Color(1, 1, 1))])

	for job in jobs:
		var node: Node3D = job[1]
		_stage.add_child(node)
		_frame(node)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _viewport.get_texture().get_image()
		_icons[job[0]] = ImageTexture.create_from_image(img)
		node.queue_free()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ready_all.emit()


func _item(model: String, tint: Color) -> Node3D:
	var n := Models.make(model)
	if tint != Color(1, 1, 1):
		Models.tint(n, tint, 0.3)
	return n


## Placera kameran snett ovanifrån så att modellen fyller bilden.
func _frame(node: Node3D) -> void:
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
	_camera.size = radius * 2.1
	var dir := Vector3(1.0, 0.9, 1.2).normalized()
	_camera.position = center + dir * 10.0
	_camera.look_at(center, Vector3.UP)
