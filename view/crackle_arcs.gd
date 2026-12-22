class_name CrackleArcs
extends MeshInstance3D
## Pulsing current: every so often a burst of small jagged arcs leaps between a few anchor
## points (the lightning rod's coils and the orb), flickers and fades. Used on top of the
## Thunder Spire. Purely visual; local to its parent.

@export var anchors: Array[Vector3] = []   ## points the arcs jump between (parent space)
@export var color := Color(1.0, 0.6, 1.0)
var period := 0.7                  ## seconds between pulses

var _im := ImmediateMesh.new()
var _mat: StandardMaterial3D
var _t := 0.0
var _next_redraw := 0.0


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true
	_t = randf() * period


func _process(delta: float) -> void:
	if anchors.size() < 2:
		return
	_t += delta
	# Each pulse: bright at once, fading over most of the period.
	var phase := fmod(_t, period) / period
	var strength := pow(1.0 - phase, 2.0)
	_mat.albedo_color = Color(color * (1.0 + 3.0 * strength), 0.25 + 0.75 * strength)
	_next_redraw -= delta
	if _next_redraw > 0.0:
		return
	_next_redraw = 0.06  # re-fork the arcs often, so the current crackles
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for _k in 2 + int(strength * 3.0):
		var from := randi() % anchors.size()
		var a := anchors[from]
		var b := anchors[(from + 1 + randi() % (anchors.size() - 1)) % anchors.size()]  # never the same one
		var prev := a
		for s in range(1, 7):
			var p := a.lerp(b, s / 6.0)
			if s < 6:
				p += Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf_range(-0.06, 0.06))
			var dirv := (p - prev).normalized()
			var side := dirv.cross(Vector3(0.3, 1, 0.2).normalized()).normalized() * 0.012
			var up := dirv.cross(side).normalized() * 0.012
			for w in [side, up]:
				for v in [prev - w, prev + w, p + w, prev - w, p + w, p - w]:
					_im.surface_add_vertex(v)
			prev = p
	_im.surface_end()
