# CANVAS.EXE

**Draw, erase, fill and move pixels to carry Pip home.**

**A puzzle-platformer set inside a retro pixel-art editor. Your paint tools are your powers.**

You are **Pip**, a sprite in a pixel-art editor. Draw bridges, erase walls, pick up colours, fill pits
and drag pixels across the canvas to reach the floppy disk in every level and save the file.

Every square on the canvas is a visible pixel you can draw, erase, fill or move: the pixels are the level and your tools.
The pixel scale is deliberate: Pip is a tiny sprite living inside a big, editable pixel grid.

> Status: **16 levels in 4 worlds, 5 tools, a final boss** - made for the Synergy '26 Game Dev jam.

## Play it

Ready-made builds for Windows, Linux and the browser come in the submission package, next to the full source. The `build/` paths below refer to that package or to your own export.

| System | How to run |
|---|---|
| Windows 10/11 | Double-click `build/CANVAS_EXE.exe`. No install. If SmartScreen warns about the unsigned exe, click "More info", then "Run anyway". |
| Linux x86_64 (Arch, Ubuntu, Fedora, ...) | In a terminal: `chmod +x build/linux/CANVAS_EXE.x86_64` then `./build/linux/CANVAS_EXE.x86_64`. Needs OpenGL 3.3 graphics drivers. |
| macOS or any other system | Play the browser build: `cd build/web && python3 -m http.server 8000`, then open `http://localhost:8000` in Chrome, Edge or Firefox. On Windows, double-click `build/web/run_web.bat` to do both. |
| Any system, from source | Open the project in Godot 4.7.2 and press F5 (see "Build from source" below). |

## How to play

| Input | Action |
|---|---|
| A / D or ← / → | Move |
| W / Space / ↑ | Jump (hold for a higher jump) |
| Left mouse | Use the current tool (hold and drag to draw) |
| Right mouse | Pick up the colour under the cursor; with Select & Move, clear the selection |
| 1 – 5 / Scroll wheel | Pencil, Eraser, Eyedropper, Fill Bucket, Select & Move (or cycle tools) |
| Z (or Ctrl+Z) | Undo your last edit - you get its ink back |
| Y (Ctrl+Y, Ctrl+Shift+Z) | Redo |
| R | Restart the level at once |
| H / F1 | Show the level's hint (it also shows after two fails, a pause of about 25 seconds, or two ink-short tries) |
| Shift + drag | Draw a straight horizontal or vertical line |
| Esc | Pause menu: resume, restart, level select, quit (does nothing on the title) |
| F11 or Alt+Enter | Fullscreen on or off (the game starts fullscreen) |
| U (in Level list) | Toggle unlock all levels (Jam evaluation fast-forward) |
| Gamepad / Steam Deck | D-pad / Left Stick: move; A: jump; B / X: undo; Y: redo; Start: pause |

Time slows down (0.45x speed) while you hold the mouse button, so you can draw with precision on both trackpads and mice while running.

Dying puts Pip back at the start in a fraction of a second and keeps your edits; levels with corruption
or bugs start over instead. Saving a file moves on to the next level after a short pop (any key skips it).
The file list shows your saved levels and unlocks the next one. Progress and settings save automatically.

### Ink
Every pixel you change costs ink - drawing or erasing costs 1, the Fill Bucket costs 1 ink per 4 pixels,
and each Select & Move costs 3. Undo refunds the ink, which is a puzzle trick on its own.

