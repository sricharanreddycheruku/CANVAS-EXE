class_name SavedToast
extends Node2D
## The small "Saved!" box shown for a moment when Pip reaches the floppy.

const BOX_H := 24

var _text := ""


func _init() -> void:
	z_index = 150
	visible = false


func show_text(text: String) -> void:
	_text = text
	visible = true
	queue_redraw()


func _draw() -> void:
	var w := PixelFont.width(_text, 2) + 24.0
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var box := Rect2(mid - w / 2.0, 4, w, BOX_H)
	Px.bevel(self, box, true, Color("#fffdf6"))
	PixelFont.draw_centered(self, mid, box.position.y + 5, _text, Mat.color(Mat.BLACK), 2)
