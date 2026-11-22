class_name Landscape
extends RefCounted
## The drawing Pip lives in: a sunny hillside with a lake, a house and a tree.
## Built pixel by pixel in code. The cold open shows it being eaten by the glitch,
## and the ending paints it back.

const W := 128
const H := 72
## Each picture pixel covers 4x4 screen pixels, so the picture fills the 512x288 canvas.
const SCALE := 4

const SKY_TOP := Color("#78c2ef")
const SKY_LOW := Color("#d2effb")
const SUN := Color("#f7c948")
const SUN_GLOW := Color("#ffe9a6")
const CLOUD := Color("#ffffff")
const CLOUD_SHADE := Color("#e1f0f8")
const MOUNTAIN := Color("#8e9bd0")
const MOUNTAIN_SHADE := Color("#7381bb")
const SNOW := Color("#f4f6ff")
const HILL_BACK := Color("#93d47e")
const HILL_BACK_SHADE := Color("#7fc26d")
const HILL := Color("#5fb25a")
const GRASS := Color("#9ee08a")
const DIRT := Color("#4f9a4b")
const LAKE := Color("#4f9de0")
const LAKE_SHINE := Color("#a6d8f8")
const WALL := Color("#e86a5a")
const WALL_SHADE := Color("#c9503f")
const ROOF := Color("#7a4a2a")
const DOOR := Color("#5a3a22")
const WINDOW := Color("#ffd866")
const TRUNK := Color("#7a5230")
const LEAVES := Color("#3f9a4a")
const LEAVES_LIGHT := Color("#5cbf5f")
const FLOWERS = [Color("#e8505b"), Color("#f2c14e"), Color("#ffffff")]

## The picture comes back one piece per saved file: 21 tiles in a 7x3 grid.
const TILE_COLS := 7
const TILE_ROWS := 3
const TILES := TILE_COLS * TILE_ROWS

## The glitch static that covers the pieces of the picture that are not back yet.
const STATIC = [Color("#3a1a4a"), Color("#5b2a78"), Color("#8a3aa8"), Color("#2a1236")]

## Where the house and the tree stand.
const HOUSE_X := 92
const TREE_X := 68


static func make() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			img.set_pixel(x, y, _sky(x, y))
	_mountains(img)
	for x in W:
		var back := back_hill(x)
		for y in range(back, H):
			img.set_pixel(x, y, HILL_BACK_SHADE if (x + y) % 9 == 0 else HILL_BACK)
		var top := hill(x)
		for y in range(top, H):
			var c := HILL
			if y == top:
				c = GRASS
			elif (x * 7 + y * 3) % 23 == 0:
				c = DIRT
			img.set_pixel(x, y, c)
	_lake(img)
	_tree(img)
	_house(img)
	_flowers(img)
	return img


## The picture tile a level brings back. Stepping by 8 (no common factor with 21) spreads the
## pieces across the picture instead of filling it left to right.
static func tile_for_level(index: int) -> int:
	return ((index - 1) * 8) % TILES


## The area of a tile, in picture pixels.
static func tile_rect(tile: int) -> Rect2i:
	var col := tile % TILE_COLS
	var row := tile / TILE_COLS
	var x0 := col * W / TILE_COLS
	var y0 := row * H / TILE_ROWS
	return Rect2i(x0, y0, (col + 1) * W / TILE_COLS - x0, (row + 1) * H / TILE_ROWS - y0)


## Glitch static over a tile, from picture row `from` of the tile down, at `k` screen pixels per picture
## pixel. Nothing is drawn at or below picture row `limit`. `frame` changes the pattern.
static func draw_static(ci: CanvasItem, at: Vector2, k: int, tile: int, frame: int, from := 0, limit := H) -> void:
	var r := tile_rect(tile)
	for y in range(from, r.size.y, 2):
		if r.position.y + y >= limit:
			break
		for x in range(0, r.size.x, 2):
			var h := absi(hash(Vector3i(r.position.x + x, r.position.y + y, frame)))
			var cell := Vector2(mini(2, r.size.x - x), mini(2, r.size.y - y)) * k
			ci.draw_rect(Rect2(at + Vector2(r.position.x + x, r.position.y + y) * k, cell), STATIC[h % STATIC.size()])


