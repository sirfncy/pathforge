class_name UpdateCorner
extends VBoxContainer
## In the corner of the title screen: the version that is being fetched, and how far it has come.

const WIDE := 250.0

var _updater: Updater
var _plate := Ui.panel("bar", 16, 11)
var _what := Ui.caption("", 15)
var _number := Ui.heading("", 20)
var _share := Ui.heading("", 20, UiTheme.TEXT_DIM)
var _bar := Meter.new(WIDE, 7.0)
var _get := Ui.word_button("", func(): OS.shell_open(Updater.PAGE), Vector2(WIDE, 48), 22)


func _init(updater: Updater) -> void:
	_updater = updater
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	add_child(_get)
	var col := Ui.column(7)
	_plate.add_child(col)
	var line := Ui.row(8)
	line.custom_minimum_size.x = WIDE
	col.add_child(line)
	col.add_child(_bar)
	for word: Label in [_what, _number, _share]:
		word.size_flags_vertical = Control.SIZE_SHRINK_END
		line.add_child(word)
	_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.visible = false
	_updater.changed.connect(_show)
	_show()


func _show() -> void:
	var state := _updater.state
	var fetching := state == Updater.State.FETCHING
	visible = state != Updater.State.NOTHING
	_plate.visible = state != Updater.State.NEW_SHELL
	_get.visible = state == Updater.State.NEW_SHELL
	_get.text = "DOWNLOAD " + _updater.version
	if fetching and not _bar.visible:
		_bar.jump(_updater.share)
	_bar.visible = fetching
	_bar.value = _updater.share
	_number.text = _updater.version
	_what.text = "UPDATE" if Versions.later(_updater.version, Versions.running()) else "VERSION"
	_share.text = "%d %%" % roundi(_updater.share * 100.0) if fetching \
		else "READY" if state == Updater.State.READY else _updater.trouble
