class_name StartButton
extends Button
## The button that calls the next wave. Under its words stand the minerals that this brings right
## now, and a line along its lower edge runs out with them (see SimWaves.early_minerals).

const LINE := Color(1.0, 0.88, 0.74, 0.9)

var _pay: HBoxContainer
var _figure: Label
var _left := 0.0  ## how much is left of the most it can bring, 0..1


func _init(coin: Control) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(134, 46)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.dress(self, "red")
	var lines := Ui.column(-5)
	lines.add_child(Ui.centred(Ui.heading("START WAVE", 20)))
	_pay = Ui.row(3, true)
	_figure = Ui.heading("", 16)
	_pay.add_child(_figure)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pay.add_child(coin)
	lines.add_child(_pay)
	Ui.fill(self, lines, 0)
	offer(0, 0.0)


func offer(minerals: int, left: float) -> void:
	_pay.visible = minerals > 0
	_figure.text = "+%d" % minerals
	if not is_equal_approx(left, _left):
		_left = left
		queue_redraw()


func _draw() -> void:
	if _left > 0.0:
		var from := Vector2(13, size.y - 5.5)
		draw_line(from, from + Vector2((size.x - 26.0) * _left, 0), LINE, 1.6, true)
