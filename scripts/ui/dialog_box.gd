class_name DialogBox
extends Node2D
## A retro modal message box with one or more buttons (OK, or Yes / No for a confirmation).
## Enter picks the highlighted button, Left / Right move between them, Esc or a click outside
## the box picks the last one (OK / Cancel). After `closed`, `choice` holds the button index.

signal closed

const WIDTH := 320
const SCREEN_CENTER := Vector2(320, 180)
const MAX_CHARS := 43
const ICON_ERROR := Color("#d23b33")
const ICON_INFO := Color("#2f63d6")
const BUTTON_W := 72
## The "Saving..." bar shown before the result of a saved file, and the gold stamp after it.
const SAVE_TIME := 0.8
const SEGMENTS := 16
const STAMP_TIME := 0.22

var is_open := false
var choice := 0
## The button Esc or a click outside the box picks; -1 means the last one.
var cancel_index := -1
var _title := ""
var _lines: Array[String] = []
var _icon := "info"
var _buttons: Array = ["OK"]
var _selected := 0
var _hover := -1
var _box := Rect2()
var _save_t := INF
var _save_label := ""
var _stamp := false
var _fanfare := false
## The drawing shown under the lines of the "File saved" box: which tiles are back, and the one this
## save brings back (wiped in after the save bar), or -1.
var _picture: Texture2D
var _tiles_back: Array[bool] = []
var _new_tile := -1
var _picture_time := 0.0
var _tile_sound := false
var _pop_sound := false
const PICTURE_GAP := 18
## The drawing is shown at 2x so its pixels read clearly.
const PICTURE_SCALE := 2
const TILE_DELAY := 0.25
const TILE_WIPE := 0.45
## The new tile pops (a gold frame that shrinks onto it) once it is whole.
const TILE_POP := 0.6


## `top_y` >= 0 puts the box there instead of the middle, to keep part of the level in view.
func open(title: String, lines: Array, icon := "info", buttons: Array = ["OK"], top_y := -1.0) -> void:
	_title = title
	_icon = icon
	_buttons = buttons
	cancel_index = -1
	_selected = 0
	_hover = -1
	_lines.clear()
	for line in lines:
		_lines.append_array(PixelFont.wrap(line, MAX_CHARS))
	var height := 52 + _lines.size() * PixelFont.LINE_HEIGHT + 14
	_box = Rect2((SCREEN_CENTER - Vector2(WIDTH, height) / 2.0).round(), Vector2(WIDTH, height))
	if top_y >= 0.0:
		_box.position.y = top_y
	is_open = true
	visible = true
	_save_t = INF
	_stamp = false
	_picture = null
	queue_redraw()


## Shows the drawing under the lines, with the tiles in `tiles_back` restored and `new_tile` wiping in.
func attach_picture(picture: Texture2D, tiles_back: Array[bool], new_tile: int) -> void:
	_picture = picture
	_tiles_back = tiles_back
	_new_tile = new_tile
	_picture_time = 0.0
	_tile_sound = false
	_pop_sound = false
	var height := _box.size.y + picture.get_height() * PICTURE_SCALE + PICTURE_GAP
	_box = Rect2((SCREEN_CENTER - Vector2(WIDTH, height) / 2.0).round(), Vector2(WIDTH, height))
	queue_redraw()


## Plays the save bar before the lines show; `stamp` drops a gold floppy on the box after it.
func start_save(file_name: String, stamp: bool, fanfare: bool) -> void:
	_save_label = "Saving %s..." % file_name
	_save_t = 0.0
	_stamp = stamp
	_fanfare = fanfare


func is_saving() -> bool:
	return _save_t < SAVE_TIME


