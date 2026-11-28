class_name EndingScreen
extends Node2D
## The finale, shown once every file is saved: a plain "All files saved" with the totals and the
## credits. Pip hops on the spot.

const CREDITS := [
	"Made for Synergy '26 Game Dev",
	"Team lowfps: Sricharan Reddy, Kartheek",
	"Godot 4.7, GDScript, art and sound all made in code",
	"Thanks for playing!",
]
const PIP_SCALE := 3.0

var _time := 0.0
## Shown under the title, e.g. "16 files saved, 9 gold floppies".
var stats := ""
## Every file saved with a gold floppy: Pip wears a crown.
var crowned := false
## False when the ending is reached with some files unsaved: the heading shows the count instead.
var all_saved := true


func start() -> void:
	_time = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var ink := Mat.color(Mat.BLACK)
	var heading := "ALL FILES SAVED" if all_saved else "THE END"
	PixelFont.draw_centered(self, mid + 3, 27, heading, TitleScreen.LOGO_SHADOW, 4)
	PixelFont.draw_centered(self, mid, 24, heading, ink, 4)
	PixelFont.draw_centered(self, mid, 62, stats, Px.TEXT_DIM)
	var hop := -14.0 * absf(sin(_time * 3.0)) if fmod(_time, 2.4) < 1.2 else 0.0
	var pos := Vector2(mid - 21, 88 + hop)
	Player.draw_pip(self, pos, "idle", PIP_SCALE)
	if crowned:
		Player.draw_crown(self, pos, PIP_SCALE)
	var box := Rect2(mid - 180, 146, 360, 76)
	Px.bevel(self, box, false, Color("#fffdf6"))
	for i in CREDITS.size():
		PixelFont.draw_centered(self, mid, box.position.y + 8 + i * 15, CREDITS[i], ink)
	if fmod(_time, 1.0) < 0.7:
		PixelFont.draw_centered(self, mid, 236, "Press Enter", Px.TEXT_DIM)
