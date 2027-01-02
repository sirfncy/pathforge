class_name PatchNotes
extends RefCounted
## What is new in each version, the newest first: patch_notes.json. tools/release.sh puts the same lines on
## GitHub, on the web page and in versions.json, where games out there read them before they have the version.


static func all() -> Dictionary:
	return (load("res://game/patch_notes.json") as JSON).data


## The lines of one version, each with a bronze dot before it, wide enough for a box of that width.
static func lines(notes: Array, wide: float, px := 15) -> VBoxContainer:
	var col := Ui.column(6)
	for note: String in notes:
		var row := Ui.row(9)
		var dot := Ui.text("•", UiTheme.BRONZE.lightened(0.25), px)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		var words := Ui.text(note, UiTheme.TEXT, px)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = wide - 20.0
		row.add_child(words)
		col.add_child(row)
	return col


## All of them, for a window that scrolls.
static func list(wide: float) -> VBoxContainer:
	var col := Ui.column(10)
	var every := all()
	for version: String in every:
		if col.get_child_count() > 0:
			col.add_child(Rule.new())
		var head := Ui.row(10)
		head.add_child(Ui.heading(version, 26))
		var day := Ui.text(every[version].date, UiTheme.TEXT_DIM, 14)
		day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		day.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(day)
		col.add_child(head)
		col.add_child(lines(every[version].notes, wide, 16))
	return col
