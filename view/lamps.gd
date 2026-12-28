class_name Lamps
extends SubViewport
## The light that fires, windows and crystals throw around them when it is dark. Every lamp is
## a soft spot on one small map of the land, seen from above, and the shaders read that map
## (see lamplight() in shaders/ground.gdshaderinc). So a hundred lamps cost no more than one,
## and by day they cost nothing.

const PIXELS := 8   ## per tile
const MARGIN := 6   ## tiles of forest around the land that the map covers too (as in the shader)

const FIRE := Color(1.0, 0.56, 0.1)
const ICE := Color(0.4, 0.74, 0.92)     # magic tints the night, it does not paint it
const STORM := Color(0.74, 0.44, 0.84)
const RUNES := Color(0.4, 0.58, 0.9)

## The lamp of every tower: [colour, strength, reach, place, flicker].
const TOWERS := {
	"arrow": [FIRE, 1.6, 2.6, Vector2(-0.6, 0.6), 0.6],
	"ranger": [FIRE, 1.6, 2.6, Vector2(0.6, 0.6), 0.6],
	"volley": [FIRE, 1.8, 3.0, Vector2(0.6, 0.6), 0.6],
	"splash": [FIRE, 1.6, 2.6, Vector2(0.6, -0.6), 0.6],
	"bombard": [FIRE, 1.6, 2.6, Vector2(-0.6, -0.6), 0.6],
	"trebuchet": [FIRE, 1.8, 3.0, Vector2(-0.6, 0.6), 0.6],
	"rockfall": [FIRE, 1.8, 3.0, Vector2(0.0, 0.75), 0.6],
	"slow": [ICE, 1.2, 3.0, Vector2.ZERO, 0.0],
	"frost": [ICE, 1.35, 3.6, Vector2.ZERO, 0.0],
	"tremor": [ICE, 1.25, 3.2, Vector2.ZERO, 0.0],
	"storm": [STORM, 1.15, 3.4, Vector2.ZERO, 0.2],
	"tempest": [STORM, 1.25, 4.0, Vector2.ZERO, 0.2],
	"thunder": [STORM, 1.25, 4.0, Vector2.ZERO, 0.5],
	"water": [FIRE, 1.6, 2.6, Vector2(0.6, 0.6), 0.6],
	"steam": [FIRE, 1.9, 2.8, Vector2(0.0, -0.4), 0.8],
	"tide": [ICE, 1.1, 2.8, Vector2.ZERO, 0.0],
}
## The same for the other buildings, in the building's own frame: their lanterns and fires.
const BUILDINGS := {
	SimGrid.Cell.MINER: [FIRE, 1.4, 2.4, Vector2(0.2, 0.5), 0.5],
	SimGrid.Cell.HARVESTER: [FIRE, 1.4, 2.4, Vector2(0.1, 0.46), 0.5],
	SimGrid.Cell.FACTORY: [FIRE, 1.9, 2.8, Vector2(0.7, 0.12), 0.6],
	SimGrid.Cell.SMELTER: [FIRE, 2.6, 4.2, Vector2(1.0, 0.95), 0.8],
	SimGrid.Cell.ARMORY: [RUNES, 1.1, 3.2, Vector2(0.94, 0.92), 0.1],
	SimGrid.Cell.WORKSHOP: [FIRE, 2.0, 3.2, Vector2(0.94, 0.72), 0.7],
	SimGrid.Cell.ACADEMY: [FIRE, 1.9, 3.4, Vector2(1.0, 0.8), 0.3],
	SimGrid.Cell.STOREHOUSE: [FIRE, 1.4, 2.6, Vector2(-0.43, -0.29), 0.4],
	SimGrid.Cell.PUMP: [FIRE, 1.4, 2.6, Vector2(0.54, 0.36), 0.5],
	SimGrid.Cell.PORTAL: [STORM, 2.6, 3.6, Vector2.ZERO, 0.25],
	SimGrid.Cell.TWINSTONE: [STORM, 1.7, 2.4, Vector2(0.12, 0.12), 0.2],
	SimGrid.Cell.TOWN_HALL: [FIRE, 2.0, 4.6, Vector2(0.5, 1.2), 0.2],
}
const BOWL := [FIRE, 2.2, 3.0, Vector2.ZERO, 1.0]  ## the fire bowl at the end of a wall

