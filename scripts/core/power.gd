class_name Power
extends RefCounted
## Wires and doors, pure logic so the tests can run them headless (a nod to redstone).
## Power flows from batteries through touching yellow wire and door pixels (4-way). Every door
## pixel it reaches opens; the rest stay solid. A door never closes on top of Pip.


static func conducts(m: int) -> bool:
	return m == Mat.YELLOW or m == Mat.DOOR


static func level_has_power(model: CanvasModel) -> bool:
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if model.get_cell(Vector2i(x, y)) == Mat.BATTERY or model.get_cell(Vector2i(x, y)) == Mat.DOOR:
				return true
	return false


## Recomputes which wires carry power and which doors are open. A door that is open and overlaps
## `keep_open` (Pip) stays open even without power. Returns +1 if a door opened, -1 if one closed,
## otherwise 0, so the game can play a sound.
static func update(model: CanvasModel, keep_open: Rect2) -> int:
	var powered := {}
	var queue: Array[Vector2i] = []
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if model.get_cell(Vector2i(x, y)) == Mat.BATTERY:
				queue.append(Vector2i(x, y))
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for dir in CanvasModel.DIRECTIONS:
			var n: Vector2i = c + dir
			if model.in_bounds(n) and not powered.has(n) and conducts(model.get_cell(n)):
				powered[n] = true
				queue.append(n)
	var open := {}
	for c in powered:
		if model.get_cell(c) == Mat.DOOR:
			open[c] = true
	for c in model.open_doors:
		if not open.has(c) and model.get_cell(c) == Mat.DOOR \
				and keep_open.intersects(CanvasModel.cell_rect(c)):
			open[c] = true
	var before := model.open_doors.size()
	if not model.set_power(powered, open):
		return 0
	return signi(open.size() - before)
