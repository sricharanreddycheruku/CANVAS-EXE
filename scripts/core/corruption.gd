class_name Corruption
extends RefCounted
## The Glitch's rules, pure logic so the tests can run them headless.
## On every tick, corruption pixels and the Glitch core spread into the pixels next to them. They eat
## paper, ink, springs and hot pixels; water, locked pixels and the goal stop them. Hot red pixels
## burn away any core pixel they touch, right away, so the Glitch's health is the core left on screen.

## Seconds between spreads when a level doesn't set `corrupt:`.
const DEFAULT_EVERY := 2.0
## The core spreads faster as it shrinks: at no core left the interval is this fraction.
const ENRAGE := 0.5

var every := DEFAULT_EVERY
var core_start := 0
## Quiet seconds at the start of a level before the first spread.
const START_DELAY := 3.0

var _timer := 0.0


func _init(p_every := DEFAULT_EVERY, p_core_start := 0) -> void:
	every = p_every
	core_start = p_core_start
	# Plain corruption gives the player a moment before it starts to creep.
	if core_start <= 0:
		_timer = -START_DELAY


static func can_eat(m: int) -> bool:
	return m == Mat.PAPER or m == Mat.BLACK or m == Mat.GREEN or m == Mat.RED or m == Mat.YELLOW


static func spreads(m: int) -> bool:
	return m == Mat.GLITCH or m == Mat.CORE


## True if the level has anything that spreads, so the game only ticks levels that need it.
static func level_has_glitch(model: CanvasModel) -> bool:
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if spreads(model.get_cell(Vector2i(x, y))):
				return true
	return false


static func count_core(model: CanvasModel) -> int:
	var n := 0
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if model.get_cell(Vector2i(x, y)) == Mat.CORE:
				n += 1
	return n


## Seconds until the next spread, shorter as the core shrinks (the Glitch gets angry).
func interval(model: CanvasModel) -> float:
	if core_start <= 0:
		return every
	var left := float(count_core(model)) / core_start
	return every * lerpf(ENRAGE, 1.0, left)


## Advances the spread timer by `dt`. Returns the cells that turned into corruption this call.
func tick(model: CanvasModel, dt: float, goal: Vector2i) -> Array[Vector2i]:
	_timer += dt
	if _timer < interval(model):
		return [] as Array[Vector2i]
	_timer = 0.0
	return spread(model, goal)


## One spread step: every pixel next to corruption or core that can be eaten becomes corruption.
static func spread(model: CanvasModel, goal: Vector2i) -> Array[Vector2i]:
	var eaten: Array[Vector2i] = []
	var seen := {}
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			if not spreads(model.get_cell(c)):
				continue
			for dir in CanvasModel.DIRECTIONS:
				var n: Vector2i = c + dir
				if model.in_bounds(n) and n != goal and not seen.has(n) and can_eat(model.get_cell(n)):
					seen[n] = true
					eaten.append(n)
	if not eaten.is_empty():
		var mats: Array[int] = []
		mats.resize(eaten.size())
		mats.fill(Mat.GLITCH)
		model.set_cells(eaten, mats)
	return eaten


## Burns away every core pixel touching a hot red pixel. Returns the burnt cells.
static func burn(model: CanvasModel) -> Array[Vector2i]:
	var burnt: Array[Vector2i] = []
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			var c := Vector2i(x, y)
			if model.get_cell(c) != Mat.CORE:
				continue
			for dir in CanvasModel.DIRECTIONS:
				if model.get_cell(c + dir) == Mat.RED:
					burnt.append(c)
					break
	if not burnt.is_empty():
		var mats: Array[int] = []
		mats.resize(burnt.size())
		mats.fill(Mat.PAPER)
		model.set_cells(burnt, mats)
	return burnt
