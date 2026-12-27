class_name LoadingScreen
extends CanvasLayer
## Night over the maze, the logo, and a bar of metal that fills with fire while a game is made ready.
## When another version takes over (Versions), the old copy shows it until the new one is there, and
## that one goes on where the bar had come.
##
## Most of the work is done in one go, between two frames. There the bar draws itself at once (work);
## where the frames run it glides (glide). It is the first thing to show, so it needs nothing that
## takes long to load: not Ui, which knows the whole game.

const LOGO := 158.0
const BAR := Vector2(608, 22)  ## as wide as the logo
const BELOW := 128.0  ## from the middle of the screen to the bar
const RIM := 5.0      ## between the edge of the bar and the fire in it
const EMBER := Color(0.45, 0.13, 0.04)
const FIRE := Color(1.0, 0.62, 0.2)
const HEAT := Color(1.0, 0.93, 0.74)
const DAWN := 0.3     ## seconds until the picture has come out of the dark that the system shows first
const FADE := 0.35
const REST := 4       ## frames that are drawn behind it before it goes: the first ones stutter

static var _now: LoadingScreen
static var _went_on := false  ## where the old copy had come counts for the first game only

var _since := 0.0     ## when the other copy was started, 0 = the work is done in this one
var _from := 0.0      ## where the bar began
var _share := 0.0
var _shown := 0.0
var _drawn := 0
var _born := Time.get_ticks_msec()
var _rest := -1
var _board := ColorRect.new()
var _picture := TextureRect.new()  ## tools/poster.gd; the bar lies in its sky
var _bar := Control.new()
var _glow := GradientTexture2D.new()
var _fire := RenderingServer.canvas_item_create()


## since: this copy waits for another one, that it started then.
func _init(version: String, since := 0.0) -> void:
	_since = since
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	_board.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.texture = load("res://assets/ui/loading_backdrop.webp")
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_board.add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_board.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.add_child(PathforgeLogo.new(LOGO))

	_board.add_child(_bar)
	_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bar.offset_left = -BAR.x / 2.0
	_bar.offset_right = BAR.x / 2.0
	_bar.offset_top = BELOW
	_bar.offset_bottom = BELOW + BAR.y
	_bar.draw.connect(_draw_mould)
	RenderingServer.canvas_item_set_parent(_fire, _bar.get_canvas_item())
	_glow.gradient = Gradient.new()
	_glow.gradient.set_color(0, Color(FIRE, 0.5))
	_glow.gradient.set_color(1, Color(FIRE, 0.0))
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)

	var number := Label.new()
	number.text = version
	number.add_theme_font_override("font", UiTheme.title_font())
	number.add_theme_font_size_override("font_size", 22)
	number.add_theme_color_override("font_color", UiTheme.TEXT)
	number.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	number.offset_top = BELOW + BAR.y + 14.0
	number.offset_bottom = number.offset_top + 30.0


func _enter_tree() -> void:
	_now = self
	if _since == 0.0 and not _went_on:
		_went_on = true
		_from = _went_before(OS.get_cmdline_user_args(), Time.get_unix_time_from_system())
		_share = _from
		_shown = _from
	_pour()


func _exit_tree() -> void:
	if _now == self:
		_now = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		RenderingServer.free_rid(_fire)


# ------------------------------------------------------------ how far it has come

## So much of the work (0..1) is done; more follows before the next frame.
static func work(part: float) -> void:
	if _now != null:
		_now._reach(part)
		_now._draw_now()


## So much is done, and the frames run.
static func glide(part: float) -> void:
	if _now != null:
		_now._reach(part)


## The game cannot be seen yet, so its time stands still.
static func covers() -> bool:
	return _now != null


## The game can be seen.
static func finish() -> void:
	if _now != null:
		_now._reach(1.0)
		_now._rest = REST


## How far another copy has probably come so many seconds after it was started. Until it shows its own
## bar it cannot say, so this is a guess: it never stands still, and never gets further than half.
static func guess(seconds: float) -> float:
	return 0.5 * (1.0 - exp(-maxf(seconds, 0.0) / 2.0))


## Where the bar of the copy that started this one had come, if it was for the sake of a game.
static func _went_before(args: PackedStringArray, now: float) -> float:
	var orders := {}
	for arg in args:
		orders[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	if orders.has("parent") and orders.has("since") and (orders.has("seed") or orders.has("load")):
		return guess(now - float(orders.since))
	return 0.0


func _reach(part: float) -> void:
	_share = maxf(_share, lerpf(_from, 1.0, clampf(part, 0.0, 1.0)))


func _draw_now() -> void:
	if Time.get_ticks_msec() - _drawn < 30:
		return
	_shown = _share
	_pour()
	DisplayServer.force_process_and_drop_events()  # or the system thinks that the game hangs
	RenderingServer.force_draw()
	_drawn = Time.get_ticks_msec()


func _process(delta: float) -> void:
	if _since > 0.0:
		_share = guess(Time.get_unix_time_from_system() - _since)
	_shown = lerpf(_shown, _share, 1.0 - exp((-10.0 if _rest < 0 else -25.0) * delta))
	_pour()
	if _rest > 0:
		_rest -= 1
	elif _rest == 0 and _shown > 0.99:
		_go()


func _go() -> void:
	set_process(false)
	_now = null
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := create_tween()
	fade.tween_property(_board, "modulate:a", 0.0, FADE)
	fade.tween_callback(queue_free)


# ------------------------------------------------------------ the bar

## Its ends are cut like the letters of the logo.
static func _cut(box: Rect2) -> PackedVector2Array:
	var half := box.size.y / 2.0
	var a := box.position
	var b := box.end
	return [Vector2(a.x, a.y + half), Vector2(a.x + half, a.y), Vector2(b.x - half, a.y),
		Vector2(b.x, a.y + half), Vector2(b.x - half, b.y), Vector2(a.x + half, b.y)]


func _draw_mould() -> void:
	var shape := _cut(Rect2(Vector2.ZERO, BAR))
	_bar.draw_colored_polygon(shape, Color(0.1, 0.092, 0.085))
	shape.append(shape[0])
	_bar.draw_polyline(shape, Color(0.5, 0.49, 0.48), 1.5, true)


## Straight to the RenderingServer: a node would not draw before the next frame.
func _pour() -> void:
	_picture.modulate.a = smoothstep(0.0, DAWN * 1000.0, Time.get_ticks_msec() - _born)
	RenderingServer.canvas_item_clear(_fire)
	var room := Rect2(Vector2.ZERO, BAR).grow(-RIM)
	room.size.x = maxf(room.size.x * _shown, room.size.y)
	var shape := _cut(room)
	var tip := EMBER.lerp(FIRE, clampf(room.size.x / 160.0, 0.35, 1.0))
	var glow := Vector2(90, 56)
	RenderingServer.canvas_item_add_texture_rect(_fire, Rect2(shape[3] - Vector2(glow.x * 0.6, glow.y / 2.0), glow), _glow.get_rid(), false, Color(1, 1, 1, _shown))
	RenderingServer.canvas_item_add_polygon(_fire, shape, [EMBER, EMBER, tip, tip.lerp(HEAT, 0.7), tip, EMBER])
	shape.append(shape[0])
	RenderingServer.canvas_item_add_polyline(_fire, shape, [EMBER, EMBER, tip, tip, tip, EMBER, EMBER], 1.0, true)
	# Light along the upper edge.
	RenderingServer.canvas_item_add_line(_fire, shape[1] + Vector2(0, 1.5), shape[2] + Vector2(0, 1.5), Color(HEAT, 0.35), 1.5)
