class_name UpdateCorner
extends PanelContainer
## In the corner of the title screen: the version that is being fetched, how far it has come, what is
## new in it, and when it is there the button that changes to it.

const WIDE := 330.0
const MOST := 5  ## so many lines of what is new; all of them are in the patch notes

var _updater: Updater
var _what := Ui.caption("", 15)
var _number := Ui.heading("", 34)
var _share := Ui.heading("", 24, UiTheme.TEXT_DIM)
var _bar := Meter.new(WIDE, 9.0)
var _rule := Rule.new()
var _notes: VBoxContainer
var _told := ""  ## the version whose notes are shown
var _col := Ui.column(11)
var _go := Ui.word_button("", _act, Vector2(WIDE, 52), 26, "red")


func _init(updater: Updater) -> void:
	_updater = updater
	add_theme_stylebox_override("panel", UiTheme.plate("panel", 28, 24))
	add_child(_col)
	var head := Ui.row(8)
	head.custom_minimum_size.x = WIDE
	var names := Ui.column(-6)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_what)
	names.add_child(_number)
	head.add_child(names)
	_share.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_share)
	for part: Control in [head, _bar, _rule, _go]:
		_col.add_child(part)
	_bar.visible = false
	_updater.changed.connect(_show)
	minimum_size_changed.connect(_settle, CONNECT_DEFERRED)
	_show()


func _show() -> void:
	var state := _updater.state
	var fetching := state == Updater.State.FETCHING
	var newer := Versions.later(_updater.version, Versions.running())
	visible = state != Updater.State.NOTHING
	if fetching and not _bar.visible:
		_bar.jump(_updater.share)
	_bar.visible = fetching
	_bar.value = _updater.share
	_number.text = _updater.version
	_what.text = "NEW VERSION" if newer else "VERSION"
	_share.text = "%d %%" % roundi(_updater.share * 100.0) if fetching \
		else "READY" if state == Updater.State.READY else _updater.trouble if state == Updater.State.FAILED else ""
	Ui.paint(_share, UiTheme.GOOD if state == Updater.State.READY else UiTheme.BAD if state == Updater.State.FAILED else UiTheme.TEXT_DIM)
	_go.visible = state == Updater.State.NEW_SHELL or (state == Updater.State.READY and newer)
	_go.text = "DOWNLOAD" if state == Updater.State.NEW_SHELL else "UPDATE NOW"
	var notes := _updater.notes_of(_updater.version) if newer else []
	_rule.visible = not notes.is_empty()
	var key := _updater.version if _rule.visible else ""
	if key != _told:
		_told = key
		if _notes != null:
			_col.remove_child(_notes)
			_notes.queue_free()
			_notes = null
		if key != "":
			_notes = PatchNotes.lines(notes.slice(0, MOST), WIDE)
			_col.add_child(_notes)
			_col.move_child(_notes, _rule.get_index() + 1)


## It keeps to its corner, however much there is to tell.
func _settle() -> void:
	if _notes != null:  # in a small window with a large interface they would lie over the menu
		_notes.visible = get_viewport_rect().size.x >= 900.0
		_rule.visible = _notes.visible
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 26)


func _act() -> void:
	if _updater.state == Updater.State.NEW_SHELL:
		OS.shell_open(Updater.PAGE)
	else:
		Versions.to_title(get_tree())  # that of the newest version
