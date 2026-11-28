class_name WindowFrame
extends Node2D
## The game HUD around the canvas: tool buttons on the left, the current colour and the ink meter
## on the right, with the file name underneath. Draws everything in code and reports clicks as
## signals. The level editor adds a palette row along the bottom.

signal tool_pressed(tool: String)
signal color_pressed(material: int)
signal undo_pressed
signal redo_pressed
signal restart_pressed

const SCREEN := Vector2(640, 360)
const CANVAS_RECT := Rect2(64, 12, 512, 288)
const SIDE_CENTER := 608.0
## Both side columns are 40 px wide, 12 px from the canvas and from the screen edge, and span the
## canvas height.
## The tools the level gives Pip stack from the top, in this order; the rest are not shown.
const TOOL_KEYS = ["pencil", "eraser", "picker", "fill", "select"]
const ACTION_KEYS = ["undo", "redo", "restart"]
const BUTTON_STEP := 34
## How far the menu canvas sits below the game canvas (game.gd uses the same value).
const MENU_DROP := 24.0
const COLOR_BOX := Rect2(588, 12, 40, 28)
const INK_BAR := Rect2(598, 48, 20, 202)
const INK_DROP = [
	"...kk...",
	"...kk...",
	"..kkkk..",
	"..kkkk..",
	".kkkkkk.",
	"kkkwkkkk",
	"kkwkkkkk",
	"kkkkkkkk",
	".kkkkkk.",
	"..kkkk..",
]
const TOOL_NAMES = {"pencil": "Pencil", "eraser": "Eraser", "picker": "Eyedropper", "fill": "Fill", "select": "Select"}
## Most ink the level editor lets a file give the player.
const EDITOR_INK_MAX := 60
## Hover text for the level editor's tool buttons, which work differently there.
const EDITOR_TIPS = {
	"pencil": "Pencil (1): paint any material. Nothing costs ink while you edit.",
	"eraser": "Eraser (2): clear pixels back to paper, locked ones too.",
	"picker": "Eyedropper (3): pick a material from the canvas. Right-click works too.",
	"fill": "Fill Bucket (4): fill a whole connected area with one material.",
	"restart": "New (R): start again from a blank file.",
}
const HOTKEYS = {"pencil": "1", "eraser": "2", "picker": "3", "fill": "4", "select": "5", "undo": "Z", "redo": "Y", "restart": "R"}
const ICON_SCALE := 2.0

const ICON_COLORS = {
	"k": Color("#23222e"),
	"y": Color("#f2c14e"),
	"p": Color("#f08ca8"),
	"s": Color("#aab2bd"),
	"t": Color("#e8c9a0"),
	"w": Color("#ffffff"),
	"b": Color("#3e8ede"),
	"d": Color("#5a5a66"),
}
const ICONS = {
	"pencil": [
		"..........k.",
		".........kpk",
		"........kpk.",
		".......sss..",
		"......kyk...",
		".....kyk....",
		"....kyk.....",
		"...kyk......",
		"..ktk.......",
		".kk.........",
		"k...........",
	],
	"eraser": [
		"kkkkkkkkkkkk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kppppbbbbbbk",
		"kkkkkkkkkkkk",
	],
	"picker": [
		"..kkk..",
		".kdddk.",
		".kdddk.",
		".kkkkk.",
		"..kwk..",
		"..kwk..",
		"..kbk..",
		"..kbk..",
		"..kbk..",
		"...k...",
		".......",
		"...b...",
	],
	"fill": [
		"...kkkkk...",
		"..k.....k..",
		".kkkkkkkkk.",
		".kbbbbbbbkb",
		".kwwwwwwwkb",
		".kwwwwwwwk.",
		".kwwwwwwwkb",
		"..kwwwwwk..",
		"..kkkkkkk..",
	],
	"select": [
		"....k....",
		"...kkk...",
		"..k.k.k..",
		".kk.k.kk.",
		"kkkkbkkkk",
		".kk.k.kk.",
		"..k.k.k..",
		"...kkk...",
		"....k....",
	],
	"undo": [
		"...k.......",
		"..kk.......",
		".kkkkkkkk..",
		"..kk.....k.",
		"...k......k",
		"..........k",
		"..........k",
		".........k.",
		"....kkkkk..",
	],
	"redo": [
		".......k...",
		".......kk..",
		"..kkkkkkkk.",
		".k.....kk..",
		"k......k...",
		"k..........",
		"k..........",
		".k.........",
		"..kkkkk....",
	],
	"restart": [
		"...kkkk.k.",
		"..k....kk.",
		".k....kkk.",
		".k........",
		".k........",
		".k......k.",
		".k......k.",
		"..k....k..",
		"...kkkk...",
	],
}