static var power := 0.0  ## 0 = broad day, all lamps are out; 1 = night (see Lighting)

var _spot := GradientTexture2D.new()
var _add := CanvasItemMaterial.new()
var _flames := {}  ## Sprite2D -> [colour, flicker, phase]
var _glints: Array[Array] = []  ## passing lights: [Sprite2D, colour, start, life]
var _next_glint := 0
const GLINTS := 48


func _init(land: Vector2i) -> void:
	size = (land + Vector2i.ONE * MARGIN * 2) * PIXELS
	disable_3d = true
	use_hdr_2d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	var fall := Gradient.new()  # as light falls on the ground from a lamp a little above it
	fall.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fall.set_color(0, Color.WHITE)
	fall.set_color(1, Color.BLACK)
	for k in [[0.25, 0.9], [0.5, 0.62], [0.75, 0.29]]:
		fall.add_point(k[0], Color(k[1], k[1], k[1]))
	_spot.gradient = fall
	_spot.fill = GradientTexture2D.FILL_RADIAL
	_spot.fill_from = Vector2(0.5, 0.5)
	_spot.fill_to = Vector2(1.0, 0.5)
	_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("lamp_map", get_texture())


## The lamp of a finished building; empty if nothing in it shines.
static func of(cell: int, b: SimBuilding) -> Array:
	if b is SimTower:
		return TOWERS.get(b.type, [])
	return BUILDINGS.get(cell, []) if b != null else []


## Hang a lamp in a building that already stands in its place. It goes when the building goes.
## What comes back turns a flickering one up and down: call it with a share of its strength.
func hang(node: Node3D, spec: Array) -> Callable:
	var at := node.transform * Vector3(spec[3].x, 0, spec[3].y)
	var s := Sprite2D.new()
	s.texture = _spot
	s.material = _add
	s.position = (Vector2(at.x, at.z) + Vector2.ONE * MARGIN) * PIXELS
	s.scale = Vector2.ONE * (spec[2] * 2.0 * PIXELS / _spot.width)
	var color: Color = spec[0] * spec[1]
	s.modulate = color.linear_to_srgb()
	add_child(s)
	if spec[4] > 0.0:
		_flames[s] = [color, spec[4], randf() * TAU]
	node.tree_exiting.connect(func() -> void: _take_down(s))  # a node may have several
	return func(share: float) -> void:
		if _flames.has(s):
			_flames[s][0] = color * share


func _take_down(s: Sprite2D) -> void:
	_flames.erase(s)
	s.queue_free()


## A passing light: the flash of a shot, a blow, a glowing bolt in the air.
func glint(at: Vector3, color: Color, reach: float, life: float) -> void:
	if power <= 0.0:
		return
	if _glints.size() < GLINTS:
		var s := Sprite2D.new()
		s.texture = _spot
		s.material = _add
		add_child(s)
		_glints.append([s, Color.BLACK, 0.0, 0.0])
	var g := _glints[_next_glint % _glints.size()]
	_next_glint = (_next_glint + 1) % GLINTS
	g[0].position = (Vector2(at.x, at.z) + Vector2.ONE * MARGIN) * PIXELS
	g[0].scale = Vector2.ONE * (reach * 2.0 * PIXELS / _spot.width)
	g[1] = color * 2.4
	g[2] = Time.get_ticks_msec() * 0.001
	g[3] = life


func _process(_delta: float) -> void:
	render_target_update_mode = UPDATE_ALWAYS if power > 0.0 else UPDATE_DISABLED
	if power <= 0.0:
		return
	var now := Time.get_ticks_msec() * 0.001
	for g in _glints:
		var left: float = 1.0 - (now - float(g[2])) / maxf(g[3], 0.001)
		g[0].visible = left > 0.0
		if left > 0.0:
			g[0].modulate = (g[1] * left * left).linear_to_srgb()
	for s: Sprite2D in _flames:
		var f: Array = _flames[s]
		var t: float = now + f[2]
		s.modulate = (f[0] * (1.0 + f[1] * (0.12 * sin(t * 9.0) + 0.09 * sin(t * 23.0)))).linear_to_srgb()
