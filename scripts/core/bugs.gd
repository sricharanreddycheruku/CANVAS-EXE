class_name Bugs
extends RefCounted
## Pixel bugs: little crawlers that walk along the ground and eat the ink you drew. Pure logic, so
## the tests can run it headless. The game draws them (BugLayer) and kills Pip on touch.
##
## Each step a bug either falls one cell (nothing solid under it), or eats the pixel under it if
## you drew it (it differs from how the level started), or walks one cell, turning at walls and
## ledges. So a bug that reaches your bridge chews a hole and drops through. Bugs die in hot,
## corrupted or water pixels, when they fall off the canvas, or when you erase them (1 ink).

const STEP_TIME := 0.45

## Cells and directions (+1 right, -1 left) of the live bugs.
var cells: Array[Vector2i] = []
var dirs: Array[int] = []
## Seconds into the current step, so the game can draw bugs gliding between cells.
var timer := 0.0


func add(cell: Vector2i, dir := 1) -> void:
	cells.append(cell)
	dirs.append(dir)


func count() -> int:
	return cells.size()


func index_at(cell: Vector2i) -> int:
	return cells.find(cell)


func remove(i: int) -> void:
	cells.remove_at(i)
	dirs.remove_at(i)


## Advances time. Returns what happened on this call's steps, for sounds and effects:
## {"eaten": cells eaten, "died": cells where bugs died}.
func tick(model: CanvasModel, original: PackedByteArray, dt: float) -> Dictionary:
	var result := {"eaten": [] as Array[Vector2i], "died": [] as Array[Vector2i]}
	timer += dt
	while timer >= STEP_TIME:
		timer -= STEP_TIME
		step(model, original, result)
	return result


## One step for every bug (see the class comment).
func step(model: CanvasModel, original: PackedByteArray, result: Dictionary) -> void:
	for i in range(cells.size() - 1, -1, -1):
		var c := cells[i]
		var below := c + Vector2i.DOWN
		if not model.is_solid_at(below):
			c = below
		elif _drawn(model, original, below) and model.get_cell(below) != Mat.LOCKED:
			model.set_cell(below, Mat.PAPER)
			(result["eaten"] as Array[Vector2i]).append(below)
			c = below
		else:
			var ahead := c + Vector2i(dirs[i], 0)
			var ledge := not model.is_solid_at(ahead + Vector2i.DOWN)
			if model.is_solid_at(ahead) or ledge:
				dirs[i] = -dirs[i]
			else:
				c = ahead
		cells[i] = c
		var m := model.get_cell(c)
		if c.y >= CanvasModel.H or Mat.is_hazard(m) or Mat.is_water(m):
			(result["died"] as Array[Vector2i]).append(c)
			remove(i)


## True if the pixel at `cell` was drawn by the player: it differs from how the level started.
static func _drawn(model: CanvasModel, original: PackedByteArray, cell: Vector2i) -> bool:
	if not model.in_bounds(cell) or original.is_empty():
		return false
	return model.get_cell(cell) != original[cell.y * CanvasModel.W + cell.x]