func _process(delta: float) -> void:
	if is_open and _picture != null:
		if not is_saving():
			_picture_time += delta
			if _new_tile >= 0 and not _tile_sound and _picture_time >= TILE_DELAY:
				_tile_sound = true
				Sfx.play("pick", 1.3)
			if _new_tile >= 0 and not _pop_sound and _picture_time >= TILE_DELAY + TILE_WIPE:
				_pop_sound = true
				Sfx.play("gold", 1.6, -8.0)
		queue_redraw()
	if not is_open or _save_t > SAVE_TIME + STAMP_TIME + 0.1:
		return
	var was := _save_t
	_save_t += delta
	var seg := _segments(_save_t)
	if seg > _segments(was) and seg < SEGMENTS:
		Sfx.play("click", 1.0 + seg * 0.05, -12.0)
	if was < SAVE_TIME and _save_t >= SAVE_TIME:
		Sfx.play("save" if not _stamp else "click", 1.0, 0.0 if not _stamp else -6.0)
	var land := SAVE_TIME + STAMP_TIME
	if _stamp and was < land and _save_t >= land:
		Sfx.play("gold" if _fanfare else "save")
	queue_redraw()


func _segments(t: float) -> int:
	return clampi(int(t / SAVE_TIME * SEGMENTS), 0, SEGMENTS)


func _button_rect(i: int) -> Rect2:
	var total := _buttons.size() * BUTTON_W + (_buttons.size() - 1) * 10
	var x := _box.position.x + (WIDTH - total) / 2.0 + i * (BUTTON_W + 10)
	return Rect2(x, _box.end.y - 26, BUTTON_W, 18)


func _button_at(p: Vector2) -> int:
	for i in _buttons.size():
		if _button_rect(i).has_point(p):
			return i
	return -1


func close(index := -1) -> void:
	if index < 0:
		index = cancel_index if cancel_index >= 0 else _buttons.size() - 1
	choice = index
	is_open = false
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	get_viewport().set_input_as_handled()
	if is_saving():
		var skip: bool = (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("confirm") \
				or event.is_action_pressed("jump") or event.is_action_pressed("back")
		if skip:
			_save_t = SAVE_TIME - 0.001
		return
	var p := get_global_mouse_position()
	if event is InputEventMouseMotion:
		var hover := _button_at(p)
		if hover != _hover:
			_hover = hover
			if hover >= 0:
				_selected = hover
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
			return
		var hit := _button_at(p)
		if hit >= 0:
			close(hit)
		elif not _box.has_point(p):
			close()
		elif _buttons.size() == 1:
			close(0)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("menu_up"):
		_selected = posmod(_selected - 1, _buttons.size())
		queue_redraw()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("menu_down"):
		_selected = posmod(_selected + 1, _buttons.size())
		queue_redraw()
	elif event.is_action_pressed("confirm") or event.is_action_pressed("jump"):
		close(_selected)
	elif event.is_action_pressed("back"):
		close()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_CENTER * 2.0), Color(0, 0, 0, 0.35))
	Px.bevel(self, _box)
	var bar := Rect2(_box.position + Vector2(3, 3), Vector2(_box.size.x - 6, 13))
	draw_rect(bar, Px.NAVY)
	PixelFont.draw(self, bar.position + Vector2(5, 3), _title, Color.WHITE)

	var icon_pos := _box.position + Vector2(14, 26)
	match _icon:
		"save":
			GoalIcon.draw_icon(self, icon_pos, 1.0)
		"pip":
			Player.draw_pip(self, icon_pos + Vector2(0, -2), "idle", 1.5)
		"error", "ask":
			draw_circle(icon_pos + Vector2(8, 8), 8.0, ICON_ERROR if _icon == "error" else ICON_INFO)
			PixelFont.draw(self, icon_pos + Vector2(6, 5), "X" if _icon == "error" else "?", Color.WHITE)
		_:
			draw_circle(icon_pos + Vector2(8, 8), 8.0, ICON_INFO)
			PixelFont.draw(self, icon_pos + Vector2(6, 5), "i", Color.WHITE)

	if is_saving():
		_draw_save_bar()
		if _picture != null:
			_draw_picture()
		return
	for i in _lines.size():
		var color := Px.ERROR if i == 0 and _icon == "error" else Px.TEXT
		PixelFont.draw(self, _box.position + Vector2(42, 28 + i * PixelFont.LINE_HEIGHT), _lines[i], color)

	for i in _buttons.size():
		var r := _button_rect(i)
		Px.bevel(self, r)
		if i == _selected:
			Px.outline(self, r.grow(1), Px.NAVY)
		PixelFont.draw_centered(self, r.get_center().x, r.position.y + 6, _buttons[i], Px.TEXT)

	if _picture != null:
		_draw_picture()
	if _stamp and _save_t >= SAVE_TIME:
		_draw_stamp()


