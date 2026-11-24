class_name CanvasView
extends Node2D
## Draws the canvas: the paper, the pixels with their material patterns,
## a faint editor grid, and a light animated layer on top (water waves, heat over red, power along wires).
## Each material has its own pattern as well as its colour, so colour-blind players can read it.
## Locked pixels are drawn as the original drawing's ground in each world's style, always with the
## same faint hatching so they read as "locked" everywhere. Drawing only: collision lives in CanvasModel.

const GRID_COLOR := Color(0, 0, 0, 0.07)
const RED_SPARK := Color("#f4a488")
const WAVE := Color("#d8ecff")
const PULSE := Color("#fffbe6")

## Paper colour per world (0 = menus and title).
const PAPERS = [Color("#f6f1e4"), Color("#f7f2e3"), Color("#ebe1cd"), Color("#eef0f3"), Color("#ebe8f0")]
## Corruption in the Glitch world keeps its dark body and gets one lavender edge.
const GLITCH_EDGE := Color("#c86be0")
## Ground colours per world: body, hatch, light edge, dark edge, accent (+ two accent shades).
## World 0 uses the plain locked look.
const TERRAIN = [
	[],
	[Color("#a89c88"), Color("#9a8e7a"), Color("#c8bda8"), Color("#5e5242"), Color("#6d9a4c"), Color("#527a3d"), Color("#a6c983")],
	[Color("#8a837c"), Color("#7d766f"), Color("#ada59c"), Color("#4f4944"), Color("#6aa6b2"), Color("#4e8590"), Color("#c3e1e6")],
	[Color("#9aa3b5"), Color("#8e97a9"), Color("#cbd2df"), Color("#5b6378"), Color("#7d89a8")],
	[Color("#8b85a0"), Color("#7e7894"), Color("#c9c4d6"), Color("#3b3652"), Color("#a8789f")],
]
## A drop: open paper that runs down to the bottom edge of the canvas.
const PIT := Color("#cfc7b4")
const PIT_EDGE := Color("#8f8672")
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)


## A child node that draws with a callable, so the animated layer can redraw every frame while the
## pixels themselves only redraw when the canvas changes.
class PaintLayer extends Node2D:
	var painter: Callable

	func _draw() -> void:
		painter.call(self)


## Which world's look to use: 0 = menus, 1 Hills, 2 Caves, 3 Blocks, 4 Glitch.
var world := 0:
	set(value):
		world = value
		queue_redraw()
var model: CanvasModel:
	set(value):
		model = value
		model.changed.connect(_on_model_changed)
		queue_redraw()

var _time := 0.0
var _front: PaintLayer
## Edited cells that are growing in (or shrinking out): cell -> [age, material it replaced].
var _pops := {}
## What every cell held before its latest change, so a shrinking-out pixel can be drawn.
var _shadow := PackedByteArray()
var _before := {}
const POP_IN := 0.08
const POP_OUT := 0.1


func _ready() -> void:
	_front = PaintLayer.new()
	_front.painter = _draw_front
	add_child(_front)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_front.queue_redraw()
	if not _pops.is_empty():
		for c in _pops.keys():
			_pops[c][0] += delta
			if _pops[c][0] >= POP_OUT:
				_pops.erase(c)
		queue_redraw()


