class_name LevelRules
extends RefCounted
## Everything on the canvas that moves on its own, advanced once per physics frame: power for
## wires and doors, pixel bugs, and the Glitch (corruption and its core). Pure logic, so the game and
## the test bot run exactly the same rules. The game turns the returned events into sound and effects.

var level: LevelData
var glitch: Corruption
var bugs: Bugs
var has_power := false
## The boss fight runs in three phases by the share of core left (over 2/3, over 1/3, the rest).
## From phase 2 the core spits corruption at the cell Pip is in; it lands after SPIT_FLIGHT, so Pip
## can dodge, and it splashes harmlessly on water and locked pixels.
const SPIT_EVERY := [0.0, 0.0, 2.6, 1.6]
const SPIT_FLIGHT := 0.7
## From phase 2 the boss poisons the pool Pip hides in: after POISON_DELAY the water drains away, so
## Pip has to reach the next refuge (a bridge may be needed). The pool flashes until then.
const POISON_DELAY := 5.0
var phase := 1
## Pools about to drain: {"cells": Array[Vector2i], "t": seconds left}.
var poisons: Array[Dictionary] = []
## Spit in the air: {"from": Vector2 (pixels), "to": Vector2i (cell), "t": seconds flown}.
var spits: Array[Dictionary] = []
var _spit_timer := 0.0
## True once the level's core is burnt away (or if it never had one): the floppy disk is open.
var goal_open := true


func _init(p_level: LevelData, model: CanvasModel) -> void:
	level = p_level
	var core := Corruption.count_core(model)
	if Corruption.level_has_glitch(model):
		glitch = Corruption.new(level.corrupt if level.corrupt > 0.0 else Corruption.DEFAULT_EVERY, core)
	goal_open = core == 0
	if not level.bugs.is_empty():
		bugs = Bugs.new()
		for b in level.bugs:
			bugs.add(b[0], b[1])
	has_power = Power.level_has_power(model)


func core_start() -> int:
	return glitch.core_start if glitch != null else 0


## Advances the level by `dt` seconds with Pip at `pip` (its rect). Returns the events:
## door (+1 opened, -1 closed, 0), burnt, spread, eaten, bug_died (cells), defeated and bitten (bools),
## phase (the new boss phase, or 0), spat (bool), landed and splashed (spit cells), drained (pool cells).
func step(model: CanvasModel, pip: Rect2, dt: float) -> Dictionary:
	var events := {"door": 0, "burnt": [], "spread": [], "eaten": [], "bug_died": [],
			"defeated": false, "bitten": false, "phase": 0, "spat": false, "landed": [], "splashed": [], "drained": []}
	if has_power:
		events["door"] = Power.update(model, pip)
	if glitch != null:
		events["burnt"] = Corruption.burn(model)
		if glitch.core_start > 0 and not (events["burnt"] as Array).is_empty() \
				and Corruption.count_core(model) == 0:
			events["defeated"] = true
			_clear_corruption(model)
		else:
			events["spread"] = glitch.tick(model, dt, level.goal)
			if glitch.core_start > 0:
				_boss(model, pip, dt, events)
	if bugs != null:
		var result := bugs.tick(model, level.cells, dt)
		events["eaten"] = result["eaten"]
		events["bug_died"] = result["died"]
		var me := pip.grow(-2.0)
		for c in bugs.cells:
			if me.intersects(bug_rect(c)):
				events["bitten"] = true
	return events


static func phase_for(core_left: int, core_start: int) -> int:
	if core_start <= 0 or core_left * 3 > core_start * 2:
		return 1
	if core_left * 3 > core_start:
		return 2
	return 3


func _boss(model: CanvasModel, pip: Rect2, dt: float, events: Dictionary) -> void:
	var cores: Array[Vector2i] = []
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if model.get_cell(Vector2i(x, y)) == Mat.CORE:
				cores.append(Vector2i(x, y))
	var now := phase_for(cores.size(), glitch.core_start)
	if now != phase:
		phase = now
		events["phase"] = now
		_spit_timer = 0.0
		if now >= 2:
			_poison_pool(model, pip)
	_drain(model, dt, events)
	if phase >= 2 and not cores.is_empty():
		_spit_timer += dt
		if _spit_timer >= SPIT_EVERY[phase]:
			_spit_timer = 0.0
			var from := Vector2.ZERO
			for c in cores:
				from += Vector2(c)
			from = (from / cores.size() + Vector2(0.5, 0.5)) * CanvasModel.CELL
			spits.append({"from": from, "to": Vector2i((pip.get_center() / CanvasModel.CELL).floor()), "t": 0.0})
			events["spat"] = true
	for s in spits:
		s["t"] += dt
	while not spits.is_empty() and spits[0]["t"] >= SPIT_FLIGHT:
		var to: Vector2i = spits.pop_front()["to"]
		if model.in_bounds(to) and to != level.goal and Corruption.can_eat(model.get_cell(to)):
			model.set_cell(to, Mat.GLITCH)
			events["landed"].append(to)
		else:
			events["splashed"].append(to)


## Marks the pool Pip is in (the water cells joined to the one at his feet) to drain soon.
func _poison_pool(model: CanvasModel, pip: Rect2) -> void:
	var at := Vector2i((pip.get_center() / CanvasModel.CELL).floor())
	for start in [at, at + Vector2i.DOWN]:
		if model.get_cell(start) == Mat.BLUE:
			poisons.append({"cells": pool_cells(model, start), "t": POISON_DELAY})
			return


## Every water cell joined to `start` (4 directions).
static func pool_cells(model: CanvasModel, start: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < cells.size():
		for dir in CanvasModel.DIRECTIONS:
			var n: Vector2i = cells[i] + dir
			if not seen.has(n) and model.get_cell(n) == Mat.BLUE:
				seen[n] = true
				cells.append(n)
		i += 1
	return cells


func _drain(model: CanvasModel, dt: float, events: Dictionary) -> void:
	for p in poisons:
		p["t"] -= dt
	while not poisons.is_empty() and poisons[0]["t"] <= 0.0:
		var cells: Array[Vector2i] = poisons.pop_front()["cells"]
		var paper: Array[int] = []
		paper.resize(cells.size())
		paper.fill(Mat.PAPER)
		model.set_cells(cells, paper)
		events["drained"].append_array(cells)


## The part of a bug's cell that hurts Pip.
static func bug_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell * CanvasModel.CELL) + Vector2(3, 7), Vector2(10, 8))


## The Glitch is beaten: its corruption vanishes with it and the floppy disk opens.
func _clear_corruption(model: CanvasModel) -> void:
	var cells: Array[Vector2i] = []
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if model.get_cell(Vector2i(x, y)) == Mat.GLITCH:
				cells.append(Vector2i(x, y))
	var paper: Array[int] = []
	paper.resize(cells.size())
	paper.fill(Mat.PAPER)
	model.set_cells(cells, paper)
	spits.clear()
	poisons.clear()
	glitch = null
	goal_open = true
