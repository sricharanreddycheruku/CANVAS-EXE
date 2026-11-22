extends Node2D
## The "Trophy unlocked!" box that slides up over the status bar, one trophy at a time.

const BOX := Rect2(452, 300, 180, 32)
const SLIDE := 0.25
const HOLD := 2.6
## The screen is clear for a moment between two toasts.
const GAP := 0.3
const GOLD := Color("#f2c14e")
const GOLD_SHADE := Color("#b07d12")

var _queue: Array[String] = []
var _name := ""
var _t := -1.0
var _gap := 0.0


func _init() -> void:
	z_index = 150
	visible = false


## Shows `trophy_name`, after any toast already on screen.
func push(trophy_name: String) -> void:
	_queue.append(trophy_name)
	if _t < 0.0 and _gap <= 0.0:
		_next()


## The trophy on screen now, or "".
func showing() -> String:
	return _name if _t >= 0.0 else ""


func pending() -> int:
	return _queue.size()


func _next() -> void:
	if _queue.is_empty():
		_t = -1.0
		visible = false
		return
	_name = _queue.pop_front()
	_t = 0.0
	visible = true
	Sfx.play("gold", 1.3, -6.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _gap > 0.0:
		_gap -= delta
		if _gap <= 0.0:
			_next()
		return
	if _t < 0.0:
		return
	_t += delta
	if _t >= SLIDE * 2.0 + HOLD:
		_t = -1.0
		visible = false
		if not _queue.is_empty():
			_gap = GAP
		return
	queue_redraw()


func _offset() -> float:
	var rise := 1.0
	if _t < SLIDE:
		rise = _t / SLIDE
	elif _t > SLIDE + HOLD:
		rise = 1.0 - (_t - SLIDE - HOLD) / SLIDE
	return (1.0 - clampf(rise, 0.0, 1.0)) * (360.0 - BOX.position.y)


func _draw() -> void:
	if _t < 0.0:
		return
	var r := BOX
	r.position.y += _offset()
	Px.bevel(self, r)
	var strip := Rect2(r.position.x + 3, r.position.y + 3, 24, r.size.y - 6)
	draw_rect(strip, Px.NAVY)
	var x := strip.position.x + 6
	var y := strip.position.y + 4
	draw_rect(Rect2(x, y, 12, 8), GOLD)
	draw_rect(Rect2(x, y + 6, 12, 2), GOLD_SHADE)
	draw_rect(Rect2(x - 3, y + 1, 3, 2), GOLD)
	draw_rect(Rect2(x - 3, y + 3, 2, 2), GOLD)
	draw_rect(Rect2(x + 12, y + 1, 3, 2), GOLD)
	draw_rect(Rect2(x + 13, y + 3, 2, 2), GOLD)
	draw_rect(Rect2(x + 4, y + 8, 4, 4), GOLD)
	draw_rect(Rect2(x + 1, y + 12, 10, 2), GOLD)
	draw_rect(Rect2(x + 1, y + 13, 10, 1), GOLD_SHADE)
	PixelFont.draw(self, Vector2(r.position.x + 33, r.position.y + 7), "Trophy unlocked!", Px.NAVY)
	PixelFont.draw(self, Vector2(r.position.x + 33, r.position.y + 18), _name, Px.TEXT)