## Draws one 16x16 canvas pixel of material `m` at `origin` in its plain look (also used by the palette).
## `lit`: a wire carrying power, or a door standing open.
static func draw_cell(ci: CanvasItem, origin: Vector2, m: int, lit := false) -> void:
	var size := Vector2(CanvasModel.CELL, CanvasModel.CELL)
	if m == Mat.DOOR and lit:
		# An open door: just its frame, so you can see you can walk through.
		for i in range(0, 16, 4):
			ci.draw_rect(Rect2(origin + Vector2(i, 0), Vector2(2, 2)), Mat.color(m))
			ci.draw_rect(Rect2(origin + Vector2(i, 14), Vector2(2, 2)), Mat.color(m))
			ci.draw_rect(Rect2(origin + Vector2(0, i), Vector2(2, 2)), Mat.color(m))
			ci.draw_rect(Rect2(origin + Vector2(14, i), Vector2(2, 2)), Mat.color(m))
		return
	if m == Mat.YELLOW:
		# Wire: a cross on the paper, bright when it carries power.
		ci.draw_rect(Rect2(origin + Vector2(0, 5), Vector2(16, 6)), Mat.color(m) if lit else Mat.shade(m))
		ci.draw_rect(Rect2(origin + Vector2(5, 0), Vector2(6, 16)), Mat.color(m) if lit else Mat.shade(m))
		if lit:
			ci.draw_rect(Rect2(origin + Vector2(6, 6), Vector2(4, 4)), Color.WHITE)
		return
	ci.draw_rect(Rect2(origin, size), Mat.color(m))
	var shade := Mat.shade(m)
	match m:
		Mat.BLACK:
			ci.draw_rect(Rect2(origin + Vector2(2, 2), Vector2(2, 2)), shade)
		Mat.LOCKED:
			for py in range(0, 16, 2):
				for px in range(0, 16, 2):
					if ((px + py) >> 1) % 4 == 0:
						ci.draw_rect(Rect2(origin + Vector2(px, py), Vector2(2, 2)), shade)
		Mat.RED:
			for i in 8:
				ci.draw_rect(Rect2(origin + Vector2(i * 2, 6 if i % 2 == 0 else 8), Vector2(2, 2)), shade)
		Mat.GREEN:
			# A bold up arrow, so a spring reads by its shape and not by green alone.
			for row in [[6, 4, 2], [4, 8, 4], [2, 12, 6]]:
				ci.draw_rect(Rect2(origin + Vector2(row[0], row[2]), Vector2(row[1], 2)), shade)
			ci.draw_rect(Rect2(origin + Vector2(6, 8), Vector2(4, 6)), shade)
		Mat.BLUE:
			ci.draw_rect(Rect2(origin + Vector2(2, 4), Vector2(5, 1)), shade)
			ci.draw_rect(Rect2(origin + Vector2(9, 10), Vector2(5, 1)), shade)
		Mat.GLITCH:
			ci.draw_rect(Rect2(origin + Vector2(3, 3), Vector2(2, 2)), shade)
			ci.draw_rect(Rect2(origin + Vector2(10, 9), Vector2(2, 2)), shade)
		Mat.CORE:
			ci.draw_rect(Rect2(origin + Vector2(1, 1), Vector2(14, 14)), Mat.color(Mat.GLITCH))
			ci.draw_rect(Rect2(origin + Vector2(4, 4), Vector2(8, 8)), Mat.color(Mat.CORE))
		Mat.BATTERY:
			ci.draw_rect(Rect2(origin + Vector2(3, 7), Vector2(10, 2)), shade)
			ci.draw_rect(Rect2(origin + Vector2(7, 3), Vector2(2, 10)), shade)
		Mat.DOOR:
			for x in [3, 7, 11]:
				ci.draw_rect(Rect2(origin + Vector2(x, 1), Vector2(2, 14)), shade)
			ci.draw_rect(Rect2(origin + Vector2(11, 7), Vector2(2, 2)), Mat.color(Mat.YELLOW))


func _on_model_changed(cells: Array) -> void:
	if _shadow.size() != CanvasModel.W * CanvasModel.H or cells.is_empty() or cells.size() > 64:
		_shadow.resize(CanvasModel.W * CanvasModel.H)
		for i in _shadow.size():
			_shadow[i] = model.get_cell(Vector2i(i % CanvasModel.W, i / CanvasModel.W))
		_before.clear()
		_pops.clear()
	else:
		for c in cells:
			_before[c] = _shadow[c.y * CanvasModel.W + c.x]
			_shadow[c.y * CanvasModel.W + c.x] = model.get_cell(c)
	queue_redraw()


## Called for the cells the player just edited: they grow in, or shrink out when erased or undone.
func pop(cells: Array) -> void:
	for c in cells:
		_pops[c] = [0.0, _before.get(c, Mat.PAPER)]
	queue_redraw()


func _draw() -> void:
	var size := Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL
	draw_rect(Rect2(Vector2.ZERO, size), PAPERS[world])
	_draw_pits()
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			var m := model.get_cell(c)
			if m == Mat.PAPER or _pops.has(c):
				continue
			var at := Vector2(c * CanvasModel.CELL)
			if m == Mat.LOCKED and world > 0:
				_draw_ground(c, at)
			else:
				draw_cell(self, at, m, model.powered.has(c) or model.open_doors.has(c))
				if world == 4 and m == Mat.GLITCH:
					_draw_glitch_edge(c, at)
	_draw_pops()
	var grid := GRID_COLOR
	for x in range(1, CanvasModel.W):
		draw_rect(Rect2(x * CanvasModel.CELL, 0, 1, size.y), grid)
	for y in range(1, CanvasModel.H):
		draw_rect(Rect2(0, y * CanvasModel.CELL, size.x, 1), grid)