### Select & Move
Press 5, drag a box over some pixels to select them, then click where their top-left corner should go.
The preview shows the pixels at the new spot (red if the move isn't allowed). Paper inside the box
never wipes what it lands on, and locked or goal pixels never move.

### Colours are materials

| Colour | Material |
|---|---|
| Black | Solid ink: stand on it, build with it |
| Grey, hatched | Locked: solid, and no tool can change it |
| Red | Hot: touch it and the level restarts |
| Green | Spring: bounces you high |
| Blue | Water: swim through it, press jump to swim up. Stops corruption, drowns bugs |
| Yellow | Wire: carries power from a battery to the doors it touches |
| Green box with + | Battery: powers any wire touching it (can't be edited) |
| Brown planks | Door: solid when shut, open while powered. Never shuts on Pip |
| Purple static | Corruption: deadly, and spreads into paper, ink, springs, red and wire |
| Dark purple with eyes | The Glitch's core: deadly; hot red burns any core pixel it touches |

You can only draw colours in your palette. Pick new ones up from the canvas with the
Eyedropper or a right-click.

### Gold floppies
Every level has a **par**: save the file using that much ink or less to earn a gold floppy. The first
save needs no cleverness, gold is the expert challenge.

### Pixel bugs
Bugs crawl along the ground and eat any ink you drew (never the level's own). They bite. Erase one to
squash it (1 ink), drown it in water or lure it onto hot pixels.

### The 16 levels
**World 1, Hills** (Pencil, Eraser, Eyedropper, springs, undo)
1. **hello** - draw your first bridge
2. **wrong way** - erase a doorway, cover a hot strip
3. **spring over** - bounce over a hot pit with a green spring, then bridge the gap in black
4. **undo bridge** - one bridge's worth of ink, three gaps
5. **hilltop** - erase the doorway, then springs for the pit and the cliff

**World 2, Caves** (Fill Bucket, water, bugs)
6. **make a splash** - fill a hot pit with water, then cover the red strip with black
7. **leaky bucket** - plug the one-pixel hole before you fill
8. **bug bridge** - a bug eats your bridge
9. **cave in** - bridge, pool and two hungry bugs

**World 3, Blocks** (Select & Move, wires, batteries, doors)
10. **cut and paste** - move a bar over a gap, cross, then carry it to the next gap
11. **power and trapdoor** - close the wire, open the door, cut the power for the trapdoor
12. **move the pad** - carry a spring pad, then mend the wire
13. **relay** - move, wire and water in one

**World 4, the Glitch** (corruption)
14. **corruption** - it spreads behind you: cover the hot strip, bridge the gap, run
15. **last stand** - plug it with water, mend the wire, then bridge
16. **GLITCH.EXE** - the boss: burn its core with hot red through three angrier phases; each burn poisons the pool you hide in, so run to the next one

### Make your own level
Click **Make a level (E)** in the file list (or press E there). Paint with every
material for free, then pick Pip or the floppy disk in the palette and click to place them.

| Key | Editor action |
|---|---|
| Enter | play your file (win it once and it counts as beaten) |
| Tab | change the world (Hills, Caves, Blocks, Glitch) |
| - / + | set how much ink Pip gets |
| Ctrl+C | copy the file as text, to share it |
| Ctrl+V | open a file someone shared with you |
| Z / Y | undo / redo |
| R | start a new blank file |
| Esc | back to the file list (your file is saved automatically) |

While testing, Esc goes back to the editor.

## Credits

Made by team **lowfps** for Synergy '26 Game Dev:

- Sricharan Reddy
- Kartheek

## For developers

Built with **Godot 4.7.2** (GDScript). Everything - sprites, the pixel font, the sound
effects and the music - is generated in code, so the project has no third-party assets.

```
scripts/core/    pure rules, no nodes: materials, CanvasModel (the pixel grid), EditCommand,
                 EditOps (editing and move rules), History (undo + ink), LevelLoader, LevelData,
                 Progress (save file), LevelRules (everything that moves each frame), Corruption, Power, Bugs
scripts/game/    game.gd (scene, flow, shake), player.gd (grid physics), tool_controller.gd,
                 level_editor.gd (the level editor and its file), canvas_view.gd, glitch_layer.gd,
                 bug_layer.gd, goal_icon.gd, title_screen.gd, menu_router.gd (pause menu),
                 input_setup.gd
scripts/ui/      window_frame.gd (the HUD), level_select.gd, pause_menu.gd, ending_screen.gd,
                 saved_toast.gd, tool_cursors.gd, pixel_font.gd, px.gd (drawing helpers)
scripts/fx/      fx_layer.gd (pixel pops and bursts), ghost_hint.gd (the ghost cursor on levels 1-3 and 11)
scripts/audio/   sfx.gd and music.gd (autoloads; sounds and loops are synthesised in code)
scenes/          main.tscn (the only scene; game.gd builds everything else in code)
levels/          01.txt ... 16.txt, written by tools/make_levels.py
audio/           sound effect WAVs, written by tools/gen_sfx.py
tools/           make_levels.py (all 16 levels and their bot solutions), gen_sfx.py (sound synth)
tests/           run_tests.gd (runner, --only filter), test_base.gd (shared helpers and the level-playing bot),
                 test_core / test_player / test_levels / test_rules / test_ui .gd (268 checks)
```

**Design notes**
- `CanvasModel` is the single source of truth; `CanvasView` only draws it.
- Every tool action becomes an `EditCommand` with before/after values, so undo, ink refunds and
  Select & Move share one code path.
- Pip uses custom grid physics against the canvas instead of a physics engine, so collisions
  match the pixels exactly and can be tested without a window.
- `game.gd` owns the flow (title, file list, play); the menu router and the level editor are
  separate helper classes that work on the game's canvas and tools.

**Level format** - header lines, `---`, then 18 rows of 32 characters:

```
name: hello.pxl
ink: 8
tools: pencil            (pencil, eraser, picker, fill, select)
colors: black            (black, red, green, blue, yellow)
world: 1                 (1 Hills, 2 Caves, 3 Blocks, 4 Glitch: backdrop and music)
par: 6                   (ink for a gold floppy)
corrupt: 1.4             (seconds between corruption spreads; default 2)
bot: line 10 12 15 12 black   (the test bot's solution, one step per line; the game ignores it)
hint: Too far to jump! ...    (one short line, shown when stuck or on H)
---
................................   . paper   # black   X locked   R red
...                                G green   B blue    P spawn    S save goal
                                   Y wire    + battery D door     % corruption
                                   C Glitch core       b / q bug walking right / left
```

**Build from source**
1. Download Godot 4.7.2 (standard, not .NET) from https://godotengine.org/download/archive/4.7.2-stable/
2. Start Godot, click Import, pick `project.godot` in this folder, then press F5 to play.
3. To make the builds, install the export templates (Editor > Manage Export Templates > Download and Install),
   then use Project > Export and pick Windows Desktop, Linux or Web, or run the export commands below.

**Dependencies:** only Godot 4.7.2 and its export templates. No plugins, add-ons or packages.
Python 3 (standard library only) is needed only to regenerate the level files.

**Third-party assets:** none. All art, the font, the sound effects and the music are made in code by this
project. Engine: Godot Engine 4.7.2 (MIT licence, https://godotengine.org).

**Commands** (run from the project folder; `godot` is the Godot 4.7.2 console executable)
- Import after adding or renaming `class_name` scripts or assets:
  `godot --headless --path . --import`
- Run tests (exit code 0 = pass): `godot --headless --path . --script res://tests/run_tests.gd`
  Checks rules, physics, undo/ink invariants (a random fuzz over every level), corruption, power, bugs,
  every level file, that a bot beats each level with its `bot:` solution within its par, and that each
  level's key trick is really required.
- Run one test or one area: add `-- --only=<name>` (a test name such as `corruption`, a part of one such
  as `boss`, or an area: `core`, `player`, `levels`, `rules`, `ui`), for example
  `godot --headless --path . --script res://tests/run_tests.gd -- --only=boss`
- Regenerate the level files after editing `tools/make_levels.py`: `python3 tools/make_levels.py`
- Export Windows: `godot --headless --path . --export-release "Windows Desktop" build/CANVAS_EXE.exe`
- Export Web: the same with `"Web"` and `build/web/index.html`
- Export Linux: the same with `"Linux"` and `build/linux/CANVAS_EXE.x86_64`
