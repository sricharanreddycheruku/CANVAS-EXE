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

var _time := 0.0
## Every file saved with a gold floppy: Pip wears a crown.
var crowned := false
## Seconds since the title last appeared; the logo wave eases in so the cold open hands over smoothly.
var _shown := 0.0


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
