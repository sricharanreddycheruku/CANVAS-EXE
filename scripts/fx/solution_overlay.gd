extends Node2D
## Help > Show solution (G): the level's own solution drawn as numbered, dotted ghost pixels,
## with a short list of the steps in a corner. Using it means no gold floppy for that file.

const BADGE := Color("#2f63d6")
const INK := Color(0.07, 0.07, 0.07)
const NOTE := Color(1.0, 0.96, 0.7)
const ARROW := Color(0.18, 0.39, 0.84, 0.85)
const W := CanvasModel.W * CanvasModel.CELL
const H := CanvasModel.H * CanvasModel.CELL

## Each step: {"label", "cells" (Array[Vector2i]), "color", "kind", "rect" and "dest" for moves}.
var steps: Array = []
var _t := 0.0


func _ready() -> void:
	visible = false


## Reads the level's `bot:` lines. Walking steps are dropped; undo and waits become notes.
func setup(bot: Array) -> void:
	steps.clear()
	visible = false
	var waited := false
	for line in bot:
		var a: PackedStringArray = String(line).split(" ", false)
		if a.is_empty():
			continue
		var step := {}
		match a[0]:
			"pencil", "line":
				var from := Vector2i(a[1].to_int(), a[2].to_int())
				var to := from if a[0] == "pencil" else Vector2i(a[3].to_int(), a[4].to_int())
				var m := Mat.from_name(a[a.size() - 1])
				step = {"kind": "draw", "cells": EditOps.line_cells(from, to), "color": Mat.color(m),
						"label": "Draw " + Mat.label(m).to_lower()}
			"erase":
				step = {"kind": "erase", "cells": [Vector2i(a[1].to_int(), a[2].to_int())], "label": "Erase"}
			"fill":
				var m := Mat.from_name(a[3])
				step = {"kind": "fill", "cells": [Vector2i(a[1].to_int(), a[2].to_int())], "color": Mat.color(m),
						"label": "Fill " + Mat.label(m).to_lower()}
			"pick":
				step = {"kind": "pick", "cells": [Vector2i(a[1].to_int(), a[2].to_int())], "label": "Pick colour"}
			"move":
				var rect := Rect2i(a[1].to_int(), a[2].to_int(), a[3].to_int(), a[4].to_int())
				step = {"kind": "move", "cells": [rect.position], "rect": rect,
						"dest": rect.position + Vector2i(a[5].to_int(), a[6].to_int()), "label": "Move it"}
			"squash":
				step = {"kind": "note", "cells": [], "label": "Erase the bug"}
			"undo":
				step = {"kind": "note", "cells": [], "label": "Cross, then Z"}
			"wait":
				waited = true
		if step.is_empty():
			continue
		if waited and step.kind != "note":
			step.label = "Wait, " + String(step.label).to_lower()
		waited = false
		steps.append(step)


func has_solution() -> bool:
	return not steps.is_empty()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var pulse := 0.65 + 0.35 * sin(_t * 4.0)
	for i in steps.size():
		var s: Dictionary = steps[i]
		match s.kind:
			"draw":
				for c in s.cells:
					_cell(c, Color(s.color, 0.45 * pulse))
			"fill":
				_cell(s.cells[0], Color(s.color, 0.6 * pulse))
				_bucket(_center(s.cells[0]) + Vector2(-4, -4))
			"erase":
				_cell(s.cells[0], Color(1, 1, 1, 0.5 * pulse))
				draw_line(_center(s.cells[0]) - Vector2(4, 4), _center(s.cells[0]) + Vector2(4, 4), INK, 1.0)
				draw_line(_center(s.cells[0]) + Vector2(-4, 4), _center(s.cells[0]) + Vector2(4, -4), INK, 1.0)
			"pick":
				_cell(s.cells[0], Color(1, 1, 1, 0.0))
				draw_arc(_center(s.cells[0]), 9.0 + pulse * 2.0, 0.0, TAU, 20, Color(0.85, 0.25, 0.2, 0.9), 1.0)
			"move":
				var from: Rect2i = s.rect
				var to := Rect2i(s.dest, from.size)
				_dotted_rect(_px(from), INK)
				_dotted_rect(_px(to), BADGE)
				var a := _px(from).get_center()
				var b := _px(to).get_center()
				draw_line(a, b, ARROW, 1.0)
				var dir := (b - a).normalized()
				draw_line(b, b - dir.rotated(0.5) * 6.0, ARROW, 1.0)
				draw_line(b, b - dir.rotated(-0.5) * 6.0, ARROW, 1.0)
		if not s.cells.is_empty():
			_badge(_center(s.cells[0]) + Vector2(-13, -13), i + 1)
	_legend()


func _cell(c: Vector2i, tint: Color) -> void:
	var r := CanvasModel.cell_rect(c)
	draw_rect(r.grow(-1), tint)
	_dotted_rect(r, INK)


func _dotted_rect(r: Rect2, color: Color) -> void:
	var x := r.position.x
	while x < r.end.x:
		draw_rect(Rect2(x + 1, r.position.y + 1, 2, 1), color)
		draw_rect(Rect2(x + 1, r.end.y - 2, 2, 1), color)
		x += 4
	var y := r.position.y
	while y < r.end.y:
		draw_rect(Rect2(r.position.x + 1, y + 1, 1, 2), color)
		draw_rect(Rect2(r.end.x - 2, y + 1, 1, 2), color)
		y += 4


func _badge(at: Vector2, n: int) -> void:
	var p := at.clamp(Vector2(1, 1), Vector2(W - 11, H - 11)).round()
	var box := Rect2(p, Vector2(10, 10))
	draw_rect(box.grow(1), Color.WHITE)
	draw_rect(box, BADGE)
	PixelFont.draw_centered(self, box.get_center().x + 1, box.position.y + 2, str(n), Color.WHITE)


func _bucket(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(1, 3), Vector2(6, 5)), INK)
	draw_rect(Rect2(p + Vector2(2, 4), Vector2(4, 3)), Color.WHITE)
	draw_rect(Rect2(p + Vector2(2, 1), Vector2(4, 1)), INK)


## The numbered list of steps, in whichever corner is furthest from the hint pixels.
func _legend() -> void:
	var lines: Array[String] = ["Solution (no gold)"]
	for i in steps.size():
		lines.append("%d  %s" % [i + 1, steps[i].label])
	var w := 0.0
	for l in lines:
		w = maxf(w, PixelFont.width(l))
	var size := Vector2(w + 10, lines.size() * 10 + 6)
	var best := Vector2(4, 4)
	var best_d := -1.0
	for corner in [Vector2(4, 4), Vector2(W - size.x - 4, 4), Vector2(4, H - size.y - 4),
			Vector2(W - size.x - 4, H - size.y - 4)]:
		var d := INF
		for s in steps:
			for c in s.cells:
				d = minf(d, Rect2(corner, size).grow(8).get_center().distance_to(_center(c)))
		if d > best_d:
			best_d = d
			best = corner
	var box := Rect2(best, size)
	draw_rect(box.grow(1), INK)
	draw_rect(box, NOTE)
	for i in lines.size():
		PixelFont.draw(self, box.position + Vector2(5, 4 + i * 10), lines[i], BADGE if i == 0 else INK)


func _center(c: Vector2i) -> Vector2:
	return Vector2(c * CanvasModel.CELL) + Vector2(8, 8)


func _px(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position * CanvasModel.CELL), Vector2(r.size * CanvasModel.CELL))
