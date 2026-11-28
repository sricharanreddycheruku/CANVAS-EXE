class_name FxLayer
extends Node2D
## Short-lived effects: an outline that pops out of each pixel you change,
## little pixel bits that fly apart (when Pip shatters, or on a save),
## and a sprite tearing apart into glitchy rows (when Pip dies).

const POP_TIME := 0.18
const BIT_GRAVITY := 520.0
const TEAR_TIME := 0.45
const TEAR_TINTS = [Color("#c88ab8"), Color("#8ab8c4")]

var _pops: Array = []
var _bits: Array = []
var _tears: Array = []
var _drops: Array = []
## Short words (a death cause) that float up and fade; they outlive clear() so a restart doesn't cut them.
var _words: Array = []
const WORD_TIME := 0.6
## A full-canvas flash that fades out (the save moment).
var _flash := 0.0
var _flash_time := 1.0
var _flash_color := Color.WHITE
## Ink drops fly along an arc for this long before landing in the meter.
const DROP_TIME := 0.55


func pop(cell: Vector2i, color: Color, delay := 0.0) -> void:
	_pops.append({"cell": cell, "color": color, "t": -delay})


func burst(center: Vector2, colors: Array, count := 28, speed := 150.0) -> void:
	for i in count:
		var angle := randf() * TAU
		var velocity := Vector2.from_angle(angle) * speed * randf_range(0.4, 1.0) + Vector2(0, -60)
		_bits.append({
			"pos": center,
			"vel": velocity,
			"color": colors[i % colors.size()],
			"life": randf_range(0.5, 0.9),
		})


func flash(color: Color, time := 0.25) -> void:
	_flash_color = color
	_flash = time
	_flash_time = time


## Tears a sprite apart: rows slide sideways, split into glitch colours and fade out.
func dissolve(pos: Vector2, rows: Array, colors: Dictionary, flip := false) -> void:
	_tears.append({"pos": pos.round(), "rows": rows, "colors": colors, "flip": flip, "t": 0.0})


## Ink drops fly from `from` (local position) to `to`, e.g. into the ink meter on a refund.
func ink_drops(from: Vector2, to: Vector2, count: int, delay := 0.0) -> void:
	for i in count:
		_drops.append({"from": from + Vector2(randf_range(-4, 4), randf_range(-4, 4)), "to": to,
				"lift": randf_range(8.0, 22.0), "t": -delay - i * 0.035})


## Floats `text` up from `pos` (local, centre of the text) and fades it out.
func word(text: String, pos: Vector2) -> void:
	_words.append({"text": text, "pos": pos, "t": 0.0})


func clear() -> void:
	_drops.clear()
	_pops.clear()
	_bits.clear()
	_tears.clear()
	_flash = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _pops.is_empty() and _bits.is_empty() and _tears.is_empty() and _drops.is_empty() and _words.is_empty() and _flash <= 0.0:
		return
	_flash = maxf(_flash - delta, 0.0)
	for d in _drops:
		d.t += delta
	_drops = _drops.filter(func(d): return d.t < DROP_TIME)
	for t in _tears:
		t.t += delta
	_tears = _tears.filter(func(t): return t.t < TEAR_TIME)
	for w in _words:
		w.t += delta
	_words = _words.filter(func(w): return w.t < WORD_TIME)
	for p in _pops:
		p.t += delta
	_pops = _pops.filter(func(p): return p.t < POP_TIME)
	for b in _bits:
		b.vel.y += BIT_GRAVITY * delta
		b.pos += b.vel * delta
		b.life -= delta
	var area := Rect2(Vector2.ZERO, Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL)
	_bits = _bits.filter(func(b): return b.life > 0.0 and area.has_point(b.pos))
	queue_redraw()


func _draw() -> void:
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL),
				Color(_flash_color, 0.3 * _flash / _flash_time))
	for t in _tears:
		_draw_tear(t)
	for p in _pops:
		if p.t < 0.0:
			continue
		var k: float = p.t / POP_TIME
		var r := CanvasModel.cell_rect(p.cell).grow(1.0 + 4.0 * k)
		Px.outline(self, r, Color(p.color, 1.0 - k))
	for d in _drops:
		if d.t < 0.0:
			continue
		var k: float = d.t / DROP_TIME
		var e := k * k * (3.0 - 2.0 * k)
		var from: Vector2 = d.from
		var pos := from.lerp(d.to, e) + Vector2(0, -d.lift * sin(k * PI))
		var p := pos.floor()
		draw_rect(Rect2(p - Vector2(2, 3), Vector2(5, 7)), Color.WHITE)
		draw_rect(Rect2(p - Vector2(1, 2), Vector2(3, 5)), Mat.color(Mat.BLACK))
		draw_rect(Rect2(p - Vector2(0, 3), Vector2(1, 1)), Mat.color(Mat.BLACK))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(1, 1)), Color.WHITE)
	for w in _words:
		var k: float = w.t / WORD_TIME
		var at: Vector2 = w.pos - Vector2(0, 6.0 + 18.0 * k)
		var half := PixelFont.width(w.text, 2) / 2.0
		var x := clampf(at.x, half + 2.0, CanvasModel.W * CanvasModel.CELL - half - 2.0)
		PixelFont.draw_centered(self, x + 1, at.y + 1, w.text, Color(Px.SHADOW, 1.0 - k), 2)
		PixelFont.draw_centered(self, x, at.y, w.text, Color(Mat.color(Mat.RED), 1.0 - k), 2)
	for b in _bits:
		var pos: Vector2 = b.pos
		draw_rect(Rect2(pos.floor(), Vector2(2, 2)), Color(b.color, clampf(b.life * 2.0, 0.0, 1.0)))


func _draw_tear(t: Dictionary) -> void:
	var k: float = t.t / TEAR_TIME
	var rows: Array = t.rows
	for y in rows.size():
		var row: String = rows[y]
		# Each row slips sideways by a random amount that grows as the sprite falls apart.
		var shift := roundf(randf_range(-1.0, 1.0) * k * 8.0)
		var tint: Color = TEAR_TINTS[y % 2]
		for x in row.length():
			var col = t.colors.get(row[x])
			if col == null or randf() < k * 0.8:
				continue
			var dx: int = (row.length() - 1 - x) if t.flip else x
			var at := Vector2(t.pos.x + dx + shift, t.pos.y + y - k * 6.0)
			draw_rect(Rect2(at + Vector2(-1 - k * 3.0, 0), Vector2.ONE), Color(tint, (1.0 - k) * 0.7))
			draw_rect(Rect2(at, Vector2.ONE), Color(col, 1.0 - k))
