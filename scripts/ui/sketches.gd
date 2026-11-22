class_name Sketches
extends RefCounted
## The owner's pencil drawing under each level: doodles of houses, trees, lanterns, robots and so on,
## drawn faintly on the paper so every level looks like a page of the drawing Pip lives in.
## Built once per level from its starting pixels: doodles stand on the ground, hang under ceilings
## or float in open sky, and keep clear of Pip's start and the save disk. Drawing only, never solid.
## In the Glitch world the doodles come out torn and tinted, like the rest of that world.

## One doodle unit is 2x2 screen pixels, the same detail size as the rest of the art.
const UNIT := 2
const UW := CanvasModel.W * CanvasModel.CELL / UNIT
const UH := CanvasModel.H * CanvasModel.CELL / UNIT

const LINE := Color(0.20, 0.18, 0.27, 0.5)
const GLITCH_LINE := Color(1.0, 0.35, 0.95, 0.5)
## Pencil on the dark Glitch paper is light.
const GLITCH_PENCIL := Color(0.78, 0.72, 1.0, 0.4)
const GLITCH_WASH := [Color(1.0, 0.24, 0.95, 0.16), Color(0.25, 0.85, 0.95, 0.16)]

## Rows of a doodle: '#' pencil line, 'a' and 'b' the two colour washes, anything else empty.
## kind: "ground" stands on the ground, "hang" hangs under a ceiling, "sky" floats in open space.
const STAMPS := {
	"house": {"kind": "ground", "wash": ["#a8784c", "#f0b860"], "rows": [
		".........##.........",
		"........#aa#........",
		".......#aaaa#.......",
		"......#aaaaaa#......",
		".....#aaaaaaaa#.....",
		"....#aaaaaaaaaa#....",
		"...#aaaaaaaaaaaa#...",
		"..################..",
		"...#bbbbbbbbbbbb#...",
		"...#b###bbbb###b#...",
		"...#b#.#bbbb#.#b#...",
		"...#b###bbbb###b#...",
		"...#bbbbb##bbbbb#...",
		"...#bbbb#..#bbbb#...",
		"...#bbbb#..#bbbb#...",
		"...#bbbb#..#bbbb#...",
		"...##############...",
	]},
	"tree": {"kind": "ground", "wash": ["#5fae55", "#9a6a3c"], "rows": [
		"....######....",
		"..##aaaaaa##..",
		".#aaaaaaaaaa#.",
		"#aaaaaaaaaaaa#",
		"#aaaaaaaaaaaa#",
		"#aaaaaaaaaaaa#",
		".#aaaaaaaaaa#.",
		"..##aaaaaa##..",
		"....##bb##....",
		".....#bb#.....",
		".....#bb#.....",
		".....#bb#.....",
		".....#bb#.....",
		"....##bb##....",
	]},
	"flowers": {"kind": "ground", "wash": ["#e88ac0", "#f2c14e"], "rows": [
		".###.....###.",
		"#aaa#...#bbb#",
		"#aba#...#bab#",
		"#aaa#...#bbb#",
		".###.....###.",
		"..#.......#..",
		"#.#..#.#..#.#",
		".##...#...##.",
		"..#...#...#..",
	]},
	"fence": {"kind": "ground", "wash": ["#c89a64", "#c89a64"], "rows": [
		".#...#...#...#..",
		"#a#.#a#.#a#.#a#.",
		"#a###a###a###a##",
		"#a#.#a#.#a#.#a#.",
		"#a###a###a###a##",
		"#a#.#a#.#a#.#a#.",
		"#a#.#a#.#a#.#a#.",
	]},
	"kite": {"kind": "sky", "wash": ["#f2c14e", "#4f9de0"], "rows": [
		"....#....",
		"...#a#...",
		"..#aaa#..",
		".#aaaaa#.",
		"#aaaaaaa#",
		".#bbbbb#.",
		"..#bbb#..",
		"...#b#...",
		"....#....",
		"....#....",
		".....#...",
		"....#....",
		"...#.....",
		"....#....",
	]},
	"birds": {"kind": "sky", "wash": ["#000000", "#000000"], "rows": [
		".##...##.........",
		"#..#.#..#........",
		"....#.......##.##",
		"...........#..#..",
	]},
	"mushroom": {"kind": "ground", "wash": ["#c08a50", "#efe2c8"], "rows": [
		"...####...",
		".##aaaa##.",
		"#aabaabaa#",
		"#aaaaaaaa#",
		".########.",
		"...#bb#...",
		"...#bb#...",
		"...#bb#...",
		"..######..",
	]},
	"crystals": {"kind": "ground", "wash": ["#6fd3e0", "#d8fbff"], "rows": [
		"....#....",
		"...#a#...",
		".#.#a#.#.",
		"#a##a##a#",
		"#a#aba#a#",
		"#a#aba#a#",
		"#a#aba#a#",
		"#########",
	]},
	"minecart": {"kind": "ground", "wash": ["#9a6a3c", "#6b6560"], "rows": [
		"##############",
		"#aaaaaaaaaaaa#",
		".#aaaaaaaaaa#.",
		".############.",
		"..##......##..",
		".#bb#....#bb#.",
		"..##......##..",
	]},
	"lantern": {"kind": "hang", "wash": ["#f2c14e", "#fff1b0"], "rows": [
		"..#...",
		"..#...",
		"..#...",
		".####.",
		"#aaaa#",
		"#abba#",
		"#abba#",
		"#aaaa#",
		".####.",
	]},
	"bat": {"kind": "sky", "wash": ["#7a5a9a", "#7a5a9a"], "rows": [
		"#....#.#....#",
		"##...###...##",
		"#####aaa#####",
		".#...###...#.",
		".....#.#.....",
	]},
	"robot": {"kind": "ground", "wash": ["#8fb3e0", "#f2c14e"], "rows": [
		".....#......",
		"....###.....",
		"..########..",
		"..#aaaaaa#..",
		"..#a#aa#a#..",
		"..#aaaaaa#..",
		"..#a####a#..",
		"..########..",
		".....##.....",
		".##########.",
		"#.#aaaaaa#.#",
		"#.#aabbaa#.#",
		"..#aaaaaa#..",
		"..########..",
		"..##....##..",
		"..##....##..",
		".###....###.",
	]},
	"rocket": {"kind": "sky", "wash": ["#8fb3e0", "#f2c14e"], "rows": [
		"....##....",
		"...#aa#...",
		"..#aaaa#..",
		"..#abba#..",
		"..#abba#..",
		"..#aaaa#..",
		"..#aaaa#..",
		".##aaaa##.",
		"#.#aaaa#.#",
		"#.######.#",
		"##..##..##",
		"....##....",
		"...#aa#...",
		"....aa....",
	]},
	"gear": {"kind": "sky", "wash": ["#9aa3b5", "#9aa3b5"], "rows": [
		"....###....",
		".#.#aaa#.#.",
		"..#aaaaa#..",
		".#aa###aa#.",
		"#aa#...#aa#",
		"#aa#...#aa#",
		"#aa#...#aa#",
		".#aa###aa#.",
		"..#aaaaa#..",
		".#.#aaa#.#.",
		"....###....",
	]},
	"bulb": {"kind": "hang", "wash": ["#f2c14e", "#fff7c8"], "rows": [
		"...#...",
		"...#...",
		"..###..",
		"..#b#..",
		".#aaa#.",
		"#aabaa#",
		"#abbba#",
		"#aabaa#",
		".#aaa#.",
		"..###..",
	]},
}

