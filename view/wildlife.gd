class_name Wildlife
extends Node3D
## Life that takes no part in the game: crows that cross the land in small flocks and butterflies
## over the meadow by day, fireflies along shores and woods by night. The shaders move them all;
## nothing here runs while the game is played.

const FLOCKS := [6, 4]     ## crows in each
const BUTTERFLIES := 26
const FIREFLIES := 190
const WINGS := [Color(0.72, 0.66, 0.5), Color(0.62, 0.36, 0.13), Color(0.42, 0.4, 0.55)]
enum {CROW, BUTTERFLY}     ## as in wings.gdshader


func _init(g: SimGrid) -> void:
	add_to_group("fine_detail")  # hidden in low quality
	var land := Vector2(g.width, g.height)
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var wings := _add(_wings(), preload("res://view/shaders/wings.gdshader"), land)
	wings.instance_count = FLOCKS[0] + FLOCKS[1] + BUTTERFLIES
	var n := 0
	for flock in FLOCKS.size():
		for i: int in FLOCKS[flock]:
			# In a loose wedge: how far behind the first one, and how far to its side.
			var back := i * 0.42 + rng.randf() * 0.5
			var side := (0.55 * ceilf(i / 2.0) + rng.randf() * 0.4) * (1.0 if i % 2 == 0 else -1.0)
			_place(wings, n, Vector3(side, CROW, back), Vector3(flock, rng.randf(), rng.randf_range(0.2, 0.25)), land * 0.5, Color(0.035, 0.037, 0.045))
			n += 1
	for i in BUTTERFLIES:
		var at := _somewhere(g, rng, func(c: SimGrid.Cell) -> bool: return c == SimGrid.Cell.EMPTY)
		_place(wings, n, Vector3(0, BUTTERFLY, 0), Vector3(i, rng.randf(), rng.randf_range(0.055, 0.075)), at, WINGS[i % WINGS.size()])
		n += 1
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var lights := _add(quad, preload("res://view/shaders/fireflies.gdshader"), land)
	lights.instance_count = FIREFLIES
	for i in FIREFLIES:
		var at := _somewhere(g, rng, func(c: SimGrid.Cell) -> bool: return c == SimGrid.Cell.WATER or c == SimGrid.Cell.ROCK) if i % 3 == 0 \
			else Vector2(rng.randf_range(-5, land.x + 5), rng.randf_range(-5, land.y + 5))
		_place(lights, i, Vector3.ZERO, Vector3(i, rng.randf(), rng.randf_range(0.1, 0.17)), at + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5)), Color.WHITE)


func _add(mesh: Mesh, shader: Shader, land: Vector2) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-8, 0, -8), Vector3(land.x + 16, 7, land.y + 16))  # the transforms are not places
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


static func _place(mm: MultiMesh, i: int, a: Vector3, b: Vector3, at: Vector2, color: Color) -> void:
	mm.set_instance_transform(i, Transform3D(a, b, Vector3(0, 0, 1), Vector3(at.x, 0, at.y)))
	mm.set_instance_color(i, color)


## The middle of some tile that will do.
static func _somewhere(g: SimGrid, rng: RandomNumberGenerator, will_do: Callable) -> Vector2:
	for attempt in 60:
		var c := Vector2i(rng.randi() % g.width, rng.randi() % g.height)
		if will_do.call(g.get_cell(c)):
			return Vector2(c) + Vector2(0.5, 0.5)
	return Vector2(-3, rng.randf() * g.height)


## A bird from above, its nose toward -Z, one unit from the body to the tip of a wing.
static func _wings() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const WING := [Vector2(0, -0.2), Vector2(0.45, -0.3), Vector2(0.78, -0.16), Vector2(1.0, 0.12), Vector2(0.86, 0.1), Vector2(0.8, 0.22), Vector2(0.66, 0.13), Vector2(0.4, 0.2), Vector2(0, 0.16)]
	const BODY := [Vector2(0, -0.46), Vector2(0.1, -0.28), Vector2(0.11, 0.08), Vector2(0.05, 0.28), Vector2(0.17, 0.62), Vector2(-0.17, 0.62), Vector2(-0.05, 0.28), Vector2(-0.11, 0.08), Vector2(-0.1, -0.28)]
	for side: float in [-1.0, 1.0]:
		for i in range(1, WING.size() - 1):
			for p: Vector2 in [Vector2(0, 0), WING[i], WING[i + 1]]:
				st.set_color(Color(1, 1, 1))
				st.add_vertex(Vector3(p.x * side, 0, p.y))
	for i in BODY.size():
		for p: Vector2 in [Vector2(0, 0), BODY[i], BODY[(i + 1) % BODY.size()]]:
			st.set_color(Color(0.6, 0.6, 0.6))
			st.add_vertex(Vector3(p.x, 0.03, p.y))
	return st.commit()
