class_name StaticBatch
extends RefCounted
## Collects many copies of a few models (trees, rocks, bushes) and draws them together: one
## draw call per model and patch of the map, and patches out of view cost nothing.
## Use add() for every copy, then build() once.

const PATCH := 12.0  ## tiles along the side of a patch

var _lots := {}  # [patch, model] -> [transforms, tints]


static func patch_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / PATCH), floori(at.z / PATCH))


## tint is multiplied with the model's own colours (see Models.scenery).
func add(model: String, xform: Transform3D, tint: Color) -> void:
	var key := [patch_of(xform.origin), model]
	if not _lots.has(key):
		_lots[key] = [[], []]
	_lots[key][0].append(xform)
	_lots[key][1].append(tint)


func build(parent: Node3D) -> void:
	for key in _lots:
		var lot: Array = _lots[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Models.scenery(key[1])
		mm.instance_count = lot[0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, lot[0][i])
			mm.set_instance_color(i, lot[1][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		parent.add_child(mi)
	_lots.clear()
