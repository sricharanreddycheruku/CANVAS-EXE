class_name LevelSelect
extends Node2D
## The level list.
## Saved levels show a floppy disk, the next new level is open, the rest are locked.
## A preview pane on the right shows a small map of the file under the mouse; locked files are
## shown pixelated beyond recognition until they are unlocked.

signal level_chosen(index: int)
signal locked_clicked(index: int)
## The "Make a level" button: open the level editor.
signal editor_chosen

const BOX := Rect2(16, 12, 480, 264)
const PANEL := Color("#fffdf6")
const LIST_POS := Vector2(26, 50)
const LIST_W := 340
const ROW_H := 22
const EDITOR_BUTTON := Rect2(378, 31, 108, 16)
## The preview: 3 screen pixels per canvas cell, and the block size used to hide locked files.
const PREVIEW := Rect2(374, 50, 102, 60)
const PREVIEW_CELL := 3
const LOCKED_BLOCK := 4
const WORLD_NAMES = ["Hills", "Caves", "Blocks", "Glitch"]
const PAGE = [
	"kkkkkkk...",
	"kwwwwwkk..",
	"kwwwwwkwk.",
	"kwwwwwkkkk",
	"kwwwwwwwwk",
	"kwkkkkkkwk",
	"kwwwwwwwwk",
	"kwkkkkkkwk",
	"kwwwwwwwwk",
	"kwkkkkwwwk",
	"kwwwwwwwwk",
	"kwwwwwwwwk",
	"kkkkkkkkkk",
]
const LOCK = [
	"..kkkkkk..",
	".kk....kk.",
	".k......k.",
	".k......k.",
	"kkkkkkkkkk",
	"kssssssssk",
	"kssskksssk",
	"kssskksssk",
	"kssssssssk",
	"kkkkkkkkkk",
]
const ICON_COLORS = {"k": Color("#23222e"), "w": Color("#ffffff"), "s": Color("#aab2bd")}

## Rows shown at once. The list scrolls with the mouse wheel when there are more files than this.
const VISIBLE_ROWS := 9

var names: Array[String] = []
## Each level's par ink (0 = no gold to earn), same order as `names`.
var pars: Array[int] = []
## Each level's LevelData (for the preview), same order as `names`.
var levels: Array = []
var _thumbs := {}
var progress: Progress
var _hover := -1
var _top := 0
var _button_hover := false


func setup(p_names: Array[String], p_progress: Progress, p_pars: Array[int] = [],
		p_levels: Array = []) -> void:
	names = p_names
	pars = p_pars
	levels = p_levels
	_thumbs.clear()
	progress = p_progress
	_hover = -1
	# Open the list around the next file to play, so it is on screen.
	var next := progress.next_level(Progress.STORY) - 1
	_top = clampi(next - VISIBLE_ROWS / 2, 0, _max_top())
	queue_redraw()


func _max_top() -> int:
	return maxi(names.size() - VISIBLE_ROWS, 0)


func _visible_count() -> int:
	return mini(names.size(), VISIBLE_ROWS)


func _scroll(step: int) -> void:
	_top = clampi(_top + step, 0, _max_top())
	_hover = -1
	queue_redraw()


func _row_rect(i: int) -> Rect2:
	return Rect2(LIST_POS + Vector2(2, 2 + (i - _top) * ROW_H), Vector2(LIST_W - 4, ROW_H))


func _row_at(p: Vector2) -> int:
	for i in range(_top, _top + _visible_count()):
		if _row_rect(i).has_point(p):
			return i
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var at := get_local_mouse_position()
	if event is InputEventMouse:
		at = (make_input_local(event) as InputEventMouse).position
	var row := _row_at(at)
	var on_button := EDITOR_BUTTON.has_point(at)
	var on_unlock := _unlock_rect().has_point(at)
	if event is InputEventMouseMotion:
		if row != _hover or on_button != _button_hover:
			_hover = row
			_button_hover = on_button
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			get_viewport().set_input_as_handled()
			_scroll(-1)
			return
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			get_viewport().set_input_as_handled()
			_scroll(1)
			return
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and on_unlock:
			get_viewport().set_input_as_handled()
			_toggle_unlock()
			return
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and on_button:
			get_viewport().set_input_as_handled()
			editor_chosen.emit()
			return
		if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or row < 0:
			return
		get_viewport().set_input_as_handled()
		if progress.is_unlocked(row + 1):
			level_chosen.emit(row + 1)
		else:
			locked_clicked.emit(row + 1)
	elif event is InputEventKey and event.pressed and not event.is_echo():
		if (event as InputEventKey).physical_keycode == KEY_U:
			get_viewport().set_input_as_handled()
			_toggle_unlock()


