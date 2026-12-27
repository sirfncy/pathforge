class_name VolumeBar
extends Control
## A bar to drag, 0 to 100 %, in the look of the game's other bars.

signal changed(percent: int)
signal chosen  ## the mouse has let go

const STEP := 5
const HANDLE := Vector2(16, 34)
const NUMBER := 56.0  ## the room for it, right of the bar

var percent := 100
var _bar: ProgressBar
var _number: Label
var _handle: Panel
var _held := false


func _init(p_percent: int) -> void:
	percent = p_percent
	custom_minimum_size = Vector2(240, 40)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.step = 0.1
	add_child(_bar)
	_number = Ui.text("", UiTheme.TEXT, 15)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_number)
	_handle = Panel.new()
	_handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_handle.add_theme_stylebox_override("panel", UiTheme.plate("tag+", 0))
	add_child(_handle)
	resized.connect(_draw_it)


func show_percent(p: int) -> void:
	percent = p
	_draw_it()


func _draw_it() -> void:
	var wide := size.x - NUMBER
	_bar.position = Vector2(0, (size.y - 16.0) / 2.0)
	_bar.size = Vector2(wide, 16)
	_number.position = Vector2(wide, 0)
	_number.size = Vector2(NUMBER, size.y)
	_number.text = "%d %%" % percent if percent > 0 else "Off"
	var x := (wide - HANDLE.x) * percent / 100.0
	_handle.position = Vector2(x, (size.y - HANDLE.y) / 2.0)
	_handle.size = HANDLE
	_bar.value = 100.0 * (x + HANDLE.x / 2.0) / maxf(wide, 1.0) if percent > 0 else 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
		if _held:
			_drag(event.position.x)
		else:
			chosen.emit()
		accept_event()
	elif event is InputEventMouseMotion and _held:
		_drag(event.position.x)
		accept_event()


func _drag(x: float) -> void:
	var p := percent_at(x, size.x - NUMBER)
	if p != percent:
		show_percent(p)
		changed.emit(p)


## The step nearest to a place on a bar that is `wide`.
static func percent_at(x: float, wide: float) -> int:
	var share := (x - HANDLE.x / 2.0) / maxf(wide - HANDLE.x, 1.0)
	return clampi(roundi(share * 100.0 / STEP) * STEP, 0, 100)
