class_name PortalRig
extends RefCounted
## Closes and opens the model of the Portal (Buildings.portal). As it closes the whirl drains away,
## the crystals go out one after the other and settle, and the stones sink until only their tops
## are left round a bare floor. It opens the other way round. The crystals and the arms in the
## floor show how much energy it has.

const CLOSING := 2.2  ## seconds
const OPENING := 2.4
const DUST := Color(0.5, 0.42, 0.32)
const LIGHT := ItemView.AETHER

var cell: Vector2i
var _fx: Fx
var _model: Node3D
var _lamp: Callable
var _whirl: MeshInstance3D
var _stones: Array[Node3D] = []
var _hangers: Array[Node3D] = []  ## what the crystals hang in, over the stones
var _stand: Array[Vector3] = []   ## where the stones stand when it is open …
var _hang: Array[Vector3] = []    ## … and where the crystals hang
var _shut := 1.0    ## 0 = open, 1 = closed
var _charge := 0.0  ## 1 = it has all the energy it takes
var _turned := 0.0


## lamp turns its light up and down (Lamps.hang); there is none while it is built.
func _init(p: SimPortal, model: Node3D, fx: Fx, lamp := Callable()) -> void:
	cell = p.cell
	_fx = fx
	_model = model
	_lamp = lamp
	_whirl = model.get_node("whirl")
	for i in Buildings.PORTAL_STONES.size():
		_stones.append(model.get_node("stone%d" % i))
		_hangers.append(_stones[i].get_node("hanger"))
		_stand.append(_stones[i].position)
		_hang.append(_hangers[i].position)
	settle(p)


## At once as it is to be, without the movement: a new model, a game that is loaded, a picture.
func settle(p: SimPortal) -> void:
	_shut = 0.0 if p.open else 1.0
	_charge = _charge_of(p)
	_pose(p.open)


static func _charge_of(p: SimPortal) -> float:
	return 1.0 if p.open else p.energy / float(SimPortal.ENERGY_MAX)


## dt = game time since the last frame.
func run(p: SimPortal, dt: float) -> void:
	if not is_instance_valid(_model):
		return
	var charge := _charge_of(p)
	var was := _shut
	_shut = move_toward(_shut, 0.0 if p.open else 1.0, dt / (OPENING if p.open else CLOSING))
	if _shut == was and charge == _charge:
		return
	_charge = charge
	if _shut != was:
		_turned += dt * 1.4
		_burst(was)
	_pose(p.open)


func _pose(open: bool) -> void:
	var wide := 1.0 - smoothstep(0.14, 0.44, _shut)
	_whirl.set_instance_shader_parameter("wide", wide)
	_whirl.set_instance_shader_parameter("turned", _turned)
	_whirl.set_instance_shader_parameter("charge", _charge)
	if _lamp.is_valid():
		_lamp.call(0.12 * _charge + 0.88 * wide)
	for i in _stones.size():
		var lit := _charge * _stones.size() >= i + 1.0 or (not open and _shut < 0.16 + 0.07 * i)
		var tall: float = Buildings.PORTAL_STONES[i]
		var down := smoothstep(0.44 + 0.03 * i, 0.91 + 0.03 * i, _shut)
		var shake := sin(_shut * 160.0 + i * 2.0) * 0.007 * sin(down * PI)
		_stones[i].position = _stand[i] - _stones[i].basis.y * (tall * 0.62 * down) + _stones[i].basis.x * shake
		_hangers[i].position = _hang[i] - Vector3(0, 0.125, 0) * smoothstep(0.2 + 0.05 * i, 0.42 + 0.05 * i, _shut)
		(_hangers[i].get_node("crystal/lit") as Node3D).visible = lit
		if _stones[i].has_node("lit"):
			(_stones[i].get_node("lit") as Node3D).visible = lit and _shut < 0.7


## What flies when it closes or opens, each at its moment.
func _burst(was: float) -> void:
	var at := _model.global_position
	var closing := _shut > was
	if (was - 0.42) * (_shut - 0.42) <= 0.0:  # the whirl is gone, or begins
		_fx.flash(at + Vector3(0, 0.15, 0), LIGHT * (0.35 if closing else 0.5), 0.6 if closing else 1.0, 0.22)
		if not closing:
			_fx.ring(at, LIGHT * 0.9, 1.1, 0.7, 0.2, 0.1)
			_fx.sparks(at + Vector3(0, 0.1, 0), LIGHT * 2.2, 16, 1.9, Vector3.UP * 1.5, 0.3, 0.02, 0.8)
	var ground := closing and (was - 0.5) * (_shut - 0.5) <= 0.0 or not closing and was == 1.0  # the stones begin to move …
	var rest := closing and _shut == 1.0  # … and stand still again
	if ground or rest:
		for s in _stand:
			var foot := _model.global_transform * Vector3(s.x, 0.06, s.z)
			_fx.dust(foot, DUST, 5 if rest else 3, 0.3 if rest else 0.2, 0.17, 0.4)
			_fx.chips(foot, Color(0.36, 0.34, 0.37), 3 if rest else 2, 1.0, 0.035)
