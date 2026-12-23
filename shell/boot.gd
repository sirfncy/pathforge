extends Node
## The shell of the downloaded game. The game itself is a pack: one lies in here (game.pck), and newer
## ones, and those that older saves were made in, lie in user://versions, where the game has fetched
## them. The shell picks one, lays it in place, starts it, and sees to it that it comes up.
##
## Updates never reach this file: players keep the shell they once downloaded. So it does as little as
## it can, and what the two rely on in each other must not change (docs/DESIGN.md, "Versions").

const OWN := "res://game.pck"
const TITLE := "res://game/title.tscn"
const GAME := "res://game/main.tscn"
const TRIES := 2      ## a fetched version that fails to come up so many times in a row is put aside
const UP_AFTER := 20  ## frames; by then it has something to show, or never will

## What this copy was asked for, as key=value on the command line:
##   version=0.4.0                 this version, not the newest
##   load=user://saves/x.save      go on with a saved game
##   seed=12 difficulty=1          a new game
##   parent=1                      a copy waits behind this one, and takes over again if it fails
##   parent=rehearsal              … and only wants to know whether it comes up
const ORDERS := ["version", "load", "seed", "difficulty", "parent"]

var version := ""     ## the one that runs
var newest := ""      ## the newest there is
var own := ""         ## the one in here
var _order := {}
var _dir := ""
var _frames := 0
var _failed := false
var _held: FileAccess  ## the pack that runs, open: Windows then lets nobody delete it


func _ready() -> void:
	name = "Shell"
	process_mode = PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.get_slice("=", 0) in ORDERS:
			_order[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	# A pack is made for one kind of engine, so each kind has its own folder.
	var engine := Engine.get_version_info()
	var kind := "%d.%d" % [engine.major, engine.minor]
	_dir = "user://versions/%s/" % kind
	DirAccess.make_dir_recursive_absolute(_dir)
	own = ProjectSettings.get_setting("application/config/version")
	if not _lay_in_place():
		_give_up()
		return
	if _order.has("parent") and version != _order.get("version", version):
		get_tree().quit()  # it does not work, and the copy behind this one knows what to do instead
		return
	print("Pathforge ", version)
	ProjectSettings.set_setting("application/config/version", version)
	ProjectSettings.set_setting("application/config/shell_version", own)
	ProjectSettings.set_setting("application/config/shell", kind)
	get_tree().current_scene = null  # so that this node stays when the scene changes
	_start.call_deferred()


## Mounts the version that was asked for, else the newest that works.
func _lay_in_place() -> bool:
	var packs := {}
	for file in DirAccess.get_files_at(_dir):
		if file.ends_with(".pck"):
			packs[file.trim_suffix(".pck")] = _dir + file
	packs[own] = OWN
	var choice := packs.keys()
	choice.sort_custom(later)
	if packs.has(_order.get("version", "")):
		choice.erase(_order.version)
		choice.push_front(_order.version)
	for v: String in choice:
		var tried := _tried(v)
		if v == own or tried < TRIES:
			_write("starting", "%s %d" % [v, tried + 1])
			if ProjectSettings.load_resource_pack(packs[v]):
				version = v
				_held = FileAccess.open(packs[v], FileAccess.READ)
				var left := packs.keys()
				left.sort_custom(later)
				newest = left[0]
				return true
		if v != own:
			DirAccess.rename_absolute(packs[v], _dir + v + ".bad")
			packs.erase(v)
	return false


## How many times in a row a version has been started without coming up.
func _tried(v: String) -> int:
	if not FileAccess.file_exists(_dir + "starting"):
		return 0
	var last := FileAccess.get_file_as_string(_dir + "starting").split(" ")
	return int(last[1]) if last.size() == 2 and last[0] == v else 0


func _start() -> void:
	var scene := TITLE
	if version == _order.get("version", version) and (_order.has("load") or _order.has("seed")):
		var session: GDScript = load("res://game/game_session.gd")
		session.load_on_start = _order.has("load")
		session.load_path = _order.get("load", "")
		session.map_seed = int(_order.get("seed", "0"))
		session.difficulty = int(_order.get("difficulty", "0"))
		scene = GAME
	get_tree().change_scene_to_file(scene)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if _frames < UP_AFTER:
		_frames += 1
		if _frames < UP_AFTER:
			return
		if scene == null or scene.get_child_count() == 0:
			_failed = true
			if _order.has("parent"):
				get_tree().quit()
			elif version == own:
				_give_up()
			else:
				_restart(OS.get_cmdline_user_args())
			return
		DirAccess.remove_absolute(_dir + "starting")
		_write("up", version)
		if _order.get("parent", "") == "rehearsal":
			get_tree().quit()
	elif version != newest and scene != null and scene.scene_file_path == TITLE and _order.has("version"):
		# This older version was only here for a save. The title screen is that of the newest.
		_restart(Array(OS.get_cmdline_user_args()).filter(func(arg: String) -> bool:
			return arg.get_slice("=", 0) not in ORDERS))


func _give_up() -> void:
	set_process(false)
	printerr("The game is damaged.")
	if DisplayServer.get_name() != "headless":
		OS.alert("The game is damaged. Please download it again.", "Pathforge")
	get_tree().quit(1)


func _restart(args: Array) -> void:
	set_process(false)
	var unseen := ["--headless"] if DisplayServer.get_name() == "headless" else []
	OS.set_restart_on_exit(true, PackedStringArray(unseen + ["--"] + args))
	get_tree().quit()


func _exit_tree() -> void:
	if not _failed:  # it came up, or the player was quicker and quit
		DirAccess.remove_absolute(_dir + "starting")


func _write(file: String, text: String) -> void:
	var f := FileAccess.open(_dir + file, FileAccess.WRITE)
	if f != null:
		f.store_string(text)


## Is version a later than b?
static func later(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false
