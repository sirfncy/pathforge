class_name WavePanel
extends PanelContainer
## The panel at the top: which wave it is, who comes, and how many are left. While a wave runs it
## also shows the next one; between waves the button that calls it. A monster's traits are small
## symbols (with their names while you can prepare). Red, the game's accent, is the only colour.

signal start_pressed

const MARK := Color(0.86, 0.84, 0.8)  ## symbols

var _world: SimWorld
var _thumbs: Thumbnails
var _tip: Callable       ## tip(control, builder), from the HUD
var _trait_tip: Callable ## builds the tip of a trait: (box, trait)
var _shown := ""         ## what the panel was built for; the rest is only refreshed

var _number: Label
var _of: Label
var _portrait: Medallion
var _name: Label
var _marks: HBoxContainer   ## the traits of the wave under way, beside its name
var _named: HBoxContainer   ## the traits of the coming wave with their names, under it
var _meter: Meter
var _left: Label
var _fight: HBoxContainer   ## meter and number, while a wave runs
var _next: HBoxContainer
var _next_portrait: Medallion
var _next_marks: HBoxContainer
var _start: Button
var _wave := 0


func setup(world: SimWorld, thumbs: Thumbnails, tip: Callable, trait_tip: Callable, start: Button, auto: Control) -> void:
	_world = world
	_thumbs = thumbs
	_tip = tip
	_trait_tip = trait_tip
	_start = start
	var sb := UiTheme.panel_box()
	sb.content_margin_left = 16
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	add_theme_stylebox_override("panel", sb)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_top = 6
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := _row(12)
	add_child(row)

	# WAVE 9/30
	var count := VBoxContainer.new()
	count.alignment = BoxContainer.ALIGNMENT_CENTER
	count.add_theme_constant_override("separation", -5)
	count.add_child(caption("WAVE"))
	var figures := _row(1)
	figures.alignment = BoxContainer.ALIGNMENT_CENTER
	_number = label(28, UiTheme.TEXT)
	figures.add_child(_number)
	_of = label(16, UiTheme.TEXT_DIM)
	_of.size_flags_vertical = Control.SIZE_SHRINK_END
	figures.add_child(_of)
	count.add_child(figures)
	row.add_child(count)
	row.add_child(_line())

	# Who comes, and how many are left.
	_portrait = Medallion.new(46)
	_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip.call(_portrait, func(box: VBoxContainer): _wave_tip(box, _wave))
	row.add_child(_portrait)
	var who := VBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.custom_minimum_size.x = 156
	who.add_theme_constant_override("separation", 1)
	var title := _row(7)
	_name = label(21, UiTheme.TEXT)
	title.add_child(_name)
	_marks = _row(4)
	title.add_child(_marks)
	who.add_child(title)
	_named = _row(10)
	who.add_child(_named)
	_fight = _row(8)
	_meter = Meter.new(122)
	_meter.color = Color(0.76, 0.17, 0.13)
	_fight.add_child(_meter)
	_left = label(15, UiTheme.TEXT)
	_fight.add_child(_left)
	who.add_child(_fight)
	row.add_child(who)
	row.add_child(_line())

	# The next wave, or the button that calls it.
	_next = _row(8)
	_next_portrait = Medallion.new(34)
	_next_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip.call(_next_portrait, func(box: VBoxContainer): _wave_tip(box, _wave + 1))
	_next.add_child(_next_portrait)
	var after := VBoxContainer.new()
	after.alignment = BoxContainer.ALIGNMENT_CENTER
	after.add_theme_constant_override("separation", 0)
	after.add_child(caption("NEXT"))
	_next_marks = _row(4)
	after.add_child(_next_marks)
	_next.add_child(after)
	row.add_child(_next)
	_start.pressed.connect(func(): start_pressed.emit())
	row.add_child(_start)
	row.add_child(auto)


func refresh() -> void:
	var started := _world.waves_started()
	var running := _world.wave_running()
	_wave = started - 1 if running else started  # the wave under way, else the next one
	var over := _wave >= _world.waves.size()
	var key := "%d %s" % [_wave, running]
	if key != _shown:
		_shown = key
		_build(running, over)
	if over:
		return
	_portrait.picture = _picture(_wave)  # (made in the background, so not there at once)
	if _next.visible:
		_next_portrait.picture = _picture(_wave + 1)
	if running:
		_meter.value = _strength()
	# How far the next wave has come.
	var due := _world.ticks_to_next_wave()
	var clock := 0.0
	if due >= 0:
		var span := _world.wave_gap_ticks if started > 0 else SimWaves.START_COUNTDOWN_TICKS
		clock = clampf(1.0 - float(due) / maxf(span, 1.0), 0.0, 1.0)
	_portrait.clock = 0.0 if running else clock
	_next_portrait.clock = clock