var level: LevelData
var level_index := 0
var level_count := 0
var history: History
var tools: ToolController
## True on the title and level-list screens, where no level is loaded.
var menu_mode := true
## Level editor layout: every material in the palette, and the ink the player will get.
var editor := false
var editor_ink := 0

var _message := ""
var _message_is_error := false
var _message_time := 0.0
var _hovered := ""
var _ink_flash := 0.0
var _ink_pulse := 0.0
## A short one-pixel jiggle of the meter whenever the ink amount changes.
var _jiggle := 0.0
var _last_ink := -1
## Time for the slow red pulse on the meter while ink is low (a fifth or less left).
var _low_t := 0.0


func set_level(p_level: LevelData, index: int, count: int, p_history: History,
		p_tools: ToolController) -> void:
	level = p_level
	level_index = index
	level_count = count
	history = p_history
	tools = p_tools
	menu_mode = false
	_last_ink = -1
	_message = ""
	queue_redraw()


## Shows a screen with no level loaded (title, level list or ending).
func set_menu() -> void:
	menu_mode = true
	_message = ""
	_hovered = ""
	queue_redraw()


func show_message(text: String, is_error := false) -> void:
	_message = text
	_message_is_error = is_error
	_message_time = 4.0
	queue_redraw()


func flash_ink() -> void:
	_ink_flash = 1.0


## Refunded ink is on its way: the meter glows as the drops arrive.
func pulse_ink() -> void:
	_ink_pulse = 0.95


func _process(delta: float) -> void:
	if history != null and not menu_mode:
		if _last_ink >= 0 and history.ink != _last_ink:
			_jiggle = 0.25
		_last_ink = history.ink
	if _jiggle > 0.0:
		_jiggle -= delta
		queue_redraw()
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message = ""
			queue_redraw()
	if _ink_pulse > 0.0:
		_ink_pulse -= delta
		queue_redraw()
	if _ink_flash > 0.0:
		_ink_flash -= delta
		queue_redraw()
	if _ink_low():
		_low_t += delta
		queue_redraw()


func _ink_low() -> bool:
	return not editor and not menu_mode and history != null and history.max_ink >= 4 \
			and history.ink * 5 <= history.max_ink


func _unhandled_input(event: InputEvent) -> void:
	if menu_mode:
		return
	var hit := ""
	if event is InputEventMouse:
		hit = _hit_test(make_input_local(event).position)
	if event is InputEventMouseMotion:
		if hit != _hovered:
			_hovered = hit
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or hit.is_empty():
			return
		get_viewport().set_input_as_handled()
		if hit == "undo":
			undo_pressed.emit()
		elif hit == "redo":
			redo_pressed.emit()
		elif hit == "restart":
			restart_pressed.emit()
		elif hit.begins_with("color:"):
			color_pressed.emit(hit.substr(6).to_int())
		else:
			tool_pressed.emit(hit)


## The button's place: tools stack from the top, undo / redo / restart from the bottom.
func _button_rect(key: String) -> Rect2:
	if ACTION_KEYS.has(key):
		return Rect2(12, 300 - 28 - (ACTION_KEYS.size() - 1 - ACTION_KEYS.find(key)) * BUTTON_STEP, 40, 28)
	var slot := 0
	for k in TOOL_KEYS:
		if k == key:
			break
		if _button_shown(k):
			slot += 1
	return Rect2(12, 12 + slot * BUTTON_STEP, 40, 28)


func _button_shown(key: String) -> bool:
	return ACTION_KEYS.has(key) or editor or tools.allowed_tools.has(key)