## Which doodles each world draws from (world 4 reuses the Hills drawing, torn up).
const WORLD_STAMPS := {
	1: ["house", "tree", "flowers", "fence", "kite", "birds"],
	2: ["mushroom", "crystals", "minecart", "lantern", "bat", "lantern"],
	3: ["robot", "rocket", "gear", "bulb", "robot", "gear"],
	4: ["house", "tree", "flowers", "fence", "kite", "birds"],
}
## How many doodles of each kind a level tries to fit.
const WANT := {"ground": 3, "hang": 2, "sky": 2}


## The sketch for a level as a 512x288 texture, or null for menus (world 0).
## `keep_out`: cells to leave clear, with a two-pixel margin (Pip's start and the save disk).
static func build(cells: PackedByteArray, world: int, seed_value: int, keep_out: Array) -> ImageTexture:
	var img := make(cells, world, seed_value, keep_out)
	return null if img == null else ImageTexture.create_from_image(img)


static func make(cells: PackedByteArray, world: int, seed_value: int, keep_out: Array) -> Image:
	if not WORLD_STAMPS.has(world) or cells.size() != CanvasModel.W * CanvasModel.H:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var busy := PackedByteArray()
	busy.resize(UW * UH)
	var per := CanvasModel.CELL / UNIT
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if cells[y * CanvasModel.W + x] != Mat.PAPER:
				_mark(busy, Rect2i(x * per, y * per, per, per), 0)
	for c in keep_out:
		_mark(busy, Rect2i((c.x - 2) * per, (c.y - 2) * per, per * 5, per * 5), 0)
	var img := Image.create(UW * UNIT, UH * UNIT, false, Image.FORMAT_RGBA8)
	var names: Array = WORLD_STAMPS[world].duplicate()
	for kind in ["ground", "hang", "sky"]:
		var placed := 0
		var pool := names.filter(func(n): return STAMPS[n].kind == kind)
		if pool.is_empty():
			continue
		var spots := _spots(cells, kind)
		_shuffle(spots, rng)
		var turn := rng.randi() % pool.size()
		# Big doodles first, then small ones in whatever room is left.
		for scale in [2, 1]:
			for spot in spots:
				if placed >= WANT[kind]:
					break
				var stamp: Dictionary = STAMPS[pool[(turn + placed) % pool.size()]]
				var at := _fit(stamp, scale, spot, kind, busy, cells)
				if at.x < 0:
					continue
				_paint(img, stamp, scale, at, world, rng)
				_mark(busy, Rect2i(at, _size(stamp) * scale), 3)
				placed += 1
	return img


