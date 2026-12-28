class_name Beast
extends Resource
## One kind of monster, sculpted by tools/beasts/bake.gd: a single mesh whose vertices know which
## joint they hang on. The shader (view/shaders/beast.gdshaderinc) moves the joints, so a walking
## monster costs no more than a standing one and equal monsters are drawn together.

const KINDS := ["crawler", "hound", "shellback", "bat", "tusker", "stalker", "golem", "wraith", "horned", "drake", "brood", "mender",
	"mammoth", "jelly", "beetle", "spider", "zombie", "ogre", "mantis", "worm", "scorpion", "skeleton", "toad", "flaming_skull", "rhino", "harpy", "cerberus",
	"abomination", "raptor", "knight", "demon"]
const SKIN := preload("res://view/shaders/beast.gdshader")
const DYING := preload("res://view/shaders/beast_dying.gdshader")

@export var mesh: ArrayMesh
@export var pivots: PackedVector4Array  ## per joint: where it is, and the joint it hangs on
@export var swings: PackedVector4Array  ## the axis it turns round, and how far
@export var beats: PackedVector4Array   ## when in the stride, how often, how far it bends one way only, and how limp it hangs in death
@export var gait: Vector4               ## the body: how high it bobs, how often in a stride, how far it rolls and nods
@export var death := Vector3(1.25, 0.1, 0.1)  ## how far it rolls over, how high it then lies, how much it sinks together
@export var eyes: PackedVector4Array    ## per pair: the middle and half the height, the way outwards and half the width
@export var grain := Vector3.ONE * 4.6  ## how fine its hide is, across, up and along the body …
@export var relief := 0.02              ## … and how rough
@export var step := 1.0                 ## how far it gets in one stride, in tiles; if it flies: seconds per beat of its wings
@export var height := 1.0
@export var fly := 0.0                  ## how high above the ground it hovers
@export var face: Vector3               ## the middle of its portrait …
@export var face_size := 0.5            ## … how much the portrait shows, in tiles …
@export var face_from := Vector3(0.45, 0.3, 1.0)  ## … and where it is painted from

static var _kinds := {}  ## name -> Beast
var _skins := {}         ## Shader -> ShaderMaterial


static func of(kind: String) -> Beast:
	if not _kinds.has(kind):
		_kinds[kind] = load("res://assets/monsters/%s.res" % kind)
	return _kinds[kind]


## The body, ready to stand in the world.
func body() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = skin(SKIN)
	mi.extra_cull_margin = 0.6  # its limbs reach further than the resting body
	mi.lod_bias = 0.4  # something that small and lively may be drawn with fewer faces
	return mi


func skin(shader: Shader) -> ShaderMaterial:
	if not _skins.has(shader):
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("noise", MeshBake.soft_noise())
		for key in ["pivots", "swings", "beats", "gait", "death", "eyes", "grain", "relief"]:
			mat.set_shader_parameter(key, get(key))
		_skins[shader] = mat
	return _skins[shader]


static func clear_cache() -> void:
	_kinds.clear()