## The drawing with its missing tiles still eaten by glitch static, and the caption under it.
func _draw_picture() -> void:
	var k := PICTURE_SCALE
	var size := Vector2(_picture.get_size()) * k
	var at := Vector2(roundf(_box.get_center().x - size.x / 2.0), _box.position.y + 30 + _lines.size() * PixelFont.LINE_HEIGHT)
	if is_saving():
		at.y = _box.position.y + 30 + 3 * PixelFont.LINE_HEIGHT
	Px.outline(self, Rect2(at, size).grow(1), Px.TEXT)
	draw_texture_rect(_picture, Rect2(at, size), false)
	var frame := int(Time.get_ticks_msec() / 90)
	var back := 0
	for tile in Landscape.TILES:
		var r := Landscape.tile_rect(tile)
		var shown: bool = _tiles_back[tile]
		var wipe := 1.0
		if tile == _new_tile:
			wipe = clampf((_picture_time - TILE_DELAY) / TILE_WIPE, 0.0, 1.0)
		if shown and wipe >= 1.0:
			back += 1
		if shown and wipe >= 1.0:
			continue
		# Glitch static over the part of the tile that is not back yet (the wipe runs top to bottom).
		var from := int(r.size.y * wipe) if shown else 0
		Landscape.draw_static(self, at, k, tile, frame, from)
		if shown and wipe > 0.0:
			draw_rect(Rect2(at + Vector2(r.position.x, r.position.y + from) * k - Vector2(0, 2), Vector2(r.size.x * k, 4)), Color.WHITE)
	_draw_pop(at, k)
	var caption := "The drawing: %d of %d pieces back" % [back, Landscape.TILES]
	if back >= Landscape.TILES:
		caption = "The drawing is whole again!"
	PixelFont.draw_centered(self, _box.get_center().x, at.y + size.y + 5, caption, Px.TEXT_DIM)


func _draw_pop(at: Vector2, k: int) -> void:
	var p := (_picture_time - TILE_DELAY - TILE_WIPE) / TILE_POP
	if _new_tile < 0 or p < 0.0 or p > 1.0:
		return
	var r := Landscape.tile_rect(_new_tile)
	var area := Rect2(at + Vector2(r.position) * k, Vector2(r.size) * k)
	draw_rect(area, Color(1, 1, 1, 0.5 * (1.0 - p)))
	Px.outline(self, area.grow(1 + 8.0 * (1.0 - p)), Color("#f2c14e"), 2.0)


func _draw_save_bar() -> void:
	var at := _box.position + Vector2(42, 30)
	PixelFont.draw(self, at, _save_label, Px.TEXT)
	var bar := Rect2(at + Vector2(0, 14), Vector2(WIDTH - 62, 14))
	Px.bevel(self, bar, false, Color.WHITE)
	var w := (bar.size.x - 4) / SEGMENTS
	for i in _segments(_save_t):
		draw_rect(Rect2(bar.position + Vector2(2 + i * w + 1, 2), Vector2(w - 2, bar.size.y - 4)), Px.NAVY)


## A big gold floppy that falls onto the top right corner of the box and settles, clear of the text.
func _draw_stamp() -> void:
	var k := clampf((_save_t - SAVE_TIME) / STAMP_TIME, 0.0, 1.0)
	var scale := lerpf(6.0, 2.0, k * k)
	var size := Vector2(14, 14) * scale
	var center := Vector2(_box.end.x - 4, _box.position.y + 1)
	GoalIcon.draw_icon(self, (center - size / 2.0).round(), scale, true)
