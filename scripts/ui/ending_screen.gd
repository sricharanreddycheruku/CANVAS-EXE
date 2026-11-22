class_name EndingScreen
extends Node2D
## The finale, shown once every file is saved: the 21 pieces of the drawing fly back one by one with
## a chime, Pip walks into the finished picture, then the title, the stats and the credits roll in
## a strip at the bottom so the picture stays in view.

const CREDITS := [
	"GLITCH.EXE has been deleted. Pip saved the drawing.",
	"Made for Synergy '26 Game Dev",
	"Team lowfps: Sricharan Reddy, Kartheek",
	"Godot 4.7, GDScript, art and sound all made in code",
	"Thanks for playing!",
]
## Each piece starts TILE_START + n * TILE_EVERY seconds in and flies for TILE_FLY seconds.
const TILE_START := 0.4
const TILE_EVERY := 0.2
const TILE_FLY := 0.5
const FLY_DISTANCE := 240.0
## Pip walks in once the picture is whole, from off screen to WALK_TO (screen x).
const WALK_SPEED := 70.0
const WALK_FROM := -24.0
const WALK_TO := 270.0
const PIP_SCALE := 2.0
## The title, stats and credits strip.
const TEXT_FADE := 0.6
const CREDIT_EVERY := 2.2
## The team line (index 2 of CREDITS) stays; the other lines take turns above it.
const TEAM_LINE := 2
const STRIP := Rect2(70, 244, 372, 38)

var _time := 0.0
## Shown under the title, e.g. "21 files saved, 14 gold".
var stats := "all files saved"
## Every file saved with a gold floppy: Pip wears a crown and the credits say so.
var crowned := false
var _tex: ImageTexture
var _text := Node2D.new()
var _landed := 0


func _ready() -> void:
	add_child(_text)
	_text.draw.connect(_draw_text)


func start() -> void:
	if _tex == null:
		_tex = ImageTexture.create_from_image(Landscape.make())
	_time = 0.0
	_landed = 0


## When piece `n` (0 to 20) touches down.
static func land_time(n: int) -> float:
	return TILE_START + n * TILE_EVERY + TILE_FLY


## When Pip has stopped walking, which is when the title and credits start.
static func walk_end() -> float:
	return land_time(Landscape.TILES - 1) + 0.3 + (WALK_TO - WALK_FROM) / WALK_SPEED


func _process(delta: float) -> void:
	if not visible:
		return
	var was := _time
	_time += delta
	while _landed < Landscape.TILES and _time >= land_time(_landed):
		Sfx.play("pick", minf(0.9 + _landed * 0.05, 2.2), -8.0)
		_landed += 1
	if was < walk_end() and _time >= walk_end():
		Sfx.play("save")
	_text.modulate.a = clampf((_time - walk_end()) / TEXT_FADE, 0.0, 1.0)
	queue_redraw()
	_text.queue_redraw()


## How many pieces are back in place.
func pieces_back() -> int:
	return _landed


func _draw() -> void:
	if _tex == null:
		return
	var k := Landscape.SCALE
	var frame := int(_time * 10.0)
	var flying: Array[int] = []
	for n in Landscape.TILES:
		var tile := Landscape.tile_for_level(n + 1)
		var r := Landscape.tile_rect(tile)
		var area := Rect2(Vector2(r.position) * k, Vector2(r.size) * k)
		if _time >= land_time(n):
			draw_texture_rect_region(_tex, area, Rect2(r))
			var since := _time - land_time(n)
			if since < 0.15:
				draw_rect(area, Color(1, 1, 1, 0.8 * (1.0 - since / 0.15)))
		else:
			Landscape.draw_static(self, Vector2.ZERO, k, tile, frame)
			if _time >= TILE_START + n * TILE_EVERY:
				flying.append(n)
	for n in flying:
		var tile := Landscape.tile_for_level(n + 1)
		var r := Landscape.tile_rect(tile)
		var left := 1.0 - (_time - TILE_START - n * TILE_EVERY) / TILE_FLY
		var away := Vector2.from_angle(n * 2.4) * FLY_DISTANCE * left * left * left
		var area := Rect2(Vector2(r.position) * k + away, Vector2(r.size) * k)
		draw_texture_rect_region(_tex, area, Rect2(r))
		Px.outline(self, area.grow(1), Color.WHITE)
	_draw_pip()


## Pip walks along the front hill and then hops on the spot.
func _draw_pip() -> void:
	var t := _time - land_time(Landscape.TILES - 1) - 0.3
	if t < 0.0:
		return
	var x := minf(WALK_FROM + t * WALK_SPEED, WALK_TO)
	var walking := WALK_FROM + t * WALK_SPEED < WALK_TO
	var frame := "idle"
	if walking:
		frame = "run1" if fmod(t, 0.3) < 0.15 else "run2"
	elif fmod(_time, 1.2) < 0.6 and _time > walk_end():
		frame = "jump"
	var feet := Landscape.hill(int(x / Landscape.SCALE)) * Landscape.SCALE + 12.0
	var pos := Vector2(roundf(x), feet - 14.0 * PIP_SCALE)
	Player.draw_pip(self, pos, frame, PIP_SCALE)
	if crowned:
		Player.draw_crown(self, pos, PIP_SCALE)


func _draw_text() -> void:
	var mid := CanvasModel.W * CanvasModel.CELL / 2.0
	var ink := Mat.color(Mat.BLACK)
	PixelFont.draw_centered(_text, mid + 3, 27, "THE END", TitleScreen.LOGO_SHADOW, 5)
	PixelFont.draw_centered(_text, mid, 24, "THE END", ink, 5)
	PixelFont.draw_centered(_text, mid, 68, stats, Px.TEXT_DIM)

	var lines: Array = CREDITS.duplicate()
	var team: String = lines.pop_at(TEAM_LINE)
	if crowned:
		lines.insert(1, "PERFECT! Every floppy is gold.")
	var shown := mini(int(maxf(_time - walk_end(), 0.0) / CREDIT_EVERY), lines.size() - 1)
	Px.bevel(_text, STRIP, false, Color("#fffdf6"))
	var color := Color("#b07d12") if crowned and shown == 1 else ink
	PixelFont.draw_centered(_text, mid, STRIP.position.y + 5, lines[shown], color)
	PixelFont.draw_centered(_text, mid, STRIP.position.y + 16, team, ink)
	if fmod(_time, 1.0) < 0.7:
		PixelFont.draw_centered(_text, mid, STRIP.position.y + 27, "Enter: open the file list", Px.TEXT_DIM)
