class_name ColdOpen
extends Node2D
## The first thing a new player sees: someone's drawing, eaten pixel by pixel by a glitch
## until only Pip is left, then the logo drops in. Any key or click skips it.

signal finished

const EYES_AT := 2.4
const EAT_START := 3.2
const EAT_SPEED := 34.0
const EAT_NOISE := 0.6
const CRACKLE_FROM := 1.0
const FLICKER := 0.35
const LOGO_AT := 9.8
const END_AT := 11.6
const ORIGIN := Vector2i(28, 26)
const GLITCH = [Color("#ff3df0"), Color("#3df0ff"), Color("#2a1433"), Color("#6b2d8a")]
const CAPTIONS = [
	[0.4, 3.0, "Someone spent all week on this drawing."],
	[3.3, 6.8, "Then something got into the file."],
	[7.2, 9.6, "Only Pip is left. Time to draw it all back."],
]
## Where Pip stands in the picture, and where the title screen draws Pip.
const PIP_X := 50
const TITLE_PIP := Vector2(256 - 15, 86)

var _time := 0.0
var _done := false
var _base: Image
var _img: Image
var _tex: ImageTexture
var _eat: PackedFloat32Array
var _next_sound := 0.0
var _dropped := false


func start() -> void:
	if _base == null:
		_base = Landscape.make()
		_img = _base.duplicate()
		_tex = ImageTexture.create_from_image(_img)
		_eat.resize(Landscape.W * Landscape.H)
		for y in Landscape.H:
			for x in Landscape.W:
				var noise := float((x * 73856093) ^ (y * 19349663)) / 2147483647.0
				_eat[y * Landscape.W + x] = EAT_START + Vector2(x, y).distance_to(ORIGIN) / EAT_SPEED \
						+ absf(fmod(noise, 1.0)) * EAT_NOISE
	_time = 0.0
	_done = false
	_dropped = false
	_next_sound = CRACKLE_FROM
	visible = true
	_update_picture()


## Jumps straight to the end. The game calls this when the player presses anything.
func skip() -> void:
	if not _done:
		_done = true
		finished.emit()


func _process(delta: float) -> void:
	if not visible or _done:
		return
	var was := _time
	_time += delta
	if was < EYES_AT and _time >= EYES_AT:
		Sfx.play("glitch", 0.7)
	if _time >= _next_sound and _time < EAT_START:
		Sfx.play("glitch", randf_range(1.6, 2.2), -22.0)
		_next_sound = _time + randf_range(0.4, 0.9)
	elif _time >= _next_sound and _time < EAT_START + 3.8:
		Sfx.play("glitch", randf_range(0.8, 1.4), -10.0)
		_next_sound = _time + 0.3
	if not _dropped and _time >= LOGO_AT + 0.35:
		_dropped = true
		Sfx.play("land")
	if _time >= END_AT:
		skip()
		return
	_update_picture()
	queue_redraw()


func _update_picture() -> void:
	if _time < EAT_START:
		return
	for y in Landscape.H:
		for x in Landscape.W:
			var left := _time - _eat[y * Landscape.W + x]
			var c := _base.get_pixel(x, y)
			if left >= FLICKER:
				c = Color.TRANSPARENT
			elif left >= 0.0:
				c = GLITCH[randi() % GLITCH.size()]
			elif left > -0.2 and randf() < 0.3:
				c = c.inverted()
			_img.set_pixel(x, y, c)
	_tex.update(_img)


func _draw() -> void:
	if _tex == null:
		return
	draw_texture_rect(_tex, Rect2(0, 0, Landscape.W * Landscape.SCALE, Landscape.H * Landscape.SCALE), false)
	if _time >= EYES_AT and _time < EAT_START + 1.6:
		_draw_eyes()

	var mid := Landscape.W * Landscape.SCALE / 2.0
	var stand := Vector2(PIP_X * Landscape.SCALE - 10, Landscape.hill(PIP_X) * Landscape.SCALE - 28)
	var drop := clampf((_time - LOGO_AT) / 0.4, 0.0, 1.0)
	var k := drop * drop * (3.0 - 2.0 * drop)
	var face := "worried" if _time > EYES_AT else ""
	if _time > 7.2:
		face = "up"
	var scale := lerpf(2.0, 3.0, k)
	Px.sprite(self, stand.lerp(TITLE_PIP, k), Player.frame_rows("idle", false, face), Player.COLORS, scale)

	for caption in CAPTIONS:
		if _time >= caption[0] and _time < caption[1]:
			_draw_caption(caption[2], mid)

	if _time >= LOGO_AT:
		var t := clampf((_time - LOGO_AT) / 0.35, 0.0, 1.0)
		var bounce := 0.0 if t >= 1.0 else -60.0 * (1.0 - t * t)
		var settle := _time - LOGO_AT - 0.35
		if settle > 0.0 and settle < 0.25:
			bounce = -sin(settle / 0.25 * PI) * 4.0
		PixelFont.draw_centered(self, mid + 3, 27 + bounce, "CANVAS.EXE", TitleScreen.LOGO_SHADOW, 5)
		PixelFont.draw_centered(self, mid, 24 + bounce, "CANVAS.EXE", Mat.color(Mat.BLACK), 5)

	PixelFont.draw(self, Vector2(Landscape.W * Landscape.SCALE - 92, 278), "any key: skip", Px.TEXT_DIM)


func _draw_eyes() -> void:
	var at := Vector2(ORIGIN * Landscape.SCALE) - Vector2(18, 10)
	var open := fmod(_time, 0.9) < 0.8
	draw_rect(Rect2(at, Vector2(36, 20)), GLITCH[2])
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(32, 16)), GLITCH[3])
	for i in 2:
		var eye := at + Vector2(6 + i * 16, 6)
		if open:
			draw_rect(Rect2(eye, Vector2(8, 8)), Color.WHITE)
			draw_rect(Rect2(eye + Vector2(2, 3), Vector2(4, 4)), GLITCH[0])
		else:
			draw_rect(Rect2(eye + Vector2(0, 4), Vector2(8, 2)), Color.WHITE)


func _draw_caption(text: String, mid: float) -> void:
	var w := PixelFont.width(text) + 16.0
	var box := Rect2(mid - w / 2.0, 244, w, 18)
	Px.bevel(self, box, false, Color("#fffdf6"))
	PixelFont.draw_centered(self, mid, box.position.y + 6, text, Mat.color(Mat.BLACK))
