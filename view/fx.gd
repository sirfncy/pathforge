class_name Fx
extends Node3D
## Sparks, smoke, dust, rings, flashes, trails, beams and lightning. All of it is two meshes with
## many instances: grains (small things that fly, grow and fade) and ribbons (light along a
## path). The shaders work out from its age where a grain is, so once thrown it costs the
## processor nothing, and a whole battle is drawn in two calls.

enum {SPARK, GLOW, PUFF, RING, POOL, STAR, CHIP, STAIN}  ## as in fx_grain.gdshader
enum {TRAIL, BEAM, BOLT, FORK, JET}                           ## as in fx_ribbon.gdshader

const GRAINS := 3072
const STAINS := 96     ## the first grains: they stay for long and lie under the rest
const RIBBONS := 256
const STEPS := 28      ## pieces in a ribbon
const FOREVER := 1e6

var lamps: Lamps  ## where flashes also light the land after dark; may be null
var now := 1.0    ## its own clock: stands still while the game is paused
var later := 0.0  ## seconds until what is thrown now shows

var _grains := MultiMesh.new()
var _ribbons := MultiMesh.new()
var _bodies: Array[MultiMeshInstance3D] = []
var _until: Array[float] = [0.0, 0.0]  ## when the last grain and the last ribbon are spent
var _next := STAINS
var _next_stain := 0
var _next_ribbon := 0
var _busy: PackedFloat32Array  ## when each ribbon is free again


func _init(land: Vector2i) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_add(_grains, GRAINS, quad, preload("res://view/shaders/fx_grain.gdshader"), land)
	_add(_ribbons, RIBBONS, _strip(), preload("res://view/shaders/fx_ribbon.gdshader"), land)
	_busy.resize(RIBBONS)


func _add(mm: MultiMesh, count: int, mesh: Mesh, shader: Shader, land: Vector2i) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:  # spent from the start
		mm.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3(0, 0.001, 0), Vector3.ZERO, Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(0, 0.001, 0, 0))
	# The transforms are not places, so the engine cannot tell where it all is.
	mm.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(land.x + 20, 20, land.y + 20))
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	var body := MultiMeshInstance3D.new()
	body.multimesh = mm
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.visible = false
	add_child(body)
	_bodies.append(body)


static func _strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		for side: float in [0.0, 1.0]:
			st.set_uv(Vector2(side, i / float(STEPS)))
			st.add_vertex(Vector3(side, i, 0))
	return st.commit()


## Once a frame; pace = game speed, 0 when paused.
func advance(delta: float, pace: float) -> void:
	now += delta * (0.5 + 0.5 * pace if pace > 0.0 else 0.0)
	for i in 2:
		_bodies[i].visible = now < _until[i]
		if _bodies[i].visible:
			(_bodies[i].material_override as ShaderMaterial).set_shader_parameter("now", now)


## Throws one grain. size = first and last; cover = how much it hides what is behind it (0 = pure
## light); extra = stretch of a spark (seconds of its path) or width of a ring (share of it).
func grain(kind: int, at: Vector3, velocity: Vector3, color: Color, life: float, size: Vector2,
		cover := 0.0, fall := 0.0, drag := 0.0, extra := 0.0, heat := 0.0, turn := 0.0) -> void:
	var i := _next
	if kind == STAIN:
		i = _next_stain
		_next_stain = (_next_stain + 1) % STAINS
	else:
		_next += 1
		if _next == GRAINS:
			_next = STAINS
	_grains.set_instance_transform(i, Transform3D(velocity, Vector3(now + later, life, kind), Vector3(size.x, size.y, fall), at))
	_grains.set_instance_color(i, Color(color.r, color.g, color.b, cover))
	_grains.set_instance_custom_data(i, Color(drag, heat, turn, extra))
	_until[0] = maxf(_until[0], now + later + life)


## Sparks thrown out from a point, most of them along `aim`.
func sparks(at: Vector3, color: Color, count: int, speed: float, aim := Vector3.UP, cover := 0.35, size := 0.022, life := 0.4) -> void:
	for i in count:
		var v := (any_way() + aim * 0.8) * speed * randf_range(0.35, 1.0)
		grain(SPARK, at, v, color, life * randf_range(0.6, 1.2), Vector2(size, size * 0.5) * randf_range(0.7, 1.3), cover, 7.0, 1.2, 0.03)


## Dust or smoke rolling out over the ground in a ring and rising a little.
func dust(at: Vector3, color: Color, count: int, reach: float, size := 0.3, cover := 0.5, heat := 0.0, life := 0.8) -> void:
	var turn := randf() * TAU
	for i in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (i + randf() * 0.7) / count)
		var v := way * reach * randf_range(2.0, 3.4) + Vector3(0, randf_range(0.3, 1.0), 0)
		var big := size * randf_range(0.8, 1.3)
		grain(PUFF, at + way * 0.08, v, color, life * randf_range(0.75, 1.25), Vector2(big * 0.45, big * 1.25), cover, -0.25, 3.4, 0.0, heat)


## Splinters of stone, wood or ice that hop up and fall down.
func chips(at: Vector3, color: Color, count: int, speed: float, size := 0.06) -> void:
	for i in count:
		var v := (any_way() * Vector3(0.8, 0.0, 0.8) + Vector3(0, randf_range(0.7, 1.3), 0)) * speed * randf_range(0.6, 1.1)
		var s := size * randf_range(0.6, 1.3)
		var shade := randf_range(0.75, 1.2)
		grain(CHIP, at, v, color * shade, randf_range(0.5, 0.8), Vector2(s, s * 0.4), 1.0, 11.0, 0.4, 0.0, 0.0, randf_range(-9.0, 9.0))


