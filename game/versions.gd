class_name Versions
extends RefCounted
## Which version of the game runs, which ones are at hand, and how to change from one to another.
##
## What players download is a shell round a pack with the whole game (shell/boot.gd). Newer packs come
## by themselves (Updater). A new game starts in the newest. A saved game goes on in the newest that has the
## same first two numbers as the one it was made in: fixes and small changes reach it (0.8.2 -> 0.8.5), but
## not a version with new rules (0.9.0). Run from source there is no shell, and this version plays everything.

const TITLE := "res://game/title.tscn"
const GAME := "res://game/main.tscn"
## The first version that writes its number in the saves. The rules had not changed before it, so it
## also goes on with the older ones, which have no number.
const FIRST_NUMBERED := "0.4.0"
const UNNUMBERED_FORMAT := 18
## From this version on, the third number is for changes that saved games can take. Before it, it was not.
const FIRST_PATCHED := "0.8.0"
## Milliseconds that another copy may take to come up. Two seconds is usual, but a slow computer that has
## never run the game before has all the shaders to compile first.
const PATIENCE := 300000

static var _leaving := false  ## another copy of the game is about to take over


static func running() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


static func in_shell() -> bool:
	return ProjectSettings.has_setting("application/config/shell")


## The kind of shell this is, which is the kind of engine: packs are made for one kind.
static func shell() -> String:
	return ProjectSettings.get_setting("application/config/shell", "")


## The fetched versions lie here, as <version>.pck.
static func folder() -> String:
	return "user://versions/%s/" % shell()


## What the game calls itself. Run from source it is a little more than its number.
static func label() -> String:
	return running() + ("" if in_shell() else "+")


## Every version that can start at once, the newest first.
static func at_hand() -> Array[String]:
	var out: Array[String] = [running()]
	if in_shell():
		var inside: String = ProjectSettings.get_setting("application/config/shell_version", running())
		if inside not in out:
			out.append(inside)
		for file in DirAccess.get_files_at(folder()):
			if file.ends_with(".pck") and file.trim_suffix(".pck") not in out:
				out.append(file.trim_suffix(".pck"))
		out.sort_custom(later)
	return out


static func newest() -> String:
	return at_hand()[0]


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


# ------------------------------------------------------------ saved games

## Can a game saved in version `game` go on in version v?
static func takes(v: String, game: String) -> bool:
	return v == game or (not later(game, v) and not later(FIRST_PATCHED, game) \
			and v.get_slice(".", 0) == game.get_slice(".", 0) and v.get_slice(".", 1) == game.get_slice(".", 1))


## The newest of some versions that a game saved in version `game` can go on in; its own if there is none.
static func best_for(game: String, versions: Array) -> String:
	var best := game
	for v: String in versions:
		if takes(v, game) and later(v, best):
			best = v
	return best


## The version a save (from SimSave.list_saves) goes on in; "" if it is older than all of them.
static func of_save(save: Dictionary) -> String:
	if in_shell():
		if save.game != "":
			return best_for(save.game, at_hand())
		if save.version == UNNUMBERED_FORMAT:
			return FIRST_NUMBERED
	return running() if save.ok else ""


## The saves that the running version can go on with, the newest first. A newer one may have come meanwhile.
static func saves_here() -> Array:
	return SimSave.list_saves().filter(func(save: Dictionary) -> bool: 
		return save.ok and (of_save(save) == running() or takes(running(), save.game)))


## The one that LOAD in a game goes back to: the player's own last save of this very game, else what the
## game saved by itself. After a defeat (`last`) simply the last one of this game. {} if there is none.
static func save_to_load(run: String, last := false) -> Dictionary:
	var saves := saves_here()
	var same := saves.filter(func(save: Dictionary) -> bool: return save.run == run)
	var own := same.filter(func(save: Dictionary) -> bool: return not save.auto)
	for some: Array in ([same, saves] if last else [own, same, saves]):
		if not some.is_empty():
			return some[0]
	return {}


## What a save notes about where it was made. Run from source the rules may be any, so nothing.
static func stamp() -> String:
	return running() if in_shell() else ""


# ------------------------------------------------------------ from one version to another