func _toggle_unlock() -> void:
	progress.unlock_all = not progress.unlock_all
	_thumbs.clear()
	queue_redraw()


func _unlock_tag() -> String:
	return "[U] All Unlocked" if progress.unlock_all else "[U] Unlock All"


func _unlock_rect() -> Rect2:
	return Rect2(BOX.position + Vector2(100, 14), Vector2(PixelFont.width(_unlock_tag()), 12))


func _draw() -> void:
	draw_rect(BOX, PANEL)
	Px.outline(self, BOX, Px.DARK)
	PixelFont.draw(self, BOX.position + Vector2(10, 12), "Levels", Px.TEXT, 2)
	var unlock_col := Px.NAVY if progress.unlock_all else Px.TEXT_DIM
	PixelFont.draw(self, BOX.position + Vector2(100, 16), _unlock_tag(), unlock_col)
	draw_rect(EDITOR_BUTTON, Color("#e4dcc8") if _button_hover else Color("#f1ece0"))
	Px.outline(self, EDITOR_BUTTON, Px.NAVY if _button_hover else Px.SHADOW)
	PixelFont.draw_centered(self, EDITOR_BUTTON.get_center().x, EDITOR_BUTTON.position.y + 5, "Make a level (E)", Px.TEXT)

	var list := Rect2(LIST_POS, Vector2(LIST_W, _visible_count() * ROW_H + 4))
	draw_rect(list, Color.WHITE)
	Px.outline(self, list, Px.SHADOW)
	for i in range(_top, _top + _visible_count()):
		_draw_row(i)
	if _top > 0:
		_draw_arrow(Vector2(list.end.x - 12, list.position.y + 6), true)
	if _top < _max_top():
		_draw_arrow(Vector2(list.end.x - 12, list.end.y - 8), false)

	_draw_preview()

	var footer_y := list.end.y + 8
	var saved := "%d/%d saved   gold %d/%d" % [progress.cleared_count(), Progress.STORY, progress.gold_count(), Progress.STORY]
	PixelFont.draw(self, Vector2(LIST_POS.x, footer_y), saved, Px.TEXT)
	var keys := "Enter: continue   Esc: back"
	PixelFont.draw(self, Vector2(BOX.end.x - 10 - PixelFont.width(keys), footer_y), keys, Px.TEXT_DIM)


## The file under the mouse, or the next file to play when the mouse is elsewhere.
func _preview_index() -> int:
	if _hover >= 0:
		return _hover
	return clampi(progress.next_level(Progress.STORY) - 1, 0, names.size() - 1)


func _draw_preview() -> void:
	draw_rect(PREVIEW, Color.WHITE)
	Px.outline(self, PREVIEW, Px.SHADOW)
	var i := _preview_index()
	if i < 0 or i >= levels.size():
		return
	var unlocked := progress.is_unlocked(i + 1)
	var tex := _thumb(i, unlocked)
	draw_texture_rect(tex, Rect2(PREVIEW.position + Vector2(3, 3),
			Vector2(CanvasModel.W, CanvasModel.H) * PREVIEW_CELL), false)
	var data: LevelData = levels[i]
	var y := PREVIEW.end.y + 6
	PixelFont.draw(self, Vector2(PREVIEW.position.x, y), "World %d" % data.world, Px.NAVY)
	PixelFont.draw(self, Vector2(PREVIEW.position.x, y + 11), WORLD_NAMES[data.world - 1], Px.TEXT)
	if not unlocked:
		var lines := ["Save the file", "before it", "to unlock."]
		for n in lines.size():
			PixelFont.draw(self, Vector2(PREVIEW.position.x, y + 28 + n * 11), lines[n], Px.TEXT_DIM)
		return
	PixelFont.draw(self, Vector2(PREVIEW.position.x, y + 28), "Ink: %d" % data.ink, Px.TEXT)
	if data.par > 0:
		PixelFont.draw(self, Vector2(PREVIEW.position.x, y + 39), "Gold: %d ink" % data.par, Color("#b07d12"))
	if not data.tools.is_empty():
		PixelFont.draw(self, Vector2(PREVIEW.position.x, y + 50), "Tools: %d" % data.tools.size(), Px.TEXT_DIM)


