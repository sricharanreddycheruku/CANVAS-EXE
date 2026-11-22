class_name CanvasModel
extends RefCounted
## The level's pixel grid: the single source of truth for what is where.
## Pure data with no nodes, so the rules can be tested without a window.

## Emitted after any change; `cells` lists what changed (empty means "everything").
signal changed(cells: Array)

const W := 32
const H := 18
const CELL := 16
const DIRECTIONS = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

var _cells := PackedByteArray()
## 1 where the Pencil paid 1 ink to change a pixel, so changing it back refunds exactly that.
## Pixels made by the Fill Bucket or moved by Select & Move carry no credit.
var _credit := PackedByteArray()
## Door cells that are open and wire/door cells carrying power, set by Power.update.
var open_doors := {}
var powered := {}


func _init() -> void:
	_cells.resize(W * H)
	_credit.resize(W * H)


static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(cell.x * CELL, cell.y * CELL, CELL, CELL)


static func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.y / CELL))


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < W and cell.y < H


## Material at `cell`; anything outside the canvas reads as paper.
func get_cell(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return Mat.PAPER
	return _cells[cell.y * W + cell.x]


func set_cell(cell: Vector2i, material: int) -> void:
	var cells: Array[Vector2i] = [cell]
	var materials: Array[int] = [material]
	set_cells(cells, materials)


func set_cells(cells: Array[Vector2i], materials: Array[int], credits: Array[int] = []) -> void:
	for i in cells.size():
		var at := cells[i].y * W + cells[i].x
		_cells[at] = materials[i]
		_credit[at] = credits[i] if i < credits.size() else 0
	changed.emit(cells)


## Whether the Pencil paid for this pixel's current colour (see `_credit`).
func get_credit(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return 0
	return _credit[cell.y * W + cell.x]


func load_cells(cells: PackedByteArray) -> void:
	_cells = cells.duplicate()
	open_doors = {}
	powered = {}
	_credit = PackedByteArray()
	_credit.resize(W * H)
	changed.emit([])


func cells_copy() -> PackedByteArray:
	return _cells.duplicate()


## Solid test used by physics: the canvas edges act as walls and ceiling, the bottom is open.
func is_solid_at(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= W or cell.y < 0:
		return true
	if cell.y >= H:
		return false
	return Mat.is_solid(get_cell(cell)) and not open_doors.has(cell)


## Replaces the power state. Emits `changed` only when something actually opened, closed or lit up.
func set_power(p_powered: Dictionary, p_open: Dictionary) -> bool:
	if p_powered == powered and p_open == open_doors:
		return false
	powered = p_powered
	open_doors = p_open
	changed.emit([])
	return true


## All cells connected to `start` (4-way) that share its material.
## Locked pixels never form a region, because no tool may change them.
func region_at(start: Vector2i) -> Array[Vector2i]:
	var region: Array[Vector2i] = []
	if not in_bounds(start):
		return region
	var material := get_cell(start)
	if material == Mat.LOCKED:
		return region
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		region.append(cell)
		for dir in DIRECTIONS:
			var next: Vector2i = cell + dir
			if in_bounds(next) and not seen.has(next) and get_cell(next) == material:
				seen[next] = true
				queue.append(next)
	return region
