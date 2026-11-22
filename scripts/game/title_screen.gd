class_name TitleScreen
extends Node2D
## The welcome canvas: logo, Pip and the controls, drawn over the title scene's pixels.

const LOGO_SHADOW := Color("#f2c14e")
const CONTROLS = [
	[["A", "D"], "move"],
	[["W", "Space"], "jump"],
	[["LMB"], "use tool"],
	[["RMB"], "pick colour"],
	[["1", "2", "3", "4", "5"], "tools"],
	[["Z", "Y"], "undo / redo"],
	[["R"], "restart"],
	[["Esc"], "pause"],
]

## The drawing behind the logo that comes back one piece per saved file, with glitch static on the rest.
## It stops above the title ground and is veiled in paper colour so the text stays readable.
const PICTURE_LIMIT := 60
const VEIL := 0.66

var _picture: Texture2D
var _tiles_back: Array[bool] = []
var _time := 0.0
## Every file saved with a gold floppy: Pip wears a crown.
var crowned := false
## Seconds since the title last appeared; the logo wave eases in so the cold open hands over smoothly.
var _shown := 0.0


func set_picture(tex: Texture2D, tiles_back: Array[bool]) -> void:
	_picture = tex
	_tiles_back = tiles_back


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_shown = 0.0


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_shown += delta
		queue_redraw()


func _draw() -> void:
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var ink := Mat.color(Mat.BLACK)
	_draw_picture()
	_draw_backing(mid)
	_draw_logo(mid, ink)
	PixelFont.draw_centered(self, mid, 68, "a platformer inside a paint program", Px.TEXT_DIM)

	var bob := roundf(sin(_time * 3.0) * 2.0)
	Player.draw_pip(self, Vector2(mid - 15, 86 + bob), "idle", 3.0)
	if crowned:
		Player.draw_crown(self, Vector2(mid - 15, 86 + bob), 3.0)

	var box := Rect2(mid - 160, 132, 320, 84)
	Px.bevel(self, box, false, Color("#fffdf6"))
	for i in CONTROLS.size():
		var at := box.position + Vector2(10 + (i % 2) * 160, 7 + (i / 2) * 19)
		var w := Px.keycaps(self, at, CONTROLS[i][0])
		PixelFont.draw(self, at + Vector2(w + 5, 3), CONTROLS[i][1], ink)

	if fmod(_time, 1.0) < 0.7:
		PixelFont.draw_centered(self, mid, 226, "Click or press Enter to start", ink)


## A soft paper plate under the logo and subtitle so they read on top of the picture or the static.
func _draw_backing(mid: float) -> void:
	var plate := Rect2(mid - 172, 14, 344, 66)
	var cream := Color("#fffdf6")
	draw_rect(plate, Color(cream, 0.9))
	draw_rect(plate.grow(-2), Color(cream, 0.95))
	Px.outline(self, plate, Color(Px.TEXT_DIM, 0.6))


## The logo letters ride a slow wave, and a white shine runs across them every few seconds.
func _draw_logo(mid: float, ink: Color) -> void:
	var text := "CANVAS.EXE"
	var x := mid - PixelFont.width(text, 5) / 2.0
	var ease := clampf(_shown - 0.6, 0.0, 1.0)
	var shine := fmod(_time, 4.0) * 6.0 - 3.0
	for i in text.length():
		var ch := text[i]
		var y := 24.0 + roundf(sin(_time * 3.0 - i * 0.55) * 2.0 * ease)
		var at := Vector2(x + i * PixelFont.ADVANCE * 5, y)
		PixelFont.draw(self, at + Vector2(3, 3), ch, LOGO_SHADOW, 5)
		var glow := clampf(1.0 - absf(shine - i), 0.0, 1.0) * ease
		PixelFont.draw(self, at, ch, ink.lerp(Color("#3a64d6"), glow * 0.8), 5)


func _draw_picture() -> void:
	if _picture == null:
		return
	var k := Landscape.SCALE
	var area := Vector2(Landscape.W, PICTURE_LIMIT) * k
	draw_texture_rect_region(_picture, Rect2(Vector2.ZERO, area), Rect2(0, 0, Landscape.W, PICTURE_LIMIT))
	var frame := int(_time * 10.0)
	for tile in Landscape.TILES:
		if not _tiles_back[tile]:
			Landscape.draw_static(self, Vector2.ZERO, k, tile, frame, 0, PICTURE_LIMIT)
	# The veil eases in after the cold open, which ends on the full static picture.
	var veil := lerpf(1.0, VEIL, clampf(_shown / 1.2, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, area), Color(CanvasView.PAPERS[0], veil))