## A small map of a level: one pixel per cell, with Pip's start and the floppy marked.
## Locked levels are averaged into big blocks so they cannot be read yet.
func _thumb(i: int, unlocked: bool) -> ImageTexture:
	var key := "%d:%s" % [i, unlocked]
	if _thumbs.has(key):
		return _thumbs[key]
	var data: LevelData = levels[i]
	var w := CanvasModel.W
	var h := CanvasModel.H
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Mat.color(data.cells[y * w + x]))
	if unlocked:
		img.set_pixel(data.spawn.x, data.spawn.y, Color("#f08aa0"))
		img.set_pixel(data.goal.x, data.goal.y, Color("#3a64d6"))
	else:
		for by in range(0, h, LOCKED_BLOCK):
			for bx in range(0, w, LOCKED_BLOCK):
				var sum := Color(0, 0, 0, 0)
				var n := 0
				for y in range(by, mini(by + LOCKED_BLOCK, h)):
					for x in range(bx, mini(bx + LOCKED_BLOCK, w)):
						sum += img.get_pixel(x, y)
						n += 1
				var avg := (sum / n).lerp(Px.FACE, 0.35)
				avg.a = 1.0
				for y in range(by, mini(by + LOCKED_BLOCK, h)):
					for x in range(bx, mini(bx + LOCKED_BLOCK, w)):
						img.set_pixel(x, y, avg)
	var tex := ImageTexture.create_from_image(img)
	_thumbs[key] = tex
	return tex


static func _clock(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(seconds, 60.0)]


## A small scroll arrow at the list's edge, shown when there are rows above or below.
func _draw_arrow(at: Vector2, up: bool) -> void:
	var tip := at + Vector2(0, -3) if up else at + Vector2(0, 3)
	var base := at + Vector2(-4, 3) if up else at + Vector2(-4, -3)
	var other := at + Vector2(4, 3) if up else at + Vector2(4, -3)
	draw_colored_polygon(PackedVector2Array([tip, base, other]), Px.TEXT)


func _draw_row(i: int) -> void:
	var r := _row_rect(i)
	var index := i + 1
	var unlocked := progress.is_unlocked(index)
	var cleared := progress.is_cleared(index)
	var hovered := i == _hover and unlocked
	if hovered:
		draw_rect(r, Color("#dfe6f7"))
	var icon_pos := r.position + Vector2(5, 4)
	if cleared:
		GoalIcon.draw_icon(self, icon_pos, 1.0, progress.has_gold(index))
	elif unlocked:
		Px.sprite(self, icon_pos + Vector2(2, 0), PAGE, ICON_COLORS)
	else:
		Px.sprite(self, icon_pos + Vector2(2, 2), LOCK, ICON_COLORS)

	var text_color := Px.NAVY if hovered else (Px.TEXT if unlocked else Px.SHADOW)
	PixelFont.draw(self, r.position + Vector2(28, 7), names[i], text_color)
	var status := "saved" if cleared else ("new" if unlocked else "locked")
	var par := pars[i] if i < pars.size() else 0
	if cleared and progress.has_gold(index):
		status = "GOLD"
	elif cleared and par > 0:
		status = "gold: %d ink" % par
	if cleared and progress.best_time(index) >= 0.0:
		status = "%s  %s" % [_clock(progress.best_time(index)), status]
	var status_color := Color("#b07d12") if status.ends_with("GOLD") else (Px.NAVY if cleared else Px.TEXT_DIM)
	# The status column leaves room for the scroll arrows at the list's right edge.
	var inset := 20.0 if _max_top() > 0 else 8.0
	PixelFont.draw(self, Vector2(r.end.x - inset - PixelFont.width(status), r.position.y + 7), status, status_color)
