class_name PauseMenu
extends Node2D
## The pause menu, opened with Esc during play. Rows are buttons or volume bars.
## Arrows or W / S move, Enter chooses, Left / Right (or a click or drag on the bar) set a
## volume, Esc or a click outside the box resumes. The game decides what each row does.
## Each item is a Dictionary: {"id", "label"} for a button, plus "value" (0-10) for a slider.

signal chosen(id: String)
signal slider_changed(id: String, value: int)

const WIDTH := 236
const ROW_HEIGHT := 17
const SCREEN_CENTER := Vector2(320, 180)
const SLIDER_STEPS := 10
const SEG := 9
## Small reminders under the rows.
const NOTES = ["F11: fullscreen", "Shift + drag: straight line"]
const NOTES_HEIGHT := 26

var is_open := false
var _items: Array = []
var _index := 0
var _box := Rect2()
var _dragging := -1
## True while the keycap table replaces the rows; any key or click goes back to the menu.
var _showing_controls := false


func open(items: Array, keep_index := false) -> void:
	_items = items
	_index = mini(_index, _items.size() - 1) if keep_index else 0
	var height := 30 + _items.size() * ROW_HEIGHT + NOTES_HEIGHT
	_box = Rect2((SCREEN_CENTER - Vector2(WIDTH, height) / 2.0).round(), Vector2(WIDTH, height))
	is_open = true
	_showing_controls = false
	visible = true
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false
	_dragging = -1


func _is_slider(i: int) -> bool:
	return (_items[i] as Dictionary).has("value")


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	get_viewport().set_input_as_handled()
	if _showing_controls:
		if (event is InputEventKey and event.pressed and not event.is_echo()) \
				or (event is InputEventMouseButton and event.pressed):
			_showing_controls = false
			queue_redraw()
		return
	var p := get_global_mouse_position()
	if event is InputEventMouseMotion:
		if _dragging >= 0:
			_set_from_mouse(_dragging, p)
			return
		var hover := _row_at(p)
		if hover >= 0 and hover != _index:
			_index = hover
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if not button.pressed:
			_dragging = -1
			return
		if not _box.has_point(p):
			_emit("resume")
			return
		var row := _row_at(p)
		if row < 0:
			return
		_index = row
		if _is_slider(row):
			_dragging = row
			_set_from_mouse(row, p)
		else:
			_choose(row)
	elif event.is_action_pressed("menu_up"):
		_move(-1)
	elif event.is_action_pressed("menu_down"):
		_move(1)
	elif event.is_action_pressed("move_left") and _is_slider(_index):
		_nudge(_index, -1)
	elif event.is_action_pressed("move_right") and _is_slider(_index):
		_nudge(_index, 1)
	elif event.is_action_pressed("confirm") or event.is_action_pressed("jump"):
		if not _is_slider(_index):
			_choose(_index)
	elif event.is_action_pressed("back"):
		_emit("resume")


func _move(step: int) -> void:
	_index = posmod(_index + step, _items.size())
	queue_redraw()


func _row_at(point: Vector2) -> int:
	for i in _items.size():
		if _row_rect(i).has_point(point):
			return i
	return -1


func _row_rect(i: int) -> Rect2:
	return Rect2(_box.position + Vector2(8, 22 + i * ROW_HEIGHT), Vector2(WIDTH - 16, ROW_HEIGHT - 2))


func _bar_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.end.x - SLIDER_STEPS * SEG - 6, r.position.y + 3, SLIDER_STEPS * SEG, r.size.y - 6)


func _set_from_mouse(i: int, p: Vector2) -> void:
	var bar := _bar_rect(i)
	var v := clampi(roundi((p.x - bar.position.x) / SEG), 0, SLIDER_STEPS)
	_set_value(i, v)


func _nudge(i: int, step: int) -> void:
	_set_value(i, clampi(int(_items[i].value) + step, 0, SLIDER_STEPS))


func _set_value(i: int, v: int) -> void:
	if int(_items[i].value) == v:
		return
	_items[i].value = v
	queue_redraw()
	slider_changed.emit(_items[i].id, v)


func _choose(i: int) -> void:
	Sfx.play("click")
	if _items[i].id == "controls":
		_showing_controls = true
		queue_redraw()
		return
	_emit(_items[i].id)


func _emit(id: String) -> void:
	close()
	chosen.emit(id)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_CENTER * 2.0), Color(0, 0, 0, 0.35))
	Px.bevel(self, _box)
	var bar := Rect2(_box.position + Vector2(3, 3), Vector2(_box.size.x - 6, 13))
	draw_rect(bar, Px.NAVY)
	PixelFont.draw(self, bar.position + Vector2(5, 3), "Paused", Color.WHITE)
	PixelFont.draw(self, Vector2(bar.end.x - 5 - PixelFont.width("Esc"), bar.position.y + 3), "Esc", Color(1, 1, 1, 0.7))
	if _showing_controls:
		_draw_controls()
		return
	for i in _items.size():
		var selected := i == _index
		var r := _row_rect(i)
		if selected:
			draw_rect(r, Px.NAVY)
		var color := Color.WHITE if selected else Px.TEXT
		PixelFont.draw(self, r.position + Vector2(6, 4), _items[i].label, color)
		if _is_slider(i):
			_draw_slider(i, selected)
	for i in NOTES.size():
		var y := _box.end.y - NOTES_HEIGHT + 4 + i * 10
		PixelFont.draw_centered(self, _box.get_center().x, y, NOTES[i], Px.TEXT_DIM)


## The same keycap table as the title screen, one column.
func _draw_controls() -> void:
	var rows := TitleScreen.CONTROLS
	for i in rows.size():
		var at := _box.position + Vector2(14, 23 + i * 16)
		var w := Px.keycaps(self, at, rows[i][0])
		PixelFont.draw(self, at + Vector2(w + 5, 3), rows[i][1], Px.TEXT)
	PixelFont.draw_centered(self, _box.get_center().x, _box.end.y - 14, "Any key: back", Px.TEXT_DIM)


## A volume bar: ten segments, filled up to the value; zero shows "off".
func _draw_slider(i: int, selected: bool) -> void:
	var bar := _bar_rect(i)
	var v := int(_items[i].value)
	for s in SLIDER_STEPS:
		var seg := Rect2(bar.position + Vector2(s * SEG, 0), Vector2(SEG - 2, bar.size.y))
		var h := roundf(bar.size.y * (0.45 + 0.55 * (s + 1) / SLIDER_STEPS))
		seg = Rect2(seg.position.x, seg.end.y - h, seg.size.x, h)
		if s < v:
			draw_rect(seg, Color("#5cd65c") if not selected else Color("#9cf09c"))
		else:
			Px.outline(self, seg, Color(1, 1, 1, 0.5) if selected else Px.SHADOW)
	if v == 0:
		PixelFont.draw(self, bar.position - Vector2(24, -1), "off", Color.WHITE if selected else Px.TEXT_DIM)
