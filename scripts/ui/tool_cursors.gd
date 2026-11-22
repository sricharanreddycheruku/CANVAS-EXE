extends RefCounted
## Mouse cursors for the paint tools, drawn in code as 16x16 pixel art. Each shape is filled in
## first, then every empty pixel touching it becomes the dark outline.

const SIZE := 16
const INK := Color("#23222e")
const WOOD := Color("#e8c48a")
const LEAD := Color("#4a4a58")
const YELLOW := Color("#f2c14e")
const PINK := Color("#f08aa0")
const WHITE := Color("#ffffff")
const GLASS := Color("#cfe6f5")
const STEEL := Color("#b8bcc8")
const PAINT := Color("#3a64d6")


## Returns {"image": Image, "hotspot": Vector2} for a tool, scaled up by `scale`, or {} if the
## tool keeps the normal arrow.
static func make(tool: String, scale: int) -> Dictionary:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var hotspot := Vector2i.ZERO
	match tool:
		"pencil":
			_diagonal(img, [LEAD, WOOD, YELLOW, YELLOW, YELLOW, YELLOW, YELLOW, YELLOW, PINK, PINK], 1)
			hotspot = Vector2i(1, 14)
		"picker":
			_diagonal(img, [INK, GLASS, GLASS, GLASS, GLASS, GLASS, INK, INK, INK, INK], 0)
			hotspot = Vector2i(1, 14)
		"eraser":
			for y in range(7, 13):
				for x in range(2, 12):
					img.set_pixel(x, y, PINK if x < 6 else WHITE)
			hotspot = Vector2i(2, 12)
		"fill":
			# A bucket full of paint, wider at the top, with a handle and a drip off the left lip.
			for y in range(6, 14):
				var inset := (y - 6) / 3
				for x in range(5 + inset, 14 - inset):
					img.set_pixel(x, y, PAINT if y < 8 else (WHITE if x == 6 + inset else STEEL))
			for x in range(7, 12):
				img.set_pixel(x, 2, WHITE)
			img.set_pixel(6, 3, WHITE)
			img.set_pixel(12, 3, WHITE)
			for y in range(6, 13):
				img.set_pixel(3, y, PAINT)
			img.set_pixel(4, 6, PAINT)
			hotspot = Vector2i(3, 13)
		"select":
			for i in range(1, 15):
				if i < 6 or i > 9:
					img.set_pixel(i, 7, WHITE)
					img.set_pixel(7, i, WHITE)
			hotspot = Vector2i(7, 7)
		_:
			return {}
	_outline(img)
	if scale > 1:
		img.resize(SIZE * scale, SIZE * scale, Image.INTERPOLATE_NEAREST)
	return {"image": img, "hotspot": Vector2(hotspot * scale) + Vector2(scale, scale) * 0.5}


## A three-pixel-wide stick from the bottom-left (the tip) to the top-right; `colors` run tip first.
## `thin` 1 widens the body to three pixels, 0 keeps it two wide.
static func _diagonal(img: Image, colors: Array, thin: int) -> void:
	for i in colors.size():
		var x := 1 + i
		var y := 14 - i
		var c: Color = colors[i]
		img.set_pixel(x, y, c)
		if i > 0:
			img.set_pixel(x + 1, y, c)
			if thin == 1 and i > 1:
				img.set_pixel(x, y - 1, c)


static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < SIZE and n.y < SIZE and src.get_pixel(n.x, n.y).a > 0.0:
					img.set_pixel(x, y, INK)
					break
