class_name ResearchNet
extends Control
## The War Academy's net (SimAcademy.NODES): six lines that run out from the middle, tied together by a
## ring. What is known shines in bronze, what can be researched next is lit, the rest lies dark. What
## the mouse is on is told beside it, with its price: red where the player has too little.

signal chosen(node: String)

const STEP := Vector2(56, 41)  ## from one ring to the next
const SWIRL := 0.075           ## each ring is turned a little further, like a wheel of stars
const NODE := 34.0
const LAST := 42.0      ## the end of a line
const ROOM := Vector2(700, 500)
const MIDDLE := Vector2(350, 254)
const GLYPHS := {"damage": "stat_damage", "speed": "stat_speed", "range": "stat_range", "hits": "split", "chain": "split",
	"splash": "drop", "slow": "immune", "magic": "star", "level": "check", "life": "aim_strongest"}
const DARK := Color(0.42, 0.39, 0.36)
const LINE := Color(0.33, 0.27, 0.2)

var _world: SimWorld
var _hud: GameHud
var _buttons := {}   ## node -> Button
var _names := {}     ## node -> its picture
var _state := ""


func _init(world: SimWorld, hud: GameHud) -> void:
	_world = world
	_hud = hud
	custom_minimum_size = ROOM
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for node: String in SimAcademy.NODES:
		var side := _side(node)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		for look in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		b.position = place(node) - Vector2.ONE * side / 2.0
		b.size = Vector2.ONE * side
		var g := GlyphIcon.new(GLYPHS[SimAcademy.NODES[node].gives.keys()[0].get_slice("_", 0)], side * 0.56)
		g.position = Vector2.ONE * side * 0.22
		g.size = Vector2.ONE * side * 0.56
		b.add_child(g)
		b.pressed.connect(func(): chosen.emit(node))
		b.mouse_entered.connect(queue_redraw)
		b.mouse_exited.connect(queue_redraw)
		hud.tip(b, _tell.bind(node))
		add_child(b)
		_buttons[node] = b
		_names[node] = g


static func _side(node: String) -> float:
	return LAST if SimAcademy.NODES[node].at[0] >= 5 else NODE


## Where a node lies: the first line points up, the others follow clockwise.
static func place(node: String) -> Vector2:
	if node == "":
		return MIDDLE
	var at: Array = SimAcademy.NODES[node].at
	return MIDDLE + Vector2.UP.rotated(at[1] * PI / 3.0 + at[0] * SWIRL) * at[0] * STEP


func _tell(box: VBoxContainer, node: String) -> void:
	var known: int = _world.research.get(node, 0)
	var info: Dictionary = SimAcademy.NODES[node]
	var endless := node in SimAcademy.ENDLESS
	box.add_child(Ui.heading(info.name + (" " + Ui.roman(known + 1) if endless else ""), 22))
	for line in SimAcademy.says(node):
		box.add_child(Ui.text(line, UiTheme.TEXT))
	if known > 0 and not endless:
		return
	var foot := Ui.row(10)
	var price := SimAcademy.cost(node, known)
	if price.is_empty():
		foot.add_child(Ui.heading("FREE", 17, UiTheme.GOOD))
	for item: int in price:
		var one := Ui.row(3)
		one.add_child(_hud.icon_rect(BuildCatalog.ITEM_ICON[item], 24))
		one.add_child(Ui.heading(str(price[item]), 18, UiTheme.TEXT if _world.stock(item) >= price[item] else UiTheme.BAD))
		foot.add_child(one)
	foot.add_child(Ui.heading("%d s" % info.seconds, 17, UiTheme.TEXT_DIM))
	box.add_child(foot)


## What a node is to the player now: "known", "target", "ready" (it can be started), "dear" (open, but
## something is lacking or the academy is busy) or "far".
func _look_of(node: String, ac: SimAcademy) -> String:
	if ac.target == node:
		return "target"
	if SimAcademy.is_open(node, _world.research):
		return "ready" if ac.target == "" and ac.construction <= 0 and _world.can_pay(SimAcademy.cost(node, _world.research.get(node, 0))) else "dear"
	return "known" if _world.research.get(node, 0) > 0 else "far"


var _looks := {}
var _done := 0.0  ## of what is being researched, 0..1


func refresh(ac: SimAcademy) -> void:
	for node: String in _buttons:
		_looks[node] = _look_of(node, ac)
	_done = 1.0 - ac.left / float(ac.whole) if ac.target != "" else 0.0
	var state := "%s %.2f" % [_looks.values(), _done]
	if state == _state:
		return
	_state = state
	for node: String in _buttons:
		var look: String = _looks[node]
		_buttons[node].disabled = look != "ready"
		_buttons[node].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if look == "ready" else Control.CURSOR_ARROW
		_names[node].color = {"known": Color(1.0, 0.86, 0.6), "target": Color.WHITE, "ready": Color(0.95, 0.94, 0.92), "dear": Color(0.6, 0.58, 0.55), "far": DARK}[look]
	queue_redraw()


func _draw() -> void:
	if _looks.is_empty():
		return
	for node: String in SimAcademy.NODES:
		for by: String in SimAcademy.NODES[node].by:
			var from: bool = by == "" or _world.research.get(by, 0) > 0
			var lit: bool = from and _looks[node] in ["known", "target"]
			var a := place(by)
			var b := place(node)
			draw_line(a, b, Color(0, 0, 0, 0.55), 6.0, true)
			draw_line(a, b, UiTheme.BRONZE.lightened(0.25) if lit else (UiTheme.BRONZE.darkened(0.2) if from else LINE), 2.6 if lit else 1.8, true)
	_disc(MIDDLE, 25.0, Color(0.22, 0.16, 0.1), UiTheme.BRONZE.lightened(0.3), 2.5)
	draw_texture_rect_region(GlyphIcon.SHEET, Rect2(MIDDLE - Vector2.ONE * 17, Vector2.ONE * 34), GlyphIcon.spot_of("star"), Color(1.0, 0.86, 0.6))
	for node: String in SimAcademy.NODES:
		var at := place(node)
		var r := _side(node) / 2.0
		var over: bool = _buttons[node].is_hovered()
		match _looks[node]:
			"known": _disc(at, r, Color(0.33, 0.23, 0.13), UiTheme.BRONZE.lightened(0.35), 2.4)
			"target":
				_disc(at, r, Color(0.2, 0.15, 0.1), LINE, 2.0)
				draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * _done, 40, Color(1.0, 0.86, 0.6), 3.4, true)
			"ready": _disc(at, r, Color(0.36, 0.09, 0.07) if over else Color(0.25, 0.065, 0.05), UiTheme.ACCENT, 2.2)
			"dear": _disc(at, r, Color(0.12, 0.1, 0.085), UiTheme.BRONZE if over else UiTheme.BRONZE.darkened(0.25), 1.8)
			_: _disc(at, r, Color(0.07, 0.06, 0.052), UiTheme.BRONZE.darkened(0.3) if over else LINE, 1.6)


func _disc(at: Vector2, r: float, fill: Color, rim: Color, wide: float) -> void:
	draw_circle(at + Vector2(0, 2.5), r + 2.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(at, r, fill, true, -1.0, true)
	draw_arc(at, r, 0, TAU, 40, rim, wide, true)
