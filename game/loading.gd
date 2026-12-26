extends Node
## The scene that everybody asks for who wants to play (Versions.GAME, and the shell). It shows how far
## the loading has come, loads the game itself (play.tscn) part by part, and makes way for it.
##
## The shell counts frames to see whether a version comes up, so all of it is done in the first few. A
## game that is broken has no children, and then the shell knows.

const PLAY := "res://game/play.tscn"
## A script brings along all that it needs, so those that need little come first. And how much of the
## whole wait is over when it is there.
const PARTS := [
	["res://sim/sim_world.gd", 0.09],
	["res://view/kit.gd", 0.19],
	["res://view/grid_view.gd", 0.28],
	["res://game/ui/hud.gd", 0.35],
	["res://game/main.gd", 0.4],
]


func _ready() -> void:
	var by_hand := false  # developer flags and pictures: nothing in the way
	for arg in OS.get_cmdline_user_args():
		by_hand = by_hand or arg.begins_with("--")
	if by_hand or DisplayServer.get_name() == "headless":
		_load.call_deferred()
		return
	get_tree().root.add_child.call_deferred(LoadingScreen.new(ProjectSettings.get_setting("application/config/version", "")))
	for i in 2:
		await get_tree().process_frame  # until it shows
	_load()


func _load() -> void:
	var parts := []
	for part: Array in PARTS:
		parts.append(load(part[0]))
		LoadingScreen.work(part[1])
	var play: Node = load(PLAY).instantiate()
	get_tree().root.add_child(play)
	get_tree().current_scene = play
	queue_free()