## Edited pixels scale from small to full size; erased ones shrink away.
func _draw_pops() -> void:
	for c in _pops:
		var age: float = _pops[c][0]
		var m := model.get_cell(c)
		var scale := 1.0
		if m == Mat.PAPER:
			m = _pops[c][1]
			scale = 1.0 - age / POP_OUT
		else:
			scale = lerpf(0.3, 1.0, minf(age / POP_IN, 1.0))
		if m == Mat.PAPER or m == Mat.LOCKED or scale <= 0.0:
			continue
		var half := CanvasModel.CELL / 2.0
		draw_set_transform(Vector2(c * CanvasModel.CELL) + Vector2(half, half), 0.0, Vector2(scale, scale))
		draw_cell(self, Vector2(-half, -half), m, model.powered.has(c) or model.open_doors.has(c))
	draw_set_transform(Vector2.ZERO)


## Paper columns that fall off the bottom of the canvas are shaded below the surrounding ground
## line, so a gap reads as a drop and the sky above stays plain paper.
func _draw_pits() -> void:
	if world == 0:
		return
	var last := CanvasModel.H - 1
	var pit := []
	var tops := []
	for x in CanvasModel.W:
		var paper := model.get_cell(Vector2i(x, last)) == Mat.PAPER
		var y := last
		while y >= 0 and (model.get_cell(Vector2i(x, y)) == Mat.PAPER) == paper:
			y -= 1
		pit.append(paper)
		tops.append(y + 1)
	for x in CanvasModel.W:
		if not pit[x]:
			continue
		var top := maxi(tops[x], _pit_surface(pit, tops, x)) * CanvasModel.CELL
		draw_rect(Rect2(x * CanvasModel.CELL, top, CanvasModel.CELL, size_y() - top), PIT)
		draw_rect(Rect2(x * CanvasModel.CELL, size_y() - 3, CanvasModel.CELL, 3), PIT_EDGE)


## The row where the ground beside a gap starts: the lower of its two sides' tops.
func _pit_surface(pit: Array, tops: Array, x: int) -> int:
	var row := 0
	for dir in [-1, 1]:
		var n: int = x + dir
		while n >= 0 and n < CanvasModel.W and pit[n]:
			n += dir
		if n >= 0 and n < CanvasModel.W:
			row = maxi(row, tops[n])
	return row


func size_y() -> float:
	return CanvasModel.H * CanvasModel.CELL


## In the Glitch world corruption gets a lavender edge, only where the neighbouring pixel is
## something else.
func _draw_glitch_edge(c: Vector2i, at: Vector2) -> void:
	for side in [[UP, Rect2i(0, 0, 16, 2)], [DOWN, Rect2i(0, 14, 16, 2)], [LEFT, Rect2i(0, 0, 2, 16)], [RIGHT, Rect2i(14, 0, 2, 16)]]:
		if model.get_cell(c + side[0]) != Mat.GLITCH:
			var r: Rect2i = side[1]
			_dot(at, r.position.x, r.position.y, r.size.x, r.size.y, GLITCH_EDGE)


## True where the ground continues: a locked pixel, or the edge of the canvas.
func _is_ground(c: Vector2i) -> bool:
	return not model.in_bounds(c) or model.get_cell(c) == Mat.LOCKED


## A small rectangle inside the pixel at `at`, in canvas units.
func _dot(at: Vector2, x: int, y: int, w: int, h: int, col: Color) -> void:
	draw_rect(Rect2(at + Vector2(x, y), Vector2(w, h)), col)