## Goes on with a save in its version (of_save), which must be at hand (Updater.go_on). False if that failed.
static func play(tree: SceneTree, save: Dictionary) -> bool:
	if of_save(save) != running():
		return await _hand_over(tree, of_save(save), ["load=" + save.path])
	GameSession.load_path = save.path
	GameSession.load_on_start = true
	tree.change_scene_to_file(GAME)
	return true


## Starts a new game, in the newest version.
static func new_game(tree: SceneTree, map_seed: int, difficulty: int) -> void:
	if newest() != running() and await _hand_over(tree, newest(), ["seed=%d" % map_seed, "difficulty=%d" % difficulty]):
		return
	GameSession.map_seed = map_seed
	GameSession.difficulty = difficulty
	GameSession.load_on_start = false
	tree.change_scene_to_file(GAME)


## To the title screen, that of the newest version.
static func to_title(tree: SceneTree) -> void:
	if newest() != running() and await _hand_over(tree, newest(), []):
		return
	tree.change_scene_to_file(TITLE)


## Starts another copy of the game, in another version, and quits once that one has something to show.
## False if it never had: then this copy goes on.
static func _hand_over(tree: SceneTree, version: String, orders: Array[String]) -> bool:
	if _leaving:
		return true
	_leaving = true
	var since := Time.get_unix_time_from_system()
	var veil := LoadingScreen.new(version, since)
	tree.root.add_child(veil)
	var was_paused := tree.paused
	var was_quiet := AudioServer.is_bus_mute(0)
	var was_fast := Engine.max_fps
	tree.paused = true
	AudioServer.set_bus_mute(0, true)  # the other copy has music of its own
	for i in 3:
		await tree.process_frame  # until the veil shows
	tree.root.disable_3d = true  # behind it nothing needs drawing: the other copy can use the computer
	Engine.max_fps = 30
	if await comes_up(tree, version, ["parent=1", "since=%.2f" % since] + orders, DisplayServer.get_name() == "headless"):
		tree.quit()
		return true
	push_warning("Version %s did not start" % version)
	_leaving = false
	Engine.max_fps = was_fast
	tree.root.disable_3d = false
	AudioServer.set_bus_mute(0, was_quiet)
	tree.paused = was_paused
	veil.queue_free()
	return false


## Whether a version starts on this very computer. Tried out of sight, before it is ever used.
static func rehearse(tree: SceneTree, version: String) -> bool:
	return await comes_up(tree, version, ["parent=rehearsal"], true)


## Starts another copy of the game in a version, and waits until it has something to show.
static func comes_up(tree: SceneTree, version: String, orders: Array, unseen: bool) -> bool:
	var up := folder() + "up"  # its shell writes it
	DirAccess.remove_absolute(up)
	var args := PackedStringArray(["--headless"] if unseen else [])
	args.append_array(["--", "version=" + version])
	args.append_array(orders)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("updates="):  # tests have a list of their own
			args.append(arg)
	var copy := OS.create_instance(args)
	if copy > 0 and not unseen:
		DisplayServer.enable_for_stealing_focus(copy)  # so that Windows gives it the keyboard
	var since := Time.get_ticks_msec()
	var runs := copy > 0
	while runs:
		await tree.create_timer(0.1).timeout
		runs = OS.is_process_running(copy)  # asked first: a rehearsal is up and gone at once
		if FileAccess.file_exists(up) and FileAccess.get_file_as_string(up) == version:
			return true
		if Time.get_ticks_msec() - since > PATIENCE:
			OS.kill(copy)
			break
	return false


# ------------------------------------------------------------ the folder

## Removes the fetched versions that nothing needs any longer: not the newest, not the one that runs,
## and no save goes on in them.
static func tidy() -> void:
	if not in_shell():
		return
	var keep: Array[String] = [newest(), running()]
	for save in SimSave.list_saves():
		keep.append(of_save(save))
	for file in DirAccess.get_files_at(folder()):
		if to_remove(file, keep, Time.get_unix_time_from_system() - FileAccess.get_modified_time(folder() + file)):
			DirAccess.remove_absolute(folder() + file)


static func to_remove(file: String, keep: Array[String], age: float) -> bool:
	match file.get_extension():
		"pck":
			return file.trim_suffix(".pck") not in keep
		"part":  # half a version; another copy of the game may still be fetching it
			return age > 3600.0
		"bad":   # it did not start: kept as a reminder until there is a newer one
			return later(keep[0], file.trim_suffix(".bad"))
	return false
