extends Node2D
## A see-through cursor that shows a new player the first move of an early level: dragging a
## line, clicking with the Eraser or right-clicking a colour. It loops until the player acts.

const WAIT := 4.0
const LOOP := 2.6
const MOVE_FROM := 0.35
const MOVE_TO := 1.6
const FADE := 0.3
const DOT := Color(0.07, 0.07, 0.07, 0.55)
const LEFT_RING := Color(0.18, 0.39, 0.84)
const RIGHT_RING := Color(0.85, 0.25, 0.2)
## Where a click hint's cursor starts, relative to its target.
const APPROACH := Vector2(-40, -28)

## "line", "erase" or "pick".
var kind := ""
var from := Vector2i(-1, -1)
var to := Vector2i(-1, -1)
var _idle := 0.0
var _done := true


## `step` is a bot step like "line 10 12 15 12 black", "erase 10 11" or "pick 4 5";
## anything else turns the hint off.
func setup(step: String) -> void:
	var a := step.split(" ", false)
	kind = a[0] if a.size() >= 3 and a[0] in ["line", "erase", "pick"] else ""
	_done = kind.is_empty() or (kind == "line" and a.size() < 5)
	_idle = 0.0
	visible = false
	if _done:
		return
	from = Vector2i(a[1].to_int(), a[2].to_int())
	to = Vector2i(a[3].to_int(), a[4].to_int()) if kind == "line" else from


## Called each frame with whether the player can act now and whether they already have.
func tick(delta: float, can_act: bool, has_acted: bool) -> void:
	if _done or has_acted:
		_done = true
		visible = false
		return
	if not can_act:
		visible = false
		return
	_idle += delta
	visible = _idle >= WAIT
	if visible:
		queue_redraw()


func _draw() -> void:
	var t := fmod(_idle - WAIT, LOOP)
	var k := clampf((t - MOVE_FROM) / (MOVE_TO - MOVE_FROM), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var alpha := clampf(t / FADE, 0.0, 1.0) * clampf((LOOP - t) / FADE, 0.0, 1.0)
	if kind == "line":
		_draw_line_hint(t, k, alpha)
	else:
		_draw_click_hint(t, k, alpha)


func _draw_line_hint(t: float, k: float, alpha: float) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	var reached := roundi(k * steps) if t >= MOVE_FROM else -1
	for i in reached + 1:
		_draw_dotted_cell(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / maxi(steps, 1)).round()), alpha, true)
	var p := _cell_center(from).lerp(_cell_center(to), k).round()
	var down := t >= MOVE_FROM - 0.1 and t <= MOVE_TO + 0.1
	_draw_cursor(p + (Vector2(0, 1) if down else Vector2.ZERO), alpha)
	if down:
		draw_arc(p, 5.0, 0.0, TAU, 12, Color(LEFT_RING, 0.7 * alpha), 1.0)
	_draw_label(_cell_center(from) + Vector2(-8, -20), "Hold and drag", alpha)


func _draw_click_hint(t: float, k: float, alpha: float) -> void:
	var target := _cell_center(from)
	_draw_dotted_cell(from, alpha, false)
	var p := (target + APPROACH).lerp(target, k).round()
	var since := t - MOVE_TO
	var right := kind == "pick"
	_draw_cursor(p + (Vector2(0, 1) if since >= 0.0 and since < 0.25 else Vector2.ZERO), alpha)
	if since >= 0.0:
		var ring := clampf(since / 0.5, 0.0, 1.0)
		draw_arc(target, 4.0 + ring * 8.0, 0.0, TAU, 16, Color(RIGHT_RING if right else LEFT_RING, (1.0 - ring) * alpha), 1.0)
	var text := "Right-click to pick it up" if right else "Press 2 for the Eraser, then click"
	_draw_label(target + Vector2(-8, -24), text, alpha)


func _draw_dotted_cell(c: Vector2i, alpha: float, fill: bool) -> void:
	var r := Rect2(Vector2(c * CanvasModel.CELL), Vector2(CanvasModel.CELL, CanvasModel.CELL))
	var dot := DOT
	dot.a *= alpha
	for j in 4:
		draw_rect(Rect2(r.position + Vector2(1 + j * 4, 1), Vector2(2, 1)), dot)
		draw_rect(Rect2(r.position + Vector2(1 + j * 4, 14), Vector2(2, 1)), dot)
		draw_rect(Rect2(r.position + Vector2(1, 1 + j * 4), Vector2(1, 2)), dot)
		draw_rect(Rect2(r.position + Vector2(14, 1 + j * 4), Vector2(1, 2)), dot)
	if fill:
		draw_rect(r.grow(-5), dot)


## A small yellow note with the hint text, kept inside the canvas.
func _draw_label(at: Vector2, text: String, alpha: float) -> void:
	var w := PixelFont.width(text) + 6
	var x := clampf(at.x, 2.0, CanvasModel.W * CanvasModel.CELL - w - 2.0)
	var y := maxf(at.y, 2.0)
	var box := Rect2(x, y, w, 11)
	draw_rect(box, Color(0.14, 0.13, 0.18, 0.8 * alpha))
	draw_rect(box.grow(-1), Color(1.0, 0.96, 0.7, 0.92 * alpha))
	PixelFont.draw(self, box.position + Vector2(3, 2), text, Color(0.14, 0.13, 0.18, alpha))


func _cell_center(c: Vector2i) -> Vector2:
	return Vector2(c * CanvasModel.CELL) + Vector2(8, 8)


func _draw_cursor(p: Vector2, alpha: float) -> void:
	var arrow := PackedVector2Array([p, p + Vector2(0, 11), p + Vector2(3, 8), p + Vector2(5, 12),
			p + Vector2(7, 11), p + Vector2(5, 7), p + Vector2(9, 7)])
	draw_colored_polygon(arrow, Color(1, 1, 1, 0.85 * alpha))
	draw_polyline(arrow + PackedVector2Array([p]), Color(0, 0, 0, 0.85 * alpha), 1.0)