func _hit_test(p: Vector2) -> String:
	for key in TOOL_KEYS + ACTION_KEYS:
		if _button_shown(key) and _button_rect(key).has_point(p):
			return key
	var swatches := _shown_swatches()
	for i in swatches.size():
		if _swatch_rect(i).has_point(p):
			return "color:%d" % swatches[i]
	return ""


## The palette slots on show: every material in the editor, none while playing.
func _shown_swatches() -> Array:
	return ToolController.EDITOR_PALETTE if editor else []


## A palette swatch: the material, or a small Pip or floppy for the editor markers.
func _draw_swatch(at: Vector2, m: int) -> void:
	if m == ToolController.MARK_PIP:
		draw_rect(Rect2(at, Vector2(16, 16)), Mat.color(Mat.PAPER))
		Player.draw_pip(self, at + Vector2(3, 1), "idle", 1.0)
	elif m == ToolController.MARK_DISK:
		draw_rect(Rect2(at, Vector2(16, 16)), Mat.color(Mat.PAPER))
		GoalIcon.draw_icon(self, at + Vector2(1, 1), 1.0, false)
	else:
		CanvasView.draw_cell(self, at, m)


func _swatch_rect(i: int) -> Rect2:
	return Rect2(CANVAS_RECT.position.x + i * 24, 310, 18, 18)


func _draw() -> void:
	if menu_mode:
		_draw_menu_paper()
		return
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Px.FACE)
	_draw_tool_bar()
	Px.outline(self, CANVAS_RECT.grow(1), Px.DARK)
	_draw_side_panel()
	if editor:
		_draw_palette_bar()
	_draw_bottom_line()


## Menus sit on grid paper that fills the whole view. The lines line up with the menu canvas.
func _draw_menu_paper() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), CanvasView.PAPERS[0])
	var cell := CanvasModel.CELL
	var corner := CANVAS_RECT.position + Vector2(0, MENU_DROP)
	for x in range(int(fposmod(corner.x, cell)), int(SCREEN.x), cell):
		if x != int(corner.x):
			draw_rect(Rect2(x, 0, 1, SCREEN.y), CanvasView.GRID_COLOR)
	for y in range(int(fposmod(corner.y, cell)), int(SCREEN.y), cell):
		if y != int(corner.y):
			draw_rect(Rect2(0, y, SCREEN.x, 1), CanvasView.GRID_COLOR)


func _draw_tool_bar() -> void:
	for key in TOOL_KEYS + ACTION_KEYS:
		if not _button_shown(key):
			continue
		var r := _button_rect(key)
		var enabled := _button_enabled(key)
		var selected: bool = TOOL_NAMES.has(key) and tools.tool == key
		Px.bevel(self, r, not selected, Color("#e4e4e4") if selected else Px.FACE)
		var rows: Array = ICONS[key]
		var size := Px.sprite_size(rows, ICON_SCALE)
		Px.sprite(self, (r.get_center() - size / 2.0 + Vector2(3, 0) + (Vector2.ONE if selected else Vector2.ZERO)).floor(), rows, ICON_COLORS, ICON_SCALE)
		PixelFont.draw(self, r.position + Vector2(3, 3), HOTKEYS[key], Px.TEXT_DIM)
		if not enabled:
			draw_rect(r.grow(-2), Color(Px.FACE, 0.75))
		if _hovered == key and enabled:
			Px.outline(self, r.grow(1), Px.NAVY)


func _button_enabled(key: String) -> bool:
	match key:
		"undo":
			return history.can_undo()
		"redo":
			return history.can_redo()
		"restart":
			return true
		_:
			return tools.allowed_tools.has(key)


