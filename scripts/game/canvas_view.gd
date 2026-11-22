class_name CanvasView
extends Node2D
## Draws the canvas: the paper and a world backdrop behind it, the pixels with their material patterns,
## a faint editor grid, and a light animated layer on top (water waves, heat over red, power along wires).
## Each material has its own pattern as well as its colour, so colour-blind players can read it.
## Locked pixels are drawn as the original drawing's ground in each world's style, always with the
## same faint hatching so they read as "locked" everywhere. Drawing only: collision lives in CanvasModel.

const GRID_COLOR := Color(0, 0, 0, 0.07)
const RED_SPARK := Color("#ff9a76")
const WAVE := Color("#d8ecff")
const PULSE := Color("#fffbe6")

## Paper colour per world (0 = menus and title).
const PAPERS = [Color("#f6f1e4"), Color("#f7f2e3"), Color("#ebe1cd"), Color("#eef0f3"), Color("#120e26")]
## The Glitch world is dark, so its grid is light and its black ink gets a bright edge.
const GRID_DARK := Color(0.62, 0.5, 1.0, 0.09)
const INK_EDGE := Color("#b9a8ff")
const INK_BODY := Color("#2f2b4e")
const GLITCH_EDGE := Color("#ff3df2")
const GLOW_NEON = [Color(1.0, 0.24, 0.95), Color(0.25, 0.9, 1.0), Color(0.75, 0.55, 1.0)]
## Ground colours per world: body, hatch, light edge, dark edge, accent (+ two accent shades).
## World 0 uses the plain locked look.
const TERRAIN = [
	[],
	[Color("#a89c88"), Color("#9a8e7a"), Color("#c8bda8"), Color("#403628"), Color("#3f9f2c"), Color("#2f7d1f"), Color("#86d65c")],
	[Color("#8a837c"), Color("#7d766f"), Color("#ada59c"), Color("#322e2b"), Color("#22c4de"), Color("#1789a3"), Color("#c4f7ff")],
	[Color("#9aa3b5"), Color("#8e97a9"), Color("#cbd2df"), Color("#3a4254"), Color("#e8683a")],
	[Color("#0b0918"), Color("#171230"), Color("#6e4fd8"), Color("#c26bff"), Color("#ff3df2")],
]
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)


## A child node that draws with a callable, so the backdrop and the animated layer can redraw every
## frame while the pixels themselves only redraw when the canvas changes.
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

## The owner's faint pencil drawing for this level (Sketches), drawn over the backdrop. Null in menus.
var sketch: Texture2D:
	set(value):
		sketch = value
		if _back:
			_back.queue_redraw()

var _time := 0.0
var _back: PaintLayer
var _front: PaintLayer


func _ready() -> void:
	_back = PaintLayer.new()
	_back.show_behind_parent = true
	_back.painter = _draw_back
	add_child(_back)
	_front = PaintLayer.new()
	_front.painter = _draw_front
	add_child(_front)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_back.queue_redraw()
	_front.queue_redraw()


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
			ci.draw_rect(Rect2(origin + Vector2(3, 2), Vector2(2, 2)), RED_SPARK)
			ci.draw_rect(Rect2(origin + Vector2(11, 11), Vector2(2, 2)), RED_SPARK)
		Mat.GREEN:
			for p in [Vector2(3, 10), Vector2(5, 8), Vector2(7, 6), Vector2(9, 8), Vector2(11, 10)]:
				ci.draw_rect(Rect2(origin + p, Vector2(2, 2)), shade)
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


func _on_model_changed(_cells: Array) -> void:
	queue_redraw()


func _draw() -> void:
	var size := Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			var m := model.get_cell(c)
			if m == Mat.PAPER:
				continue
			var at := Vector2(c * CanvasModel.CELL)
			if m == Mat.LOCKED and world > 0:
				_draw_ground(c, at)
			else:
				draw_cell(self, at, m, model.powered.has(c) or model.open_doors.has(c))
				if world == 4:
					_draw_neon_edge(c, at, m)
	var grid := GRID_DARK if world == 4 else GRID_COLOR
	for x in range(1, CanvasModel.W):
		draw_rect(Rect2(x * CanvasModel.CELL, 0, 1, size.y), grid)
	for y in range(1, CanvasModel.H):
		draw_rect(Rect2(0, y * CanvasModel.CELL, size.x, 1), grid)


