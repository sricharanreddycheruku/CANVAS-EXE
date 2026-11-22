class_name EndingScreen
extends Node2D
## The finale, shown once every file is saved: the drawing from the opening scene grows back
## outward from Pip, then the closing logo, the stats and the credits fade in.

const CREDITS := [
	"GLITCH.EXE has been deleted. Pip saved the drawing.",
	"Made for Synergy '26 Game Dev",
	"Team lowfps: Sricharan Reddy, Kartheek",
	"Godot 4.7, GDScript, art and sound all made in code",
	"Thanks for playing!",
]
## Picture pixel the drawing grows back from (where Pip stands), and how fast it spreads.
const ORIGIN := Vector2i(64, 27)
const GROW_SPEED := 30.0
const GROW_NOISE := 0.4
const SPARKLE := 0.15
const SPARKS = [Color("#ffffff"), Color("#fff3a0"), Color("#f2c14e")]
const TEXT_AT := 2.6
const TEXT_FADE := 0.6

var _time := 0.0
## Shown under the title, e.g. "21 files saved, 14 gold".
var stats := "all files saved"
## Every file saved with a gold floppy: Pip wears a crown and the credits say so.
var crowned := false
var _base: Image
var _img: Image
var _tex: ImageTexture
var _grow: PackedFloat32Array
var _grown := false
var _text := Node2D.new()


func _ready() -> void:
	add_child(_text)
	_text.draw.connect(_draw_text)


func start() -> void:
	if _base == null:
		_base = Landscape.make()
		_img = Image.create(Landscape.W, Landscape.H, false, Image.FORMAT_RGBA8)
		_tex = ImageTexture.create_from_image(_img)
		_grow.resize(Landscape.W * Landscape.H)
		for y in Landscape.H:
			for x in Landscape.W:
				var noise := fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				_grow[y * Landscape.W + x] = Vector2(x, y).distance_to(ORIGIN) / GROW_SPEED \
						+ noise * GROW_NOISE
	_time = 0.0
	_grown = false
	_img.fill(Color.TRANSPARENT)
	_update_picture()


func _process(delta: float) -> void:
	if not visible:
		return
	var was := _time
	_time += delta
	if was < TEXT_AT and _time >= TEXT_AT:
		Sfx.play("save")
	if not _grown:
		_update_picture()
	_text.modulate.a = clampf((_time - TEXT_AT) / TEXT_FADE, 0.0, 1.0)
	queue_redraw()
	_text.queue_redraw()


func _update_picture() -> void:
	if _img == null:
		return
	var all_done := true
	for y in Landscape.H:
		for x in Landscape.W:
			var since := _time - _grow[y * Landscape.W + x]
			var c := Color.TRANSPARENT
			if since >= SPARKLE:
				c = _base.get_pixel(x, y)
			else:
				all_done = false
				if since >= 0.0:
					c = SPARKS[randi() % SPARKS.size()]
			_img.set_pixel(x, y, c)
	_tex.update(_img)
	_grown = all_done


func _draw() -> void:
	if _tex != null:
		draw_texture_rect(_tex, Rect2(0, 0, Landscape.W * Landscape.SCALE, Landscape.H * Landscape.SCALE), false)
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var bob := roundf(sin(_time * 3.0) * 2.0)
	var frame := "jump" if _time > TEXT_AT and fmod(_time, 1.2) < 0.6 else "idle"
	Player.draw_pip(self, Vector2(mid - 15, 86 + bob), frame, 3.0)
	if crowned:
		Player.draw_crown(self, Vector2(mid - 15, 86 + bob), 3.0)


func _draw_text() -> void:
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var ink := Mat.color(Mat.BLACK)
	PixelFont.draw_centered(_text, mid + 3, 27, "THE END", TitleScreen.LOGO_SHADOW, 5)
	PixelFont.draw_centered(_text, mid, 24, "THE END", ink, 5)
	PixelFont.draw_centered(_text, mid, 68, stats, Px.TEXT_DIM)

	var lines: Array = CREDITS.duplicate()
	if crowned:
		lines.insert(1, "PERFECT! Every floppy is gold.")
	var box := Rect2(mid - 170, 136, 340, 14 + lines.size() * 12)
	Px.bevel(_text, box, false, Color("#fffdf6"))
	for i in lines.size():
		var color := Color("#b07d12") if crowned and i == 1 else ink
		PixelFont.draw_centered(_text, mid, box.position.y + 7 + i * 12, lines[i], color)

	if fmod(_time, 1.0) < 0.7:
		PixelFont.draw_centered(_text, mid, 226, "Enter: open the file list", ink)
