class_name EditOps
extends RefCounted
## The canvas editing rules, shared by the tools and the tests.

const PENCIL_COST := 1
const FILL_PIXELS_PER_INK := 4
const MOVE_COST := 3


## Ink for a fill of `pixel_count` pixels: 1 ink per 4 pixels, rounded up.
static func fill_cost(pixel_count: int) -> int:
	return ceili(pixel_count / float(FILL_PIXELS_PER_INK))


## Whether `cell` may be changed to `target`. The goal cell and locked pixels never change,
## and solid colour is never painted on top of the player.
static func can_paint(model: CanvasModel, cell: Vector2i, target: int, goal: Vector2i,
		player_rect: Rect2) -> bool:
	if not model.in_bounds(cell) or cell == goal:
		return false
	var old := model.get_cell(cell)
	if old == target or not Mat.is_editable(old):
		return false
	if Mat.is_solid(target) and player_rect.intersects(CanvasModel.cell_rect(cell)):
		return false
	return true


## The edit a Fill Bucket click at `cell` would make (not applied yet), with its cost set.
static func build_fill(model: CanvasModel, cell: Vector2i, target: int, goal: Vector2i,
		player_rect: Rect2) -> EditCommand:
	var cmd := EditCommand.new()
	if not model.in_bounds(cell) or model.get_cell(cell) == target:
		return cmd
	for c in model.region_at(cell):
		if can_paint(model, c, target, goal, player_rect):
			cmd.add(c, model.get_cell(c), target, model.get_credit(c), 0)
	cmd.cost = fill_cost(cmd.size())
	return cmd


## The edit that moves the pixels inside `rect` so its top-left lands on `dest`, with cost
## MOVE_COST. Paper inside the selection is transparent: it never wipes what it lands on.
## Returns an empty command if the move is not allowed: a moved pixel would leave the canvas,
## land on the goal or a locked pixel, or a solid or hot pixel would land on the player.
static func build_move(model: CanvasModel, rect: Rect2i, dest: Vector2i, goal: Vector2i,
		player_rect: Rect2) -> EditCommand:
	var cmd := EditCommand.new()
	var offset := dest - rect.position
	if offset == Vector2i.ZERO:
		return cmd
	var sources: Array[Vector2i] = []
	var materials: Array[int] = []
	var moving := {}
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if not model.in_bounds(c) or c == goal or not Mat.is_editable(model.get_cell(c)):
				return EditCommand.new()
			if model.get_cell(c) != Mat.PAPER:
				sources.append(c)
				materials.append(model.get_cell(c))
				moving[c] = true
	for i in sources.size():
		var target := sources[i] + offset
		if not model.in_bounds(target) or target == goal:
			return EditCommand.new()
		if not moving.has(target) and not Mat.is_editable(model.get_cell(target)):
			return EditCommand.new()
		var hurts := Mat.is_solid(materials[i]) or Mat.is_hazard(materials[i])
		if hurts and player_rect.intersects(CanvasModel.cell_rect(target)):
			return EditCommand.new()
	for c in sources:
		cmd.add(c, model.get_cell(c), Mat.PAPER, model.get_credit(c), 0)
	for i in sources.size():
		var target := sources[i] + offset
		cmd.add(target, model.get_cell(target), materials[i], model.get_credit(target), model.get_credit(sources[i]))
	cmd.cost = MOVE_COST
	return cmd


## True if undoing `cmd` would put solid pixels on top of the player.
static func revert_blocked(cmd: EditCommand, player_rect: Rect2) -> bool:
	for i in cmd.size():
		if Mat.is_solid(cmd.before[i]) and player_rect.intersects(CanvasModel.cell_rect(cmd.cells[i])):
			return true
	return false


## True if redoing `cmd` would put solid pixels on top of the player.
static func apply_blocked(cmd: EditCommand, player_rect: Rect2) -> bool:
	for i in cmd.size():
		if Mat.is_solid(cmd.after[i]) and player_rect.intersects(CanvasModel.cell_rect(cmd.cells[i])):
			return true
	return false


## Ink for changing a pixel with the Pencil or Eraser: 1 to move it away from how the level
## started, and 1 back for returning it, but only if the Pencil paid for it (`credit` 1). So
## erasing your own pixel refunds its ink, while erasing pixels a cheap fill or a move made does not.
static func stroke_cost(before: int, after: int, original: int, credit := 1) -> int:
	if before == Mat.GLITCH:
		return PENCIL_COST
	if after == original:
		return -PENCIL_COST * credit if before != original else 0
	return PENCIL_COST if before == original else 0


## Whether the Pencil has paid for a pixel after a stroke changes it: true while it differs from how
## the level started, and it was either bought just now or already paid for.
static func stroke_credit(before: int, after: int, original: int, credit: int) -> int:
	if after == original or before == Mat.GLITCH:
		return 0
	return 1 if before == original else credit


## Cells on the straight line between two cells (Bresenham), so fast mouse drags leave no gaps.
static func line_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var delta := (to - from).abs()
	var dir := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var err := delta.x - delta.y
	var cell := from
	while true:
		cells.append(cell)
		if cell == to:
			break
		var err2 := err * 2
		if err2 > -delta.y:
			err -= delta.y
			cell.x += dir.x
		if err2 < delta.x:
			err += delta.x
			cell.y += dir.y
	return cells