## On the dark paper of the Glitch world black ink is lightened and edged in lavender, and
## corruption is edged in neon, so both still read against the paper. Edges only where the
## neighbouring pixel is something else.
func _draw_neon_edge(c: Vector2i, at: Vector2, m: int) -> void:
	var edge: Color
	if m == Mat.BLACK:
		_dot(at, 0, 0, 16, 16, INK_BODY)
		_dot(at, 2, 2, 2, 2, Mat.shade(m))
		edge = INK_EDGE
	elif m == Mat.GLITCH:
		edge = GLITCH_EDGE
	else:
		return
	for side in [[UP, Rect2i(0, 0, 16, 2)], [DOWN, Rect2i(0, 14, 16, 2)], [LEFT, Rect2i(0, 0, 2, 16)], [RIGHT, Rect2i(14, 0, 2, 16)]]:
		if model.get_cell(c + side[0]) != m:
			var r: Rect2i = side[1]
			_dot(at, r.position.x, r.position.y, r.size.x, r.size.y, edge)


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
			# A bevelled block with a rivet.
			_dot(at, 0, 0, 16, 2, light)
			_dot(at, 0, 0, 2, 16, light)
			_dot(at, 0, 14, 16, 2, dark)
			_dot(at, 14, 0, 2, 16, dark)
			_dot(at, 6, 6, 4, 4, hatch)
			_dot(at, 6, 6, 2, 2, accent)
		4:
			if h % 4 == 0:
				var py := 2 + (h >> 4) % 6 * 2
				_dot(at, 2 + (h >> 7) % 3 * 2, py, 6 + (h >> 9) % 3 * 2, 2, Color(accent, 0.55))
			for py in range(1, 16, 4):
				_dot(at, 0, py, 16, 1, Color(light, 0.2))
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


## Behind the pixels: the paper, then a pale picture for the world with a little slow motion.
## It stays faint so it never reads as part of the level.
func _draw_back(ci: CanvasItem) -> void:
	var size := Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL
	_back_rect(ci, Rect2(Vector2.ZERO, size), PAPERS[world])
	match world:
		1:
			# Hills: a sun, two rows of rolling hills and drifting blocky clouds.
			_back_rect(ci, Rect2(430, 22, 28, 28), Color(1.0, 0.8, 0.3, 0.22))
			_back_rect(ci, Rect2(426, 26, 36, 20), Color(1.0, 0.8, 0.3, 0.22))
			for x in range(0, int(size.x), 4):
				var far := 70.0 + 22.0 * sin(x * 0.013 + 0.5) + 8.0 * sin(x * 0.041)
				_back_rect(ci, Rect2(x, size.y - far, 4, far), Color(0.45, 0.62, 0.78, 0.13))
				var near := 40.0 + 18.0 * sin(x * 0.02) + 10.0 * sin(x * 0.051 + 1.3)
				_back_rect(ci, Rect2(x, size.y - near, 4, near), Color(0.35, 0.62, 0.32, 0.16))
			var drift := _time * 5.0
			for i in 4:
				var cx := fposmod(40.0 + i * 150.0 + drift * (1.0 + i * 0.3), size.x + 80.0) - 60.0
				var c := Vector2(roundf(cx / 2.0) * 2.0, 18.0 + (i * 37) % 50)
				for r in [Rect2(0, 8, 48, 12), Rect2(10, 0, 26, 10), Rect2(30, 4, 12, 6)]:
					_back_rect(ci, Rect2(c + r.position, r.size), Color(0.45, 0.6, 0.9, 0.16))
		2:
			# Caves: stalactites, stalagmites, and dust drifting slowly up.
			var ink := Color(0.28, 0.22, 0.18, 0.14)
			for x in range(8, int(size.x), 36):
				var h := 18 + (x * 7) % 34
				for step in range(0, h, 4):
					var w := 12.0 * (1.0 - float(step) / h)
					_back_rect(ci, Rect2(roundf(x - w / 2.0), step, roundf(w), 4), ink)
			for x in range(26, int(size.x), 52):
				var h := 14 + (x * 11) % 26
				for step in range(0, h, 4):
					var w := 14.0 * (1.0 - float(step) / h)
					_back_rect(ci, Rect2(roundf(x - w / 2.0), size.y - step - 4, roundf(w), 4), ink)
			for i in 28:
				var y := fposmod((i * 53) - _time * (4.0 + i % 5), size.y)
				var x := (i * 97) % int(size.x) + 6.0 * sin(_time * 0.7 + i)
				_back_rect(ci, Rect2(roundf(x / 2.0) * 2.0, roundf(y / 2.0) * 2.0, 2, 2), Color(0.55, 0.45, 0.3, 0.3))
		3:
			# Blocks: a wall of big bevelled blocks, a nod to block-building games.
			var block := CanvasModel.CELL * 2
			for by in range(0, int(size.y), block):
				var shift := (by / block) % 2 * block / 2
				for bx in range(-block, int(size.x), block):
					var r := Rect2(bx + shift + 1, by + 1, block - 2, block - 2)
					_back_rect(ci, Rect2(r.position, Vector2(r.size.x, 2)), Color(1, 1, 1, 0.5))
					_back_rect(ci, Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x, 2)), Color(0.3, 0.35, 0.5, 0.12))
					_back_rect(ci, Rect2(r.position + Vector2(r.size.x - 2, 0), Vector2(2, r.size.y)), Color(0.3, 0.35, 0.5, 0.12))
		4:
			_draw_glitch_back(ci, size)
	if sketch != null:
		ci.draw_texture(sketch, Vector2.ZERO)