func _draw_side_panel() -> void:
	_draw_color_box()
	var shake := Vector2(signf(sin(_jiggle * 60.0)), 0) if _jiggle > 0.0 else Vector2.ZERO
	draw_set_transform(shake)
	var bar := INK_BAR
	var flashing := _ink_flash > 0.0
	var flash_mix := 0.5 - 0.5 * cos(_ink_flash * TAU * 1.5)
	Px.bevel(self, bar, false, Color("#fffdf6"))
	var inner := bar.grow(-2)
	if editor:
		var h := roundf(inner.size.y * minf(editor_ink / float(EDITOR_INK_MAX), 1.0))
		draw_rect(Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), Mat.color(Mat.BLACK))
	elif history.max_ink > 0:
		var h := roundf(inner.size.y * history.ink / float(history.max_ink))
		var fill := Mat.color(Mat.BLACK).lerp(Px.ERROR, flash_mix)
		draw_rect(Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), fill)
	if flashing:
		Px.outline(self, bar.grow(1), Color(Px.ERROR, flash_mix), 2.0)
	elif _ink_pulse > 0.0 and _ink_pulse < 0.4:
		Px.outline(self, bar.grow(1), Color(Px.NAVY, _ink_pulse / 0.4), 2.0)
	elif _ink_low():
		Px.outline(self, bar.grow(1), Color(Px.ERROR, 0.3 + 0.7 * (0.5 + 0.5 * sin(_low_t * 7.0))), 2.0)
	var drop_color := Px.ERROR if flashing or _ink_low() else Mat.color(Mat.BLACK)
	Px.sprite(self, Vector2(SIDE_CENTER - 4, 254), INK_DROP, {"k": drop_color, "w": Color("#fffdf6")})
	draw_set_transform(Vector2.ZERO)
	_draw_gold_tick(inner)
	var ink_text := str(editor_ink) if editor else str(history.ink)
	PixelFont.draw_centered(self, SIDE_CENTER, 280, ink_text, Px.ERROR if flashing or _ink_low() else Px.TEXT, 2)


## The colour the pencil and fill will use, in a box like the tool buttons. It appears once Pip has
## picked one, and is not drawn on levels with neither tool.
func _draw_color_box() -> void:
	if editor or tools.color < 0 or not (tools.allowed_tools.has("pencil") or tools.allowed_tools.has("fill")):
		return
	Px.bevel(self, COLOR_BOX, false, Color("#fffdf6"))
	var swatch := Rect2(COLOR_BOX.get_center() - Vector2(8, 8), Vector2(16, 16))
	CanvasView.draw_cell(self, swatch.position, tools.color)
	Px.outline(self, swatch.grow(1), Px.DARK)


## A small gold mark on the meter: keep the ink above it for the gold floppy.
func _draw_gold_tick(inner: Rect2) -> void:
	if editor or level_index == 0 or level.par <= 0 or level.par >= history.max_ink:
		return
	var y := roundf(inner.end.y - inner.size.y * (history.max_ink - level.par) / float(history.max_ink))
	draw_rect(Rect2(inner.position.x - 7, y - 1, 5, 2), Color("#d9a21f"))


func _draw_palette_bar() -> void:
	var swatches := _shown_swatches()
	for i in swatches.size():
		var m: int = swatches[i]
		var r := _swatch_rect(i)
		Px.bevel(self, r, false)
		_draw_swatch(r.position + Vector2(1, 1), m)
		if tools.color == m:
			Px.outline(self, r.grow(2), Px.NAVY, 2.0)
		elif _hovered == "color:%d" % m:
			Px.outline(self, r.grow(1), Px.NAVY)


## The file name under the canvas, and the latest message (the hint, or the editor's tip) below it.
func _draw_bottom_line() -> void:
	var mid := CANVAS_RECT.get_center().x
	var name := "my_drawings/" + level.file_name
	if level_index > 0:
		name = "Level %d of %d  %s/%s" % [level_index, level_count, LevelData.WORLD_DIRS[level.world - 1], level.file_name]
	PixelFont.draw_centered(self, mid, 334 if editor else 312, name, Px.TEXT)
	if not editor and not level.hint.is_empty():
		var tag := "H: hint"
		PixelFont.draw(self, Vector2(CANVAS_RECT.end.x - PixelFont.width(tag), 312), tag, Px.TEXT_DIM)
	var text := _message
	var color := Px.ERROR if _message_is_error else Px.NAVY
	if text.is_empty() and editor and EDITOR_TIPS.has(_hovered):
		text = EDITOR_TIPS[_hovered]
	elif text.is_empty() and editor:
		text = "Ctrl+C copy   Ctrl+V paste"
		color = Px.TEXT_DIM
	if not text.is_empty():
		PixelFont.draw_centered(self, mid, 346 if editor else 330, text, color)
