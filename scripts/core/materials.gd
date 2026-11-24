class_name Mat
extends RefCounted
## Canvas materials. Every pixel of the canvas stores one of these ids.

enum { PAPER, BLACK, LOCKED, RED, GREEN, BLUE, GLITCH, CORE, YELLOW, BATTERY, DOOR }

const NAMES = ["paper", "black", "locked", "red", "green", "blue", "glitch", "core", "yellow", "battery", "door"]
const CHARS = [".", "#", "X", "R", "G", "B", "%", "C", "Y", "+", "D"]
const LABELS = ["Paper", "Black ink", "Locked", "Hot red", "Spring green", "Water blue", "Corruption", "Glitch core", "Wire yellow", "Battery", "Door"]

## Base colour of each material, indexed by id.
const COLORS = [
	Color("#f6f1e4"),
	Color("#23222e"),
	Color("#9ba0a9"),
	Color("#d65248"),
	Color("#4cc35c"),
	Color("#3e8ede"),
	Color("#4b2a63"),
	Color("#1a0f24"),
	Color("#f2c14e"),
	Color("#3a6b35"),
	Color("#8a5a2b"),
]

## Darker accent used for each material's pattern.
const SHADES = [
	Color("#e6dfcd"),
	Color("#3b3a4a"),
	Color("#757b86"),
	Color("#b0403d"),
	Color("#1d5c2e"),
	Color("#a8d4ff"),
	Color("#c86be0"),
	Color("#b8609f"),
	Color("#a8801f"),
	Color("#f2c14e"),
	Color("#5b3a1a"),
]

## The colours a player can pick up and draw with, in palette order.
const PICKABLE = [BLACK, RED, GREEN, BLUE, YELLOW]

## One-line description shown when hovering a palette swatch.
const TIPS = [
	"",
	"Black ink: solid. Stand on it, build with it.",
	"Locked: solid, and no tool can change it.",
	"Hot red: touch it and the level restarts.",
	"Spring green: bounces you high into the air.",
	"Water blue: swim through it. Press jump to swim up.",
	"Corruption: deadly, and it spreads. Water and locked pixels stop it.",
	"Glitch core: deadly. Hot red pixels next to it burn it away.",
	"Wire yellow: carries power from a battery to the doors it touches.",
	"Battery: powers any wire touching it.",
	"Door: solid until a powered wire touches it.",
]


static func color(m: int) -> Color:
	return COLORS[m]


static func shade(m: int) -> Color:
	return SHADES[m]


static func label(m: int) -> String:
	return LABELS[m]


static func tip(m: int) -> String:
	return TIPS[m]


static func is_solid(m: int) -> bool:
	return m == BLACK or m == LOCKED or m == GREEN or m == BATTERY or m == DOOR


static func is_hazard(m: int) -> bool:
	return m == RED or m == GLITCH or m == CORE


static func is_water(m: int) -> bool:
	return m == BLUE


static func is_editable(m: int) -> bool:
	return m != LOCKED and m != CORE and m != BATTERY and m != DOOR


static func is_pickable(m: int) -> bool:
	return PICKABLE.has(m)


## Material id for a level-file name such as "black", or -1.
static func from_name(name: String) -> int:
	return NAMES.find(name)


## Material id for a level-grid character such as "#", or -1.
static func from_char(ch: String) -> int:
	return CHARS.find(ch)
