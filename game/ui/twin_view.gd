class_name TwinView
extends VBoxContainer
## The place where a Twinstone stands as it looks just now, and under that what its goods go to
## there, or where they come from: so the player sees which of them it is.

signal pressed

const SPAN := 5.4          ## tiles from the top of the picture to its bottom
const EVERY := 1.0 / 15.0  ## seconds from one picture to the next: each takes as long as a fifth of a frame

var stone := SimTwinstone.NOWHERE  ## the one it shows

var _world: SimWorld
var _hud: GameHud
var _port := SubViewport.new()
var _eye := Camera3D.new()
var _frame: Button
var _ends := Ui.row(12, true)
var _ends_for := []
var _wait := 0.0


## side = the size of the picture with its frame; a click on it is only worth something if it leads there.
func _init(world: SimWorld, hud: GameHud, side: Vector2, leads_there := false) -> void:
	_world = world
	_hud = hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.size = SPAN
	_port.add_child(_eye)
	add_child(_port)
	_frame = Ui.button(side, "tile" if leads_there else "slot")
	_frame.pressed.connect(func(): pressed.emit())
	if not leads_there:
		_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = _port.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	Ui.fill(_frame, picture, 4)
	add_child(_frame)
	_ends.custom_minimum_size.y = 26 if leads_there else 0
	add_child(_ends)


## Looks at that stone; NOWHERE = an empty frame.
func show_stone(cell: Vector2i) -> void:
	stone = cell
	_frame.get_child(0).visible = cell != SimTwinstone.NOWHERE
	_wait = 0.0
	_look()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		_wait = maxf(_wait + EVERY, 0.0)
		_look()


func _look() -> void:
	var s := _world.buildings.get(stone) as SimTwinstone
	if not is_inside_tree() or s == null:
		_name_ends([])
		return
	var main := get_tree().root
	var game := main.get_camera_3d()
	if game == null:
		return
	var sharp := Vector2i((_frame.custom_minimum_size - Vector2(8, 8)) * main.get_final_transform().get_scale())
	if _port.size != sharp:
		_port.size = sharp
	_port.msaa_3d = main.msaa_3d  # as the game itself, so that nothing has to be prepared for it
	_port.screen_space_aa = main.screen_space_aa
	_port.mesh_lod_threshold = main.mesh_lod_threshold
	_eye.global_transform = Transform3D(game.global_basis, GridView.cell_to_world(stone) + Vector3(0, 0.4, 0) + game.global_basis.z * CameraRig.DISTANCE)
	CameraRig.fit(_eye)
	_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var asked := [stone, s.twin, _world.gives_out(s), _world.buildings.size(), _world.bridges.size(), _hud.has_icons()]
	if asked != _ends_for:
		_ends_for = asked
		var twin := _world.buildings.get(s.twin) as SimTwinstone
		_name_ends(s.ends(_world, _world.gives_out(s) or twin == null or not _world.gives_out(twin)))


## One kind: its picture, name and how many. Several: pictures and numbers.
func _name_ends(ends: Array[SimBuilding]) -> void:
	for part in _ends.get_children():
		part.free()
	var count := {}
	for b in ends:
		var id := BuildCatalog.id_for(_world, b.cell)
		count[id] = count.get(id, 0) + 1
	var ids := count.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b])
	for id: String in ids.slice(0, 5):
		var part := Ui.row(5)
		part.add_child(_hud.icon_rect(id, 26))
		var words: String = BuildCatalog.info(id).name if ids.size() == 1 else ""
		if count[id] > 1:
			words += " ×%d" % count[id]
		part.add_child(Ui.text(words.strip_edges(), UiTheme.TEXT))
		_ends.add_child(part)
