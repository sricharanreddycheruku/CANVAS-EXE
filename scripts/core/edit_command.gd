class_name EditCommand
extends RefCounted
## One undoable canvas edit: which cells changed, from what, to what, and its ink cost.

var cells: Array[Vector2i] = []
var before: Array[int] = []
var after: Array[int] = []
var before_credit: Array[int] = []
var after_credit: Array[int] = []
var cost := 0

var _index := {}


## `old_credit` / `new_credit`: whether the Pencil paid for the pixel before and after (see
## CanvasModel), so undo and redo restore the refund rules along with the colours.
func add(cell: Vector2i, old_material: int, new_material: int, old_credit := 0, new_credit := 0) -> void:
	if _index.has(cell):
		after[_index[cell]] = new_material
		after_credit[_index[cell]] = new_credit
		return
	_index[cell] = cells.size()
	cells.append(cell)
	before.append(old_material)
	after.append(new_material)
	before_credit.append(old_credit)
	after_credit.append(new_credit)


func size() -> int:
	return cells.size()


func is_empty() -> bool:
	return cells.is_empty()


func apply(model: CanvasModel) -> void:
	_set_where(model, before, after, after_credit)


## Undo. Pixels the Glitch changed since the edit (spread or burnt) are left alone.
func revert(model: CanvasModel) -> void:
	_set_where(model, after, before, before_credit)


## Sets each cell to `to` (with `credits`), but only where it still holds `expect`.
func _set_where(model: CanvasModel, expect: Array[int], to: Array[int], credits: Array[int]) -> void:
	var c: Array[Vector2i] = []
	var m: Array[int] = []
	var k: Array[int] = []
	for i in cells.size():
		if model.get_cell(cells[i]) == expect[i]:
			c.append(cells[i])
			m.append(to[i])
			k.append(credits[i])
	model.set_cells(c, m, k)
