class_name TwinRig
extends RefCounted
## Opens the whirl in a Twinstone, and lights the signs round it, while it has a twin that is ready.
## It turns inward where goods go in, and outward where they come out; faster while some are in it.

const OPENS := 0.6  ## seconds
const PACE := 0.2   ## turns a second that the whirl makes by itself (whirl.gdshader)

var _model: Node3D
var _whirl: MeshInstance3D
var _signs: Node3D
var _lamp: Callable
var _fx: Fx
var _wide := 0.0
var _turned := 0.0
var _flare := 0.0  ## it shines up as something passes through
var _went_in := false
var _came_out := false


## lamp turns its light up and down (Lamps.hang); there is none while it is built.
func _init(model: Node3D, open: bool, fx: Fx, lamp := Callable()) -> void:
	_model = model
	_whirl = model.get_node("whirl")
	_signs = model.get_node("signs")
	_lamp = lamp
	_fx = fx
	_wide = 1.0 if open else 0.0
	_pose()


func is_gone() -> bool:
	return not is_instance_valid(_model)


## outward = goods come out here; dt = game time since the last frame.
func run(s: SimTwinstone, open: bool, outward: bool, dt: float) -> void:
	if open != (_wide >= 1.0):
		var was := _wide
		_wide = move_toward(_wide, 1.0 if open else 0.0, dt / OPENS)
		if was == 0.0 and _fx != null:
			var at := _model.global_transform * Buildings.TWIN_EYE
			_fx.flash(at, ItemView.AETHER * 0.5, 0.7, 0.3)
			_fx.sparks(at, ItemView.AETHER * 2.2, 9, 1.3, Vector3(0.6, 0.9, 0.6), 0.3, 0.017, 0.6)
		_pose()
	if _wide <= 0.0:
		return
	var busy := s.coming != SimBuilding.Item.NONE and s.risen < SimTwinstone.SINK or s.going != SimBuilding.Item.NONE and s.sunk < SimTwinstone.SINK
	if outward:
		_turned -= dt * (2.0 * PACE + (0.9 if busy else 0.0))
	elif busy:
		_turned += dt * 0.9
	if outward or busy:
		_whirl.set_instance_shader_parameter("turned", _turned)
	var going := s.going != SimBuilding.Item.NONE
	var coming := s.coming != SimBuilding.Item.NONE
	if (_went_in and not going) or (coming and not _came_out):
		_flare = 1.0
		if _fx != null:
			_glitter(coming and not _came_out)
	_went_in = going
	_came_out = coming
	if _flare > 0.0:
		_flare = maxf(_flare - dt / 0.35, 0.0)
		_whirl.set_instance_shader_parameter("charge", _flare * _flare)


func _pose() -> void:
	_whirl.set_instance_shader_parameter("wide", smoothstep(0.0, 1.0, _wide))
	_whirl.visible = _wide > 0.0
	_signs.visible = _wide > 0.35
	if _lamp.is_valid():
		_lamp.call(_wide)


## Two or three motes as something goes in or comes out.
func _glitter(outward: bool) -> void:
	var at := _model.global_transform * Buildings.TWIN_EYE
	for i in 2:
		var way := (Vector3.RIGHT.rotated(Vector3.UP, PI / 4.0) * cos(i * PI + _turned) + Vector3(0, 0.85, 0) * sin(i * PI + _turned)) * 0.16
		_fx.grain(Fx.SPARK, at + (way * 0.4 if outward else way * 1.5), (way if outward else -way) * 3.6, ItemView.AETHER * 1.7, 0.36, Vector2(0.014, 0.005), 0.2, 0.0, 0.6, 0.05)