## Candidate anchors in doodle units: ground and hang are cell edges, sky is any open cell.
static func _spots(cells: PackedByteArray, kind: String) -> Array:
	var out := []
	var per := CanvasModel.CELL / UNIT
	for y in CanvasModel.H:
		for x in CanvasModel.W:
			if _cell(cells, x, y) != Mat.PAPER:
				continue
			match kind:
				"ground":
					if y + 1 < CanvasModel.H and _cell(cells, x, y + 1) == Mat.LOCKED:
						out.append(Vector2i(x * per, (y + 1) * per))
				"hang":
					if _cell(cells, x, y - 1) == Mat.LOCKED:
						out.append(Vector2i(x * per, y * per))
				"sky":
					if y >= 1 and y <= CanvasModel.H / 2:
						out.append(Vector2i(x * per, y * per))
	return out


## Where the doodle's top-left goes for this anchor, or (-1, -1) if it does not fit there.
static func _fit(stamp: Dictionary, scale: int, spot: Vector2i, kind: String, busy: PackedByteArray, cells: PackedByteArray) -> Vector2i:
	var size := _size(stamp) * scale
	var at := spot
	if kind == "ground":
		at.y = spot.y - size.y
	var r := Rect2i(at, size)
	if r.position.x < 0 or r.position.y < 0 or r.end.x > UW or r.end.y > UH:
		return Vector2i(-1, -1)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if busy[y * UW + x]:
				return Vector2i(-1, -1)
	var per := CanvasModel.CELL / UNIT
	if kind == "ground" or kind == "hang":
		# The whole width must stand on (or hang from) the ground, never over a gap.
		var row := spot.y / per if kind == "ground" else spot.y / per - 1
		for x in range(r.position.x / per, (r.end.x - 1) / per + 1):
			if _cell(cells, x, row) != Mat.LOCKED:
				return Vector2i(-1, -1)
	if kind == "ground" and _in_pit(cells, r.position.x / per, (r.end.x - 1) / per, spot.y / per):
		return Vector2i(-1, -1)
	return at


## True when ground at least two pixels higher stands close on both sides: a pit or gap, where the
## puzzle happens, so doodles stay out of it.
static func _in_pit(cells: PackedByteArray, x0: int, x1: int, ground_row: int) -> bool:
	var left := false
	var right := false
	for d in range(1, 11):
		left = left or (x0 - d >= 0 and _cell(cells, x0 - d, ground_row - 2) == Mat.LOCKED)
		right = right or (x1 + d < CanvasModel.W and _cell(cells, x1 + d, ground_row - 2) == Mat.LOCKED)
	return left and right


static func _paint(img: Image, stamp: Dictionary, scale: int, at: Vector2i, world: int, rng: RandomNumberGenerator) -> void:
	var rows: Array = stamp.rows
	var glitch := world == 4
	var wash := [Color(stamp.wash[0], 0.26), Color(stamp.wash[1], 0.26)]
	if glitch:
		wash = GLITCH_WASH
	for ry in rows.size():
		var row: String = rows[ry]
		# Torn rows: in the Glitch world some rows slide sideways.
		var shift := 0
		if glitch and rng.randf() < 0.22:
			shift = rng.randi_range(-3, 3)
		for rx in row.length():
			var ch := row[rx]
			var col: Color
			match ch:
				"#":
					col = LINE
					if glitch:
						col = GLITCH_LINE if shift != 0 else GLITCH_PENCIL
				"a":
					col = wash[0]
				"b":
					col = wash[1]
				_:
					continue
			var px := (at.x + (rx + shift) * scale) * UNIT
			var py := (at.y + ry * scale) * UNIT
			var side := UNIT * scale
			if px < 0 or px + side > img.get_width():
				continue
			img.fill_rect(Rect2i(px, py, side, side), col)


static func _size(stamp: Dictionary) -> Vector2i:
	var w := 0
	for row in stamp.rows:
		w = maxi(w, row.length())
	return Vector2i(w, stamp.rows.size())


static func _mark(busy: PackedByteArray, r: Rect2i, margin: int) -> void:
	var g := r.grow(margin)
	for y in range(maxi(g.position.y, 0), mini(g.end.y, UH)):
		for x in range(maxi(g.position.x, 0), mini(g.end.x, UW)):
			busy[y * UW + x] = 1


static func _cell(cells: PackedByteArray, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= CanvasModel.W or y >= CanvasModel.H:
		return Mat.LOCKED
	return cells[y * CanvasModel.W + x]


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
