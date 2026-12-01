class_name StaticBatch
extends RefCounted
## Collects many copies of static models (trees, rocks, bushes) and draws them as
## MultiMeshes: one draw call per model part and tint instead of one per object.
## Use add() for every copy, then build() once.

var _groups := {}  # "model|tint" -> {"model": String, "tint": Variant, "xforms": Array[Transform3D]}


## tint: a Color to multiply the model's colours with (like Models.tint), or null.
func add(model: String, xform: Transform3D, tint: Variant = null) -> void:
	var key := "%s|%s" % [model, tint]
	if not _groups.has(key):
		_groups[key] = {"model": model, "tint": tint, "xforms": []}
	_groups[key].xforms.append(xform)


func build(parent: Node3D) -> void:
	for key in _groups:
		var g: Dictionary = _groups[key]
		var template := Models.make(g.model)
		for mi in template.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var local := _relative_xform(m, template)
			var mesh: Mesh = m.mesh
			if g.tint != null:
				mesh = _tinted(mesh, g.tint)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = g.xforms.size()
			for i in g.xforms.size():
				mm.set_instance_transform(i, g.xforms[i] * local)
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			parent.add_child(inst)
		template.free()
	_groups.clear()


## Transform of a node relative to an ancestor, without the nodes being in the tree.
static func _relative_xform(node: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			x = (n as Node3D).transform * x
		n = n.get_parent()
	return x


static var _tint_cache := {}  # "mesh id|tint" -> Mesh


## A copy of the mesh whose materials are multiplied by the tint (shared between batches).
static func _tinted(mesh: Mesh, tint: Color) -> Mesh:
	var key := "%d|%s" % [mesh.get_instance_id(), tint]
	if _tint_cache.has(key):
		return _tint_cache[key]
	var copy := mesh.duplicate() as ArrayMesh
	for i in copy.get_surface_count():
		var src := mesh.surface_get_material(i)
		if src is StandardMaterial3D:
			var base := (src as StandardMaterial3D).albedo_color
			# A green (foliage) tint only recolours the leaves: trunks and stems keep their brown.
			var green_tint := tint.g > tint.r * 1.2 and tint.g > tint.b * 1.2
			var leafy := base.g > base.r * 1.15  # green or mint leaves; brown trunks have more red
			var woody := base.r > base.g * 1.1 and base.g > base.b * 1.1 and base.g > base.r * 0.45
			if green_tint and not leafy and not woody:
				continue  # e.g. red mushrooms keep their colour
			var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.albedo_color = tint
			if green_tint and woody:  # trunks: a bark brown, as dark as the leaves around it
				mat.albedo_color = Color(0.36, 0.23, 0.13) * (tint.g / 0.6)
			copy.surface_set_material(i, mat)
	_tint_cache[key] = copy
	return copy


static func clear_cache() -> void:
	_tint_cache.clear()
