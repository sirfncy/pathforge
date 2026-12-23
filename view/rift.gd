class_name Rift
extends RefCounted
## A rift that monsters climb out of: the first gapes from the start, the second opens bit by bit
## (see SimWorld.second_gate). It glows up while something is on its way, and before a boss the fire
## rises in it, the ground trembles and stones hop on its brink. Its stones are made by
## Buildings.rift(), the hole itself is drawn by ground.gdshader.

const MID := Vector2(-2.2, 0.0)   ## its middle, from the middle of the tile the monsters start on …
const HALF := Vector2(2.45, 1.05) ## … and how far it reaches from there, along their path and across
const DEEP := 2.9                 ## as far back from that tile it is before they are seen, in tiles
const FOOTHOLD := 0.55            ## as far back they are out of it and walk on the ground
const WARNING := 7.0              ## seconds before a boss arrives when the ground begins to tremble
const SUNK := 2.4                 ## as far down its stones are while the ground is whole
const FIRE := Color(1.0, 0.36, 0.08)
const GLOW := [Color(1.0, 0.3, 0.03), 2.4, 4.6, Vector2(-2.0, 0), 0.5]  ## its lamp (see Lamps)

signal shaken(strength: float)  ## a blow in the ground: far below at first, then a boss gets out

var fx: Fx
var tremor := 0.0  ## how much the ground trembles, 0..1
var start := Vector2.ZERO    ## the middle of the tile the monsters start on …
var way := Vector2.RIGHT     ## … and which way they go from there

var _open := 1.0               ## 0 = the ground is whole, 1 = they climb out of it
var _opens_to := 1.0
var _heat := 0.0
var _asked := 0.0              ## how hot it should be, by what is on its way
var _boss := false             ## a boss is on its way
var _warned := false           ## and has been felt: only once
var _lands: Array[ShaderMaterial]  ## the ground, and the grass on it
var _knob: String              ## what its heat is called in the ground's shader
var _lamp: Callable            ## sets the strength of its lamp
var _stones: Node3D


## open = how far it is open already.
func _init(gate: Vector2i, to: Vector2, lands: Array[ShaderMaterial], knob: String, lamp: Callable, stones: Node3D, open: float) -> void:
	start = Vector2(gate) + Vector2(0.5, 0.5)
	way = to
	_lands = lands
	_knob = knob
	_lamp = lamp
	_stones = stones
	_open = open
	_opens_to = open
	_lands[0].set_shader_parameter(_knob, 0.0)
	_show()


## The ground gives way a little more: a blow, dust and stones. Called every tick.
func gape(to: float) -> void:
	if to <= _opens_to:
		return
	_opens_to = to
	tremor = 1.0 if to >= 1.0 else 0.6
	shaken.emit(1.0 if to >= 1.0 else 0.4)
	for i in 10:
		fx.dust(_somewhere(randf_range(0.1, 1.1) * to), CombatView.DUST, 3, 0.5, 0.5, 0.45, 0.0, 1.6)
	fx.chips(_somewhere(0.1), Color(0.12, 0.105, 0.1), 16, 3.2, 0.11)


## As if it had been this far open for long.
func settle() -> void:
	_open = _opens_to
	tremor = 0.0
	_show()


## Something is on its way: seconds until it arrives (less than 0: ago). Called every frame.
func stir(seconds: float, boss: bool) -> void:
	if boss:
		_boss = true
		if not _warned and seconds > 1.0:
			_warned = true
			tremor = 0.5
			shaken.emit(0.4)
		_asked = maxf(_asked, smoothstep(WARNING, 1.5, seconds) * smoothstep(-3.0, -0.5, seconds))
	else:
		_asked = maxf(_asked, 0.22)


## How far below the ground a monster is that is so far back from its first tile, and how steeply
## it climbs there. high = its height.
static func climb(back: float, high: float) -> Vector2:
	var depth := high + 0.35
	var t := inverse_lerp(FOOTHOLD, DEEP, back)
	if t <= 0.0:
		return Vector2.ZERO
	return Vector2(-depth * smoothstep(0.0, 1.0, t), atan(6.0 * minf(t, 1.0) * maxf(1.0 - t, 0.0) * depth / (DEEP - FOOTHOLD)))


## One that is heavy gets over the brink: dust, stones and a blow that is felt far off.
func break_out(at: Vector3, boss: bool) -> void:
	if not boss:
		fx.sparks(at, FIRE * 3.0, 5, 1.6, Vector3.UP * 1.2, 0.3, 0.02, 0.7)
		return
	fx.ring(at, Color(0.5, 0.4, 0.3), 3.4, 0.7, 0.3, 0.45)
	fx.dust(at, CombatView.DUST, 16, 1.5, 0.55, 0.55, 0.0, 1.5)
	fx.chips(at + Vector3(0, 0.1, 0), Color(0.12, 0.105, 0.1), 22, 4.2, 0.13)
	fx.sparks(at, FIRE * 3.4, 40, 4.6, Vector3.UP * 1.4, 0.3, 0.03, 1.1)
	fx.flash(at + Vector3(0, 0.3, 0), FIRE * 0.55, 1.9, 0.4)
	tremor = 1.0
	shaken.emit(1.0)


func draw(dt: float) -> void:
	if dt <= 0.0:
		_asked = 0.0
		return
	_warned = _warned and _boss
	_boss = false
	if _open != _opens_to:
		_open = move_toward(_open, _opens_to, dt * 0.06)
		_asked = maxf(_asked, 0.6)
		tremor = maxf(tremor, 0.25)
		_show()
	var was := _heat
	_heat = move_toward(_heat, _asked, dt * (0.35 if _asked > _heat else 0.2))
	tremor = move_toward(tremor, maxf(_asked - 0.3, 0.0) * 0.45, dt * 0.7)
	_asked = 0.0
	if _heat != was:
		_lands[0].set_shader_parameter(_knob, _heat)
		_lamp.call(_open * (1.0 + 1.1 * _heat))
	if _heat <= 0.0:
		return
	if randf() < dt * _heat * 26.0:  # embers fly high
		fx.sparks(_somewhere(0.8 * _open), FIRE * 3.0, 2, 1.0 + 1.8 * _heat, Vector3.UP * 2.0, 0.3, 0.018, 1.2)
	if tremor > 0.05:
		if randf() < dt * tremor * 40.0:  # stones hop on the brink …
			fx.chips(_somewhere(1.12), Color(0.12, 0.105, 0.1), 1, 1.0 + 1.6 * tremor, 0.075)
		if randf() < dt * tremor * 9.0:  # … and dust trickles down
			fx.dust(_somewhere(1.05), CombatView.DUST, 2, 0.12, 0.3, 0.3, 0.0, 1.2)


## Its claws and stones rise out of the ground as it opens. (The first one always gapes.)
func _show() -> void:
	_stones.position.y = -SUNK * (1.0 - _open)
	_lamp.call(_open * (1.0 + 1.1 * _heat))
	if way != Vector2.RIGHT:
		for land in _lands:
			land.set_shader_parameter("second_rift", Vector2(start.x, _open))


## A place in the rift, or round it if reach is above 1.
func _somewhere(reach: float) -> Vector3:
	var a := randf() * TAU
	var far := reach if reach > 1.0 else reach * sqrt(randf())
	var at := start + way * (MID.x + cos(a) * HALF.x * far) + way.orthogonal() * sin(a) * HALF.y * far
	return Vector3(at.x, 0.05, at.y)