## Fills in the panel for a new wave, or when the wave under way starts or ends.
func _build(running: bool, over: bool) -> void:
	_portrait.visible = not over
	_fight.visible = running
	_number.text = str(mini(_wave + 1, _world.waves.size()))
	_of.text = "" if _world.endless else "/%d" % _world.waves.size()
	for box: HBoxContainer in [_marks, _named, _next_marks]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_next.visible = running and _wave + 1 < _world.waves.size()
	_start.visible = not running and not over
	_named.visible = false
	if over:
		_name.text = "All waves beaten"
		return
	var wv: Dictionary = _world.waves[_wave]
	_name.text = plural(wv)
	if running:
		_meter.jump(1.0)
		_add_marks(_marks, _wave, false)
	else:
		_add_marks(_named, _wave, true)
		_named.visible = _named.get_child_count() > 0
	if _next.visible:
		_add_marks(_next_marks, _wave + 1, false)
		_next_marks.visible = _next_marks.get_child_count() > 0


func _picture(wave: int) -> Texture2D:
	return _thumbs.get_icon(MonsterView.portrait_of(wave, _world.waves[wave].get("boss", false)))


## How much of the wave under way is left, 0…1: its monsters, or a boss's health.
func _strength() -> float:
	var wv: Dictionary = _world.waves[_wave]
	var alive := 0
	var health := 1.0
	for m in _world.monsters:
		if m.wave == _wave:
			alive += 1
			health = float(m.hp) / m.max_hp
	var spawned := mini(int((_world.tick - _world.wave_starts[_wave]) / wv.interval) + 1, wv.count)
	var left: int = wv.count - spawned + alive
	if wv.count == 1:
		_left.text = "%d%%" % ceili(health * 100.0) if alive > 0 else ""
		return health
	_left.text = str(left)
	return float(left) / wv.count


## A wave's traits as symbols, with or without their names; a boss has a skull first.
func _add_marks(box: HBoxContainer, wave: int, named: bool) -> void:
	var traits: Array = _world.waves[wave].get("traits", [])
	if _world.waves[wave].get("boss", false):
		var skull := symbol("boss", "Boss", named, 1.0)
		skull.mouse_filter = Control.MOUSE_FILTER_STOP
		skull.tooltip_text = "Boss"
		box.add_child(skull)
	for tr in SimTraits.MONSTER_ORDER:
		if traits.has(tr):
			var m := mark(tr, named)
			m.mouse_filter = Control.MOUSE_FILTER_STOP
			_tip.call(m, _trait_tip.bind(tr))
			box.add_child(m)


## One trait: its symbol, with or without its name.
static func mark(tr: String, named: bool, big := 1.0) -> HBoxContainer:
	return symbol(tr, SimTraits.MONSTER[tr].name, named, big)


## A symbol from GlyphIcon with a word beside it, in the quiet tone of the panels.
static func symbol(kind: String, text: String, named: bool, big: float) -> HBoxContainer:
	var m := _row(int(4 * big))
	var g := GlyphIcon.new(kind, 17 * big)
	g.color = MARK
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.add_child(g)
	if named:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", int(13 * big))
		l.add_theme_color_override("font_color", MARK)
		m.add_child(l)
	return m


## A wave in a tooltip: who, how many, and how tough.
func _wave_tip(box: VBoxContainer, wave: int) -> void:
	if wave >= _world.waves.size():
		return
	var wv: Dictionary = _world.waves[wave]
	var head := label(20, UiTheme.TEXT)
	head.text = plural(wv)
	box.add_child(head)
	var facts := Label.new()
	facts.text = "%s HP" % wv.hp if wv.count == 1 else "%d × %s HP" % [wv.count, wv.hp]
	box.add_child(facts)
	for tr in SimTraits.MONSTER_ORDER:
		if wv.get("traits", []).has(tr):
			var l := Label.new()
			l.text = "%s: %s" % [SimTraits.MONSTER[tr].name, SimTraits.MONSTER[tr].desc]
			l.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			box.add_child(l)


static func plural(wv: Dictionary) -> String:
	return wv.name if wv.count == 1 or wv.name.ends_with("s") else wv.name + "s"


static func _row(gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	return r


static func label(px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## A small heading in capitals.
static func caption(text: String) -> Label:
	var l := label(12, UiTheme.BRONZE.lightened(0.35))
	var wide := FontVariation.new()
	wide.base_font = UiTheme.title_font()
	wide.spacing_glyph = 1
	l.add_theme_font_override("font", wide)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _line() -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(UiTheme.BRONZE, 0.4)
	c.custom_minimum_size = Vector2(1, 36)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
