class_name History
extends RefCounted
## The undo and redo stacks plus the level's ink budget. Undoing an edit refunds its ink;
## redoing it spends the ink again. A new edit clears the redo stack.

signal ink_changed(ink: int, max_ink: int)

var ink := 0
var max_ink := 0

var _done: Array[EditCommand] = []
var _undone: Array[EditCommand] = []


func _init(start_ink := 0) -> void:
	ink = start_ink
	max_ink = start_ink


func can_afford(cost: int) -> bool:
	return cost <= ink


func spend(cost: int) -> void:
	ink -= cost
	ink_changed.emit(ink, max_ink)


## Adds an already-applied edit to the undo stack.
func record(cmd: EditCommand) -> void:
	if not cmd.is_empty():
		_done.append(cmd)
		_undone.clear()


func can_undo() -> bool:
	return not _done.is_empty()


func peek() -> EditCommand:
	if _done.is_empty():
		return null
	return _done.back()


## True if undoing the last edit leaves the ink at zero or more (an edit that gave ink back,
## like erasing your own pixels, takes it again when undone).
func can_afford_undo() -> bool:
	return not _done.is_empty() and ink + _done.back().cost >= 0


## Reverts the most recent edit and refunds its ink. Returns it, or null if there is none.
func undo(model: CanvasModel) -> EditCommand:
	if _done.is_empty():
		return null
	var cmd: EditCommand = _done.pop_back()
	cmd.revert(model)
	ink += cmd.cost
	_undone.append(cmd)
	ink_changed.emit(ink, max_ink)
	return cmd


func can_redo() -> bool:
	return not _undone.is_empty()


func peek_redo() -> EditCommand:
	if _undone.is_empty():
		return null
	return _undone.back()


## Applies the most recently undone edit again and spends its ink. Returns it, or null.
func redo(model: CanvasModel) -> EditCommand:
	if _undone.is_empty():
		return null
	var cmd: EditCommand = _undone.pop_back()
	cmd.apply(model)
	ink -= cmd.cost
	_done.append(cmd)
	ink_changed.emit(ink, max_ink)
	return cmd
