class_name ControlsPanel
extends Node2D
## The controls, shown as drawn keys instead of sentences: each row is a set of keycaps and a
## few words. Any key, a click or Esc closes it.

signal closed

const SCREEN_CENTER := Vector2(320, 180)
const WIDTH := 340
const ROW := 19

var is_open := false
## Each row: [Array of key names (see Px.keycap), String label].
var rows: Array = []
var _box := Rect2()


func open(p_rows: Array) -> void:
	rows = p_rows
	var height := 40 + rows.size() * ROW
	_box = Rect2((SCREEN_CENTER - Vector2(WIDTH, height) / 2.0).round(), Vector2(WIDTH, height))
	is_open = true
	visible = true
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		close()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		close()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_CENTER * 2.0), Color(0, 0, 0, 0.35))
	Px.bevel(self, _box)
	var bar := Rect2(_box.position + Vector2(3, 3), Vector2(_box.size.x - 6, 13))
	draw_rect(bar, Px.NAVY)
	PixelFont.draw(self, bar.position + Vector2(5, 3), "Controls", Color.WHITE)
	for i in rows.size():
		var y := _box.position.y + 24 + i * ROW
		var keys: Array = rows[i][0]
		Px.keycaps(self, Vector2(_box.position.x + 14, y), keys)
		PixelFont.draw(self, Vector2(_box.position.x + 118, y + 3), rows[i][1], Px.TEXT)
	PixelFont.draw_centered(self, _box.get_center().x, _box.end.y - 13, "press any key or click to close", Px.TEXT_DIM)