## A locked pixel drawn as the ground of the original drawing in this world's style.
func _draw_ground(c: Vector2i, at: Vector2) -> void:
	var t: Array = TERRAIN[world]
	var body: Color = t[0]
	var hatch: Color = t[1]
	var light: Color = t[2]
	var dark: Color = t[3]
	var accent: Color = t[4]
	var h := absi(hash(c))
	var up_open := not _is_ground(c + UP)
	var down_open := not _is_ground(c + DOWN)
	var left_open := not _is_ground(c + LEFT)
	var right_open := not _is_ground(c + RIGHT)
	draw_rect(Rect2(at, Vector2(CanvasModel.CELL, CanvasModel.CELL)), body)
	# The shared locked mark: faint diagonal hatching, continuous across neighbouring pixels.
	for py in range(0, 16, 2):
		for px in range(0, 16, 2):
			if ((px + py) >> 1) % 4 == 0:
				_dot(at, px, py, 2, 2, hatch)
	match world:
		1:
			if h % 4 == 0 and not up_open:
				# A pebble.
				var px := 2 + (h >> 3) % 5 * 2
				var py := 6 + (h >> 6) % 4 * 2
				_dot(at, px, py, 4, 2, dark)
				_dot(at, px, py - 2, 4, 2, light)
		2:
			if h % 11 == 0 and not up_open:
				# A cluster of three crystals growing out of the rock.
				var px := 4 + (h >> 4) % 3 * 2
				_dot(at, px, 4, 2, 8, accent)
				_dot(at, px + 2, 8, 2, 4, t[5])
				_dot(at, px - 2, 8, 2, 4, t[5])
				_dot(at, px, 4, 2, 2, t[6])
			elif h % 7 == 3:
				# A crack, leaning left or right.
				var lean := 1 if (h >> 5) & 1 else -1
				var cx := 6 + (h >> 6) % 3 * 2
				for i in 3:
					_dot(at, cx + i * 2 * lean, 4 + i * 2 + (h >> 8) % 2 * 2, 2, 2, dark)
		3:
			# A bevelled block.
			_dot(at, 0, 0, 16, 2, light)
			_dot(at, 0, 0, 2, 16, light)
			_dot(at, 0, 14, 16, 2, dark)
			_dot(at, 14, 0, 2, 16, dark)
		4:
			if h % 4 == 0:
				var py := 2 + (h >> 4) % 6 * 2
				_dot(at, 2 + (h >> 7) % 3 * 2, py, 6 + (h >> 9) % 3 * 2, 2, Color(accent, 0.55))
	# Outline where the ground meets anything else, so each shape reads like a drawn outline.
	if left_open:
		_dot(at, 0, 0, 2, 16, dark)
	if right_open:
		_dot(at, 14, 0, 2, 16, dark)
	if down_open:
		_dot(at, 0, 14, 16, 2, dark)
	if up_open:
		if world == 1:
			_draw_grass(at, h, t, left_open, right_open)
		else:
			_dot(at, 0, 0, 16, 2, dark)
			var x0 := 2 if left_open else 0
			var x1 := 14 if right_open else 16
			_dot(at, x0, 2, x1 - x0, 2, light)


func _draw_grass(at: Vector2, h: int, t: Array, left_open: bool, right_open: bool) -> void:
	var grass: Color = t[4]
	var deep: Color = t[5]
	var tip: Color = t[6]
	_dot(at, 0, 0, 16, 4, grass)
	# A ragged lower edge of darker blades.
	for i in 8:
		if (h >> i) & 1:
			_dot(at, i * 2, 4, 2, 2, deep)
	_dot(at, (h >> 9) % 7 * 2, 0, 2, 2, tip)
	if left_open:
		_dot(at, 0, 0, 2, 6, deep)
	if right_open:
		_dot(at, 14, 0, 2, 6, deep)


## True when none of the four neighbours has the same material.
func _lone(c: Vector2i, m: int) -> bool:
	for d in [UP, DOWN, LEFT, RIGHT]:
		if model.get_cell(c + d) == m:
			return false
	return true


## On top of the pixels: waves on water, heat over red pixels, and pulses running along powered wire.
func _draw_front(ci: CanvasItem) -> void:
	if model == null:
		return
	var frame := int(_time * 8.0)
	var spark := int(_time * 3.0)
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			var m := model.get_cell(c)
			var at := Vector2(c * CanvasModel.CELL)
			# A single coloured pixel is something to pick up with the Eyedropper: outline it.
			if (m == Mat.BLUE or m == Mat.GREEN or m == Mat.YELLOW or m == Mat.RED) and _lone(c, m):
				ci.draw_rect(Rect2(at, Vector2(16, 16)), Color(0.14, 0.13, 0.18, 0.6), false, 1.0)
			match m:
				Mat.BLUE:
					if model.get_cell(c + UP) != Mat.BLUE:
						for i in 8:
							var lift := 0 if sin(_time * 3.0 + (x * 8 + i) * 0.7) > 0.3 else 2
							ci.draw_rect(Rect2(at + Vector2(i * 2, lift), Vector2(2, 2)), WAVE)
				Mat.RED:
					var hh := absi(hash(Vector3i(x, y, spark)))
					ci.draw_rect(Rect2(at + Vector2((hh % 7) * 2, ((hh >> 3) % 7) * 2), Vector2(2, 2)), Color(RED_SPARK, 0.6))
					if y > 0 and model.get_cell(c + UP) == Mat.PAPER:
						var rise := fmod(_time * 9.0 + (hh >> 6) % 3 + x * 3.7, 12.0)
						var heat := Color(RED_SPARK, 0.55 * (1.0 - rise / 12.0))
						ci.draw_rect(Rect2(at + Vector2(4 + (x * 6) % 8, -2.0 - roundf(rise / 2.0) * 2.0), Vector2(2, 2)), heat)
				Mat.YELLOW:
					if model.powered.has(c) and (frame + x + y) % 4 == 0:
						ci.draw_rect(Rect2(at + Vector2(5, 5), Vector2(6, 6)), PULSE)