## A burst of light: a ball, its shine on the ground, and after dark on everything round it.
func flash(at: Vector3, color: Color, size: float, life := 0.18) -> void:
	grain(GLOW, at, Vector3.ZERO, color * 1.7, life, Vector2(size * 0.3, size * 0.7), 0.1)
	var low := 1.3 - at.y * 0.55  # high up its light does not reach the ground
	if low > 0.0:
		grain(POOL, Vector3(at.x, 0, at.z), Vector3.ZERO, color * 0.5 * minf(low, 1.0), life * 2.2, Vector2(size * 0.9, size * 1.4))
	if lamps != null:
		lamps.glint(at, color, size * 2.4, life * 2.2)


## A ring that runs out over the ground; width = share of it.
func ring(at: Vector3, color: Color, radius: float, life: float, width := 0.22, cover := 0.3) -> void:
	grain(RING, Vector3(at.x, 0, at.z), Vector3.ZERO, color, life, Vector2(radius * 0.15, radius), cover, 0.0, 0.0, width)


func star(at: Vector3, color: Color, size: float, life := 0.12) -> void:
	grain(STAR, at, Vector3.ZERO, color * 4.0, life, Vector2(size, size * 0.8), 0.15)


## A direction, any one.
static func any_way() -> Vector3:
	var y := randf_range(-1.0, 1.0)
	return (Vector3.RIGHT * sqrt(1.0 - y * y)).rotated(Vector3.UP, randf() * TAU) + Vector3(0, y, 0)


# --- Ribbons ------------------------------------------------------------------------------

## Takes a ribbon for the trail of a shot. Keep it up to date with set_trail(), then let_go().
func take_trail() -> int:
	return _take(FOREVER)


func _take(until: float) -> int:
	for k in RIBBONS:
		var i := (_next_ribbon + k) % RIBBONS
		if _busy[i] <= now:
			_next_ribbon = (i + 1) % RIBBONS
			_busy[i] = until
			return i
	return 0  # all taken: one more trail would not be seen anyway


## The part of the path from a to b (arching up between them) that the trail covers now.
func set_trail(i: int, a: Vector3, b: Vector3, tail: float, head: float, arch: float, width: float, color: Color, cover: float) -> void:
	_ribbons.set_instance_transform(i, Transform3D(a, b, Vector3(tail, head, arch), Vector3(width, 0, 0)))
	_ribbons.set_instance_color(i, Color(color.r, color.g, color.b, cover))
	_ribbons.set_instance_custom_data(i, Color(now, FOREVER, TRAIL, 0))
	_until[1] = maxf(_until[1], now + 0.1)


## Water that pours from a to b, on a ribbon got with take_trail(): the part of its way it covers now.
func set_jet(i: int, a: Vector3, b: Vector3, tail: float, head: float, arch: float, width: float, color: Color) -> void:
	_ribbons.set_instance_transform(i, Transform3D(a, b, Vector3(tail, head, arch), Vector3(width, 0, i * 0.37)))
	_ribbons.set_instance_color(i, Color(color.r, color.g, color.b, 0.9))
	_ribbons.set_instance_custom_data(i, Color(now, FOREVER, JET, 0))
	_until[1] = maxf(_until[1], now + 0.1)


## The jet has run out: its ribbon is free again.
func end_jet(i: int) -> void:
	_ribbons.set_instance_custom_data(i, Color(0, 0.001, JET, 0))
	_busy[i] = now


## The shot is gone; its trail catches up and fades.
func let_go(i: int, life := 0.22) -> void:
	_ribbons.set_instance_custom_data(i, Color(now, life, TRAIL, 0))
	_busy[i] = now + life
	_until[1] = maxf(_until[1], now + life)


func beam(a: Vector3, b: Vector3, color: Color, width: float, life: float, cover := 0.4) -> void:
	_ribbon(BEAM, a, b, Vector3.ZERO, width, 0.0, randf() * 50.0, color, life, cover)


## Lightning with a few forks.
func bolt(a: Vector3, b: Vector3, color: Color, width: float, life: float, forks := 3, cover := 0.35) -> void:
	var own := randf() * 50.0
	var jag := clampf(a.distance_to(b) * 0.1, 0.05, 0.4)
	_ribbon(BOLT, a, b, Vector3.ZERO, width, jag, own, color, life, cover)
	for k in forks:
		var leaves := (k + randf_range(0.4, 1.0)) / (forks + 0.6)
		_ribbon(FORK, a, b, Vector3(leaves, 1.0 if k % 2 == 0 else -1.0, randf_range(0.4, 0.9) * minf(jag * 5.0, 1.2)), width * 0.6, jag, own, color, life, cover)


func _ribbon(kind: int, a: Vector3, b: Vector3, z: Vector3, width: float, jag: float, own: float, color: Color, life: float, cover: float) -> void:
	var i := _take(now + later + life)
	_ribbons.set_instance_transform(i, Transform3D(a, b, z, Vector3(width, jag, own)))
	_ribbons.set_instance_color(i, Color(color.r, color.g, color.b, cover))
	_ribbons.set_instance_custom_data(i, Color(now + later, life, kind, 0))
	_until[1] = maxf(_until[1], now + later + life)
