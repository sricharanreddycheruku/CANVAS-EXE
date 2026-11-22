class_name BugLayer
extends Node2D
## Draws the pixel bugs (see Bugs) with scuttling legs, facing the way they walk.

const ROWS = [
	"..k....k..",
	"...k..k...",
	"..gggggg..",
	".gGgggGgg.",
	"gwkggggwkg",
	"gggggggggg",
	".gggggggg.",
]
const LEGS_A = ["k.k..k.k..", ".k..k..k.k"]
const COLORS = {"k": Color("#23222e"), "g": Color("#7a3fb0"), "G": Color("#b07ae0"), "w": Color("#ffffff")}

var bugs: Bugs:
	set(value):
		bugs = value
		queue_redraw()
var _time := 0.0


func _process(delta: float) -> void:
	if bugs != null and visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if bugs == null:
		return
	var frame := int(_time * 8.0) % 2
	for i in bugs.count():
		var at := Vector2(bugs.cells[i] * CanvasModel.CELL) + Vector2(3, 7)
		var flip := bugs.dirs[i] < 0
		Px.sprite(self, at, ROWS, COLORS, 1.0, flip)
		Px.sprite(self, at + Vector2(0, ROWS.size()), [LEGS_A[frame]], COLORS, 1.0, flip)
