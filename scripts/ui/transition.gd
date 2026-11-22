class_name Transition
extends Node2D
## The screen change between levels: blocks wipe across the screen, a title card holds for a
## moment (the next level's number and name), then the blocks wipe away to reveal it. The level
## is swapped while the screen is covered. Enter or a click skips the hold. Each game styles it
## with `bg`, `fg`, `accent` and an optional second block colour for a checker.

signal finished

enum Phase { IDLE, IN, HOLD, OUT }

const SCREEN := Vector2(640, 360)
const BLOCK := 20
const WIPE_TIME := 0.32

var bg := Color.BLACK
var fg := Color.WHITE
var accent := Color("#fcb800")
## A second block colour for a checkerboard wipe, or transparent for plain blocks.
var checker := Color.TRANSPARENT
var phase := Phase.IDLE

var _title := ""
var _subtitle := ""
var _on_covered := Callable()
var _hold := 0.0
var _t := 0.0


func is_busy() -> bool:
	return phase != Phase.IDLE


## Covers the screen, calls `on_covered` (load the next level there), shows the card for `hold`
## seconds, then uncovers.
func play(title: String, subtitle: String, on_covered: Callable, hold := 1.0) -> void:
	_title = title
	_subtitle = subtitle
	_on_covered = on_covered
	_hold = hold
	_t = 0.0
	phase = Phase.IN
	visible = true
	queue_redraw()


## Drops the pending `on_covered` call, so the wipe still plays but loads nothing.
func cancel_pending() -> void:
	_on_covered = Callable()


func _process(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	_t += delta
	match phase:
		Phase.IN:
			if _t >= WIPE_TIME:
				_t = 0.0
				phase = Phase.HOLD
				var covered := _on_covered
				_on_covered = Callable()
				if covered.is_valid():
					covered.call()
		Phase.HOLD:
			if _t >= _hold:
				_t = 0.0
				phase = Phase.OUT
		Phase.OUT:
			if _t >= WIPE_TIME:
				phase = Phase.IDLE
				visible = false
				finished.emit()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if phase == Phase.IDLE:
		return
	get_viewport().set_input_as_handled()
	var skip := event.is_action_pressed("confirm") or event.is_action_pressed("jump") \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if skip and phase == Phase.HOLD:
		_t = _hold


## How much of block (x, y) is covered, 0-1: blocks sweep in diagonally from the top-left.
func _cover(x: int, y: int) -> float:
	var cols := ceili(SCREEN.x / BLOCK)
	var rows := ceili(SCREEN.y / BLOCK)
	var order := float(x + y) / (cols + rows)
	var k := clampf(_t / WIPE_TIME, 0.0, 1.0)
	match phase:
		Phase.IN:
			return clampf(k * 1.6 - order * 0.6, 0.0, 1.0)
		Phase.HOLD:
			return 1.0
		Phase.OUT:
			return 1.0 - clampf(k * 1.6 - order * 0.6, 0.0, 1.0)
	return 0.0


func _draw() -> void:
	if phase == Phase.IDLE:
		return
	for y in ceili(SCREEN.y / BLOCK):
		for x in ceili(SCREEN.x / BLOCK):
			var c := _cover(x, y)
			if c <= 0.0:
				continue
			var size := roundf(BLOCK * c / 2.0) * 2.0
			var center := Vector2(x + 0.5, y + 0.5) * BLOCK
			var color := checker if checker.a > 0.0 and (x + y) % 2 == 1 else bg
			draw_rect(Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size)), color)
	if phase == Phase.HOLD or (phase == Phase.IN and _t > WIPE_TIME * 0.8) or (phase == Phase.OUT and _t < WIPE_TIME * 0.3):
		var mid := SCREEN / 2.0
		var box := Rect2(mid.x - 170, mid.y - 34, 340, 68)
		draw_rect(box, bg)
		Px.outline(self, box, accent, 2.0)
		PixelFont.draw_centered(self, mid.x, mid.y - 22, _title, accent, 2)
		PixelFont.draw_centered(self, mid.x, mid.y + 8, _subtitle, fg)
