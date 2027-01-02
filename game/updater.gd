class_name Updater
extends Node
## Fetches versions of the game while you do something else: the newest by itself, and an older one
## when a save needs it. What there is to fetch stands in versions.json on the web page, which
## tools/release.sh writes:
##   {"0.4.0": {"4.7": {"url": …, "size": …, "sha256": …}, "notes": ["What is new.", …]}}
## (the version, and the kind of shell its pack is made for; Mac and Windows share it). It lives beside
## the scenes, so a download goes on when a game starts. How far it has come: UpdateCorner on the
## title screen.

signal changed

enum State {
	NOTHING,
	FETCHING,
	READY,      ## `version` has come
	FAILED,     ## it has not, or it did not start (only told when the player asked for it)
	NEW_SHELL,  ## there is a newer version, but it needs the whole game downloaded anew
}

const LIST := "https://sirfncy.github.io/pathforge/versions.json"
const PAGE := "https://sirfncy.github.io/pathforge/"
const ASK_AGAIN := 600.0  ## seconds between two looks for a newer version
const TRIES := 3          ## a download that breaks off is begun again
const PATIENCE := 30.0    ## seconds without a single byte

var state := State.NOTHING
var version := ""         ## which one the state is about
var share := 0.0          ## how much of it has come
var trouble := ""         ## why it FAILED
var _list := {}
var _asked := -INF
var _busy := {}           ## the versions being fetched -> whether the player asked for it
var _wish := ""           ## the save the player chose last


## The one and only, made the first time it is asked for.
static func of(tree: SceneTree) -> Updater:
	var updater := tree.root.get_node_or_null("Updater") as Updater
	if updater == null:
		updater = Updater.new()
		updater.name = "Updater"
		tree.root.add_child.call_deferred(updater)  # the root is busy with the scene that asks
	return updater


## Is there a newer version? Then it is fetched. The title screen asks every time it opens.
func look() -> void:
	if not is_node_ready():
		await ready
	var now := Time.get_ticks_msec() / 1000.0
	if not Versions.in_shell() or not _busy.is_empty() or now - _asked < ASK_AGAIN \
			or "parent=rehearsal" in OS.get_cmdline_user_args():
		return
	if not await _read_list():
		return
	_asked = now
	var there := newest_in(_list, Versions.shell())
	if Versions.later(there.fits, Versions.newest()):
		if not FileAccess.file_exists(Versions.folder() + there.fits + ".bad"):  # it was tried, in vain
			_fetch(there.fits, false)
	elif Versions.later(there.any, Versions.newest()):
		_tell(State.NEW_SHELL, there.any)


## Goes on with a save in its version, which is fetched first if it is not at hand. If it is not the version that
## runs, there may be a later one with fixes for it in the list: then that one, or if it does not come, the one here.
func go_on(save: Dictionary) -> void:
	if not is_node_ready():
		await ready
	var which := Versions.of_save(save)
	var here := get_tree().current_scene
	_wish = save.path
	if which != Versions.running():
		var there := which in Versions.at_hand()
		if _list.is_empty():  # the player was quicker than the web page
			share = 0.0
			_tell(State.FETCHING, which)
			await _read_list()
		var best := Versions.best_for(which, _list.keys().filter(func(v: String) -> bool:
			return _list[v].has(Versions.shell()) and not FileAccess.file_exists(Versions.folder() + v + ".bad")))
		if not there or best != which:
			var came := await _fetch(best, true)
			if not (came or there) or _wish != save.path or get_tree().current_scene != here:
				return  # it did not come, or the player has gone on with something else
			if came:
				which = best
	if not await Versions.play(get_tree(), save):
		trouble = "FAILED"
		_tell(State.FAILED, which)


## What is new in a version, as far as the list tells.
func notes_of(which: String) -> Array:
	return _list.get(which, {}).get("notes", [])


## The newest version in the list: the one that `fits` this kind of shell, and `any`.
static func newest_in(list: Dictionary, shell: String) -> Dictionary:
	var out := {"fits": "", "any": ""}
	for v: String in list:
		if Versions.later(v, out.any):
			out.any = v
		if list[v].has(shell) and Versions.later(v, out.fits):
			out.fits = v
	return out


# ------------------------------------------------------------ fetching

## True when the version is at hand.
func _fetch(which: String, asked_for: bool) -> bool:
	if _busy.has(which):  # it is on its way already
		_busy[which] = _busy[which] or asked_for
		_tell(State.FETCHING, which)
		while _busy.has(which):
			await changed
		return which in Versions.at_hand()
	_busy[which] = asked_for
	share = 0.0
	_tell(State.FETCHING, which)
	var wrong := await _bring(which)
	asked_for = _busy[which]
	_busy.erase(which)
	if version == which:
		trouble = wrong
		_tell(State.READY if wrong == "" else State.FAILED if asked_for else State.NOTHING, which)
	else:
		changed.emit()
	return wrong == ""


## Fetches a version and tries it out. Returns what went wrong, if anything did.
func _bring(which: String) -> String:
	if not _list.has(which) and not await _read_list():
		return "NO CONNECTION"
	var source: Dictionary = _list.get(which, {}).get(Versions.shell(), {})
	if source.is_empty():
		return "NOT FOUND"
	for i in TRIES:
		if await _download(source, which):
			if await Versions.rehearse(get_tree(), which):
				return ""
			# It does not start on this computer. That is remembered: it does not come again by itself.
			DirAccess.rename_absolute(Versions.folder() + which + ".pck", Versions.folder() + which + ".bad")
			return "FAILED"
		if i < TRIES - 1:
			await get_tree().create_timer(3.0).timeout
	return "NO CONNECTION"


func _tell(what: State, which: String) -> void:
	state = what
	version = which
	changed.emit()


func _read_list() -> bool:
	var address := LIST
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("updates="):  # tests have a list of their own
			address = arg.trim_prefix("updates=")
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var answer := []
	if http.request(address) == OK:
		answer = await http.request_completed
	http.queue_free()
	if answer.is_empty() or answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return false
	var list: Variant = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	if list is Dictionary:
		_list = list
	return not _list.is_empty()


## Fetches the pack into a file of its own, and gives it its name when every byte is right.
func _download(source: Dictionary, which: String) -> bool:
	var part := "%s%s.%d.part" % [Versions.folder(), which, OS.get_process_id()]
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = part
	add_child(http)
	var answer := []
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		answer.append_array([result, code]))
	var come := 0
	var since := 0.0
	if http.request(source.url) == OK:
		while answer.is_empty() and since < PATIENCE:
			await get_tree().create_timer(0.1).timeout
			since = 0.0 if http.get_downloaded_bytes() != come else since + 0.1
			come = http.get_downloaded_bytes()
			if version == which:
				share = clampf(come / float(source.size), 0.0, 1.0)
				changed.emit()
	http.cancel_request()
	http.queue_free()
	var there: bool = answer == [HTTPRequest.RESULT_SUCCESS, 200] and await _sum(part) == source.sha256
	if there:
		for i in 5:  # an antivirus may be looking at the file just then, or another copy was quicker
			there = which in Versions.at_hand() or DirAccess.rename_absolute(part, Versions.folder() + which + ".pck") == OK
			if there:
				break
			await get_tree().create_timer(1.0).timeout
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	return there


## The checksum of a file, without holding up the game.
func _sum(path: String) -> String:
	var sum := [""]
	var task := WorkerThreadPool.add_task(func() -> void: sum[0] = FileAccess.get_sha256(path))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return sum[0]