## The Glitch world: dark paper with faint scanlines, a slow bright band rolling down, ghost
## windows that flicker, and torn rows and static that jump every few frames.
func _draw_glitch_back(ci: CanvasItem, size: Vector2) -> void:
	for y in range(0, int(size.y), 4):
		_back_rect(ci, Rect2(0, y, size.x, 1), Color(0.6, 0.4, 1.0, 0.05))
	var band := fposmod(_time * 28.0, size.y + 60.0) - 30.0
	_back_rect(ci, Rect2(0, band, size.x, 24), Color(0.5, 0.25, 0.9, 0.05))
	_back_rect(ci, Rect2(0, band + 24, size.x, 2), Color(0.85, 0.5, 1.0, 0.12))
	var tick := int(_time * 5.0)
	for i in 9:
		var hh := absi(hash(Vector2i(i + 40, tick / 6)))
		var r := Rect2((hh % 24) * 20.0, ((hh >> 5) % 14) * 20.0, 40.0, 20.0)
		if (hh >> 9) % 3 != 0:
			_back_rect(ci, r, Color(0.45, 0.2, 0.85, 0.07))
			_back_rect(ci, Rect2(r.position, Vector2(r.size.x, 2)), Color(0.8, 0.5, 1.0, 0.12))
	for i in 8:
		var hh := absi(hash(Vector2i(i, tick / (2 + i % 3))))
		var y := (hh >> 4) % int(size.y)
		var w := 40 + (hh >> 8) % 80
		var x := hh % int(size.x)
		var col: Color = GLOW_NEON[i % 2]
		_back_rect(ci, Rect2(x, y, w, 2 + i % 2 * 2), Color(col, 0.2))
		_back_rect(ci, Rect2(x, y, w, 1), Color(col, 0.35))
		_back_rect(ci, Rect2(x + 4, y + 3, w, 1), Color(GLOW_NEON[(i + 1) % 2], 0.18))
	var spark := int(_time * 12.0)
	for i in 36:
		var hh := absi(hash(Vector3i(i, spark / (1 + i % 3), 7)))
		var col: Color = GLOW_NEON[hh % 3]
		_back_rect(ci, Rect2((hh >> 3) % int(size.x / 2.0) * 2, (hh >> 12) % int(size.y / 2.0) * 2, 2, 2), Color(col, 0.35))


## Backdrop shapes that drift past the canvas edge are cut there, so they never spill onto the frame.
func _back_rect(ci: CanvasItem, r: Rect2, color: Color) -> void:
	var cut := r.intersection(Rect2(Vector2.ZERO, Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL))
	if cut.has_area():
		ci.draw_rect(cut, color)


## On top of the pixels: waves on water, heat over red pixels, and pulses running along powered wire.
func _draw_front(ci: CanvasItem) -> void:
	if model == null:
		return
	var frame := int(_time * 8.0)
	if world == 4:
		_draw_vignette(ci)
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			var m := model.get_cell(c)
			var at := Vector2(c * CanvasModel.CELL)
			match m:
				Mat.BLUE:
					if model.get_cell(c + UP) != Mat.BLUE:
						for i in 8:
							var lift := 0 if sin(_time * 3.0 + (x * 8 + i) * 0.7) > 0.3 else 2
							ci.draw_rect(Rect2(at + Vector2(i * 2, lift), Vector2(2, 2)), WAVE)
				Mat.RED:
					var hh := absi(hash(Vector3i(x, y, frame / 2)))
					ci.draw_rect(Rect2(at + Vector2((hh % 7) * 2, ((hh >> 3) % 7) * 2), Vector2(2, 2)), RED_SPARK)
					if y > 0 and model.get_cell(c + UP) == Mat.PAPER:
						var rise := fmod(_time * 9.0 + (hh >> 6) % 3 + x * 3.7, 12.0)
						var heat := Color(RED_SPARK, 0.55 * (1.0 - rise / 12.0))
						ci.draw_rect(Rect2(at + Vector2(4 + (x * 6) % 8, -2.0 - roundf(rise / 2.0) * 2.0), Vector2(2, 2)), heat)
				Mat.YELLOW:
					if model.powered.has(c) and (frame + x + y) % 4 == 0:
						ci.draw_rect(Rect2(at + Vector2(5, 5), Vector2(6, 6)), PULSE)


## Dark stepped rings closing in from the canvas edge, the moody frame of the Glitch world.
func _draw_vignette(ci: CanvasItem) -> void:
	var size := Vector2(CanvasModel.W, CanvasModel.H) * CanvasModel.CELL
	for i in 6:
		var w := 8.0 * (i + 1)
		var col := Color(0.02, 0.0, 0.08, 0.1)
		ci.draw_rect(Rect2(0, 0, size.x, w), col)
		ci.draw_rect(Rect2(0, size.y - w, size.x, w), col)
		ci.draw_rect(Rect2(0, w - 8.0, w, size.y - 2.0 * w + 16.0), col)
		ci.draw_rect(Rect2(size.x - w, w - 8.0, w, size.y - 2.0 * w + 16.0), col)