## The top row of the front hill at column x.
static func hill(x: int) -> int:
	return int(round(56.0 + 4.0 * sin(x * 0.05 + 2.4) + 2.0 * sin(x * 0.13)))


static func back_hill(x: int) -> int:
	return int(round(45.0 + 4.0 * sin(x * 0.07 + 0.6)))


static func _sky(x: int, y: int) -> Color:
	var k := clampf(y / 44.0, 0.0, 1.0)
	# Two-pixel ordered dither between bands, like a paint program's gradient tool.
	var band := floorf(k * 6.0 + (0.5 if (x + y) % 2 == 0 else 0.0)) / 6.0
	var c := SKY_TOP.lerp(SKY_LOW, band)
	var sun := Vector2(x, y).distance_to(Vector2(104, 13))
	if sun < 7.0:
		return SUN
	if sun < 9.5:
		return SUN_GLOW
	for cloud in [Vector3(22, 11, 9), Vector3(56, 7, 7), Vector3(80, 20, 8)]:
		var d := Vector2((x - cloud.x) / cloud.z, (y - cloud.y) / (cloud.z * 0.4))
		if d.length() < 1.0:
			return CLOUD_SHADE if y > cloud.y + 1 else CLOUD
	return c


static func _mountains(img: Image) -> void:
	for peak in [Vector3(30, 24, 24), Vector3(58, 19, 26), Vector3(116, 26, 22)]:
		for x in range(int(peak.x - peak.z), int(peak.x + peak.z) + 1):
			if x < 0 or x >= W:
				continue
			var top := int(peak.y + absf(x - peak.x) * 0.95)
			for y in range(top, 48):
				var c := MOUNTAIN_SHADE if x > peak.x else MOUNTAIN
				if y < peak.y + 4 and absf(x - peak.x) < 5:
					c = SNOW
				img.set_pixel(x, y, c)


static func _lake(img: Image) -> void:
	for y in range(50, H):
		for x in range(2, 46):
			var d := Vector2((x - 24) / 21.0, (y - 63) / 5.5)
			if d.length() < 1.0 and y > hill(x):
				var shine := y % 3 == 0 and (x + y * 5) % 11 < 4
				img.set_pixel(x, y, LAKE_SHINE if shine else LAKE)


static func _tree(img: Image) -> void:
	var base := hill(TREE_X)
	_rect(img, TREE_X - 1, base - 9, 3, 9, TRUNK)
	var crown := Vector2(TREE_X, base - 13)
	for y in range(int(crown.y) - 7, int(crown.y) + 7):
		for x in range(TREE_X - 8, TREE_X + 9):
			var d := Vector2(x, y).distance_to(crown)
			if d < 7.0:
				var lit := Vector2(x, y).distance_to(crown + Vector2(-2, -2)) < 3.5
				img.set_pixel(x, y, LEAVES_LIGHT if lit else LEAVES)


static func _house(img: Image) -> void:
	var base := hill(HOUSE_X) + 1
	_rect(img, HOUSE_X - 8, base - 11, 16, 11, WALL)
	_rect(img, HOUSE_X + 4, base - 11, 4, 11, WALL_SHADE)
	for i in 7:
		_rect(img, HOUSE_X - 10 + i, base - 12 - i, 20 - i * 2, 1, ROOF)
	_rect(img, HOUSE_X - 2, base - 6, 4, 6, DOOR)
	_rect(img, HOUSE_X - 7, base - 9, 4, 3, WINDOW)
	_rect(img, HOUSE_X + 3, base - 9, 4, 3, WINDOW)


static func _flowers(img: Image) -> void:
	for i in 14:
		var x := 48 + (i * 37) % 76
		if absf(x - HOUSE_X) < 11 or absf(x - TREE_X) < 3:
			continue
		var y := hill(x) + 2 + (i * 5) % 6
		if y < H:
			img.set_pixel(x, y, FLOWERS[i % FLOWERS.size()])


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(maxi(y, 0), mini(y + h, H)):
		for xx in range(maxi(x, 0), mini(x + w, W)):
			img.set_pixel(xx, yy, c)
