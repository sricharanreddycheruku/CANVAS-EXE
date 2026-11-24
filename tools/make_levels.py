"""Generates CANVAS.EXE levels/NN.txt (not shipped with the game). Run: python3 tools/make_levels.py

Each level is a 32x18 grid built from shapes plus its header. `bot` lines are the test bot's solution
(see _play in tests/run_tests.gd); the tests prove every level is beatable and every par is reachable.
Legend: . paper  # black  X locked  R red  G green  B blue  Y wire  + battery  D door  % corruption
C Glitch core  b/q bug walking right/left  P Pip  S floppy disk.
"""
import glob
import os

W, H = 32, 18
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'levels')


class Grid:
    def __init__(self):
        self.g = [['.'] * W for _ in range(H)]

    def rect(self, x0, y0, x1, y1, ch='X'):
        """Inclusive rectangle."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.g[y][x] = ch
        return self

    def put(self, x, y, ch):
        self.g[y][x] = ch
        return self

    def ground(self, top, x0=0, x1=W - 1, ch='X'):
        return self.rect(x0, top, x1, H - 1, ch)

    def text(self):
        return '\n'.join(''.join(r) for r in self.g)


LEVELS = []


def level(grid, **h):
    LEVELS.append((grid, h))


def write_all():
    for old in glob.glob(os.path.join(OUT, '*.txt')):
        os.remove(old)
    order = ['name', 'world', 'ink', 'par', 'tools', 'colors', 'corrupt', 'hint']
    for i, (grid, h) in enumerate(LEVELS, 1):
        with open(os.path.join(OUT, '%02d.txt' % i), 'w', newline='\n') as f:
            for k in order:
                if k in h:
                    f.write(f'{k}: {h[k]}\n')
            for line in h.get('bot', []):
                f.write(f'bot: {line}\n')
            f.write('---\n' + grid.text() + '\n')
    print(f'{len(LEVELS)} levels written')


# ------------------------------------------------------------------ World 1: Hills
# Pencil, Eraser, Eyedropper; black, hot red and springs; undo gives ink back.

# 1 hello: move, jump a step, then draw your first bridge.
g = Grid().ground(12, 0, 9).ground(12, 16)
g.rect(5, 11, 5, 11).put(2, 11, 'P').put(28, 11, 'S')
level(g, name='hello.pxl', world=1, ink=8, par=6, tools='pencil', colors='black',
      hint='Drag the mouse across the gap to draw a bridge.',
      bot=['line 10 12 15 12 black', 'auto 6'])

# 2 wrong way: erase a way through a wall, then cover a hot strip.
g = Grid().ground(12)
g.rect(6, 8, 14, 8).rect(10, 9, 10, 11, '#')
g.rect(16, 12, 22, 12, 'R')
g.put(2, 11, 'P').put(28, 11, 'S')
level(g, name='wrong_way.pxl', world=1, ink=10, par=8, tools='pencil, eraser', colors='black',
      hint='Erase one pixel of the wall, then cover the red.',
      bot=['erase 10 11', 'line 16 12 22 12 black', 'auto 6'])

# 3 spring over: a hot pit too wide to jump; a spring before it throws you onto the ledge,
# where a gap needs a black bridge (a second colour to pick).
g = Grid().ground(13).ground(11, 16, 22).ground(11, 28)
g.rect(11, 13, 15, 13, 'R').put(10, 13, '.')
g.put(3, 6, 'G').put(5, 6, '#').put(2, 12, 'P').put(29, 10, 'S')
level(g, name='spring_over.pxl', world=1, ink=8, par=6, tools='pencil, picker', colors='',
      hint='Green spring over the pit, black bridge over the gap.',
      bot=['pick 3 6', 'pencil 10 13 green', 'until 10 1', 'pick 5 6', 'line 23 11 27 11 black', 'auto 8'])

# 4 undo bridge: ink for one bridge, three gaps, and a ceiling that stops jumping.
g = Grid().ground(11)
g.rect(0, 9, 31, 9)
for x0 in (6, 14, 22):
    g.rect(x0, 11, x0 + 4, 17, '.')
g.put(1, 10, 'P').put(30, 10, 'S')
level(g, name='undo_bridge.pxl', world=1, ink=6, par=5, tools='pencil', colors='black',
      hint='Cross a bridge, then press Z to get its ink back.',
      bot=['line 6 11 10 11 black', 'until 12 1', 'undo', 'line 14 11 18 11 black', 'until 20 1', 'undo',
           'line 22 11 26 11 black', 'auto 5'])

# 5 hilltop: doorway, pit and cliff. Gold needs the springs.
g = Grid().ground(13).ground(7, 19)
g.rect(4, 7, 8, 7).rect(7, 8, 7, 12, '#')
g.rect(11, 13, 15, 13, 'R').put(10, 13, '.').put(18, 13, '.')
g.put(16, 3, 'G').put(2, 12, 'P').put(29, 6, 'S')
level(g, name='hilltop.pxl', world=1, ink=4, par=3, tools='pencil, eraser, picker', colors='black',
      hint='Erase the doorway, then springs for the pit and cliff.',
      bot=['erase 7 12', 'pick 16 3', 'pencil 10 13 green', 'pencil 18 13 green', 'auto 10'])

# ------------------------------------------------------------------ World 2: Caves
# Fill Bucket and water; pixel bugs that eat the ink you draw.

# 6 make a splash: fill a hot pit with water and swim across; a hot strip further on needs a different colour.
g = Grid().ground(12)
g.rect(0, 0, 31, 1).rect(10, 12, 17, 14, 'R').rect(21, 12, 26, 12, 'R')
g.put(4, 4, 'B').put(6, 4, '#').put(2, 11, 'P').put(29, 11, 'S')
level(g, name='make_a_splash.pxl', world=2, ink=11, par=8, tools='picker, fill', colors='',
      hint='Blue fills the pit; black covers the other red.',
      bot=['pick 4 4', 'fill 12 13 blue', 'pick 6 4', 'fill 23 12 black', 'auto 10'])

# 7 leaky bucket: the pit leaks into a huge hot lake below. Plug it first.
g = Grid().ground(10)
g.rect(0, 0, 31, 1).rect(10, 10, 19, 11, 'R').rect(14, 12, 14, 12, 'R').rect(1, 13, 30, 16, 'R')
g.put(3, 4, 'B').put(2, 9, 'P').put(28, 9, 'S')
level(g, name='leaky_bucket.pxl', world=2, ink=8, par=6, tools='pencil, picker, fill', colors='black',
      hint='Plug the leak with one black pixel, then fill.',
      bot=['pencil 14 12 black', 'pick 3 4', 'fill 12 10 blue', 'auto 10'])

# 8 bug bridge: a bug eats bridges. Squash it or jump it.
g = Grid().ground(12, 0, 11).ground(12, 18)
g.put(26, 11, 'q').put(2, 11, 'P').put(29, 11, 'S')
level(g, name='bug_bridge.pxl', world=2, ink=8, par=7, tools='pencil, eraser', colors='black',
      hint='Bugs eat ink. Erase one to squash it, or jump it.',
      bot=['line 12 12 17 12 black', 'squash', 'auto 6'])

# 9 cave in: bugs in the way, a hot pool, and only enough ink if you use water on the bugs.
g = Grid().ground(12, 0, 9).ground(12, 16)
g.rect(0, 0, 31, 1).rect(10, 15, 15, 17, 'R').rect(10, 12, 15, 14, '.')
g.rect(19, 12, 25, 13, 'R')
g.put(20, 11, 'b').put(24, 11, 'q').put(5, 4, 'B').put(2, 11, 'P').put(29, 11, 'S')
level(g, name='cave_in.pxl', world=2, ink=12, par=10, tools='pencil, eraser, picker, fill', colors='black',
      hint='Bridge the hole, then flood the hot pool and its bugs.',
      bot=['line 10 12 15 12 black', 'pick 5 4', 'fill 21 12 blue', 'auto 10'])

# ------------------------------------------------------------------ World 3: Blocks
# Select & Move; wires, batteries and doors.

# 10 cut and paste: move the bar over the first gap, cross, then carry it on to the second gap.
g = Grid().ground(13, 0, 11).ground(13, 17, 23).ground(13, 29)
g.rect(4, 12, 8, 12, '#')
g.put(2, 11, 'P').put(30, 12, 'S')
level(g, name='cut_and_paste.pxl', world=3, ink=9, par=6, tools='select', colors='',
      hint='Box the bar and click to place it. Carry it on.',
      bot=['move 4 12 5 1 8 1', 'until 18 1', 'move 12 13 5 1 12 0', 'auto 6'])

# 11 power and trapdoor: cut one wire to close the floor, mend the other to open the door.
g = Grid().ground(12, 0, 4).ground(12, 13)
g.rect(5, 12, 12, 12, 'D').rect(5, 13, 12, 17, 'R')
g.put(8, 15, '+').put(8, 14, 'Y').put(8, 13, 'Y')
g.rect(24, 0, 24, 7).rect(24, 8, 24, 11, 'D')
g.put(15, 11, '+').rect(16, 11, 19, 11, 'Y').rect(21, 11, 23, 11, 'Y').put(19, 4, 'Y')
g.put(1, 11, 'P').put(28, 11, 'S')
level(g, name='power_and_trapdoor.pxl', world=3, ink=3, par=2, tools='pencil, eraser, picker', colors='',
      hint='Cut the floor\'s wire, then mend the door\'s wire.',
      bot=['erase 8 14', 'pick 19 4', 'pencil 20 11 yellow', 'auto 6'])

# 12 move the pad: carry the spring pad to where it is needed, then power a door.
g = Grid().ground(13)
g.rect(13, 6, 13, 12).rect(24, 0, 24, 8).rect(24, 9, 24, 12, 'D')
g.rect(2, 13, 3, 13, 'G').rect(11, 13, 12, 13, '.')
g.put(15, 12, '+').rect(16, 12, 18, 12, 'Y').rect(20, 12, 23, 12, 'Y').put(27, 4, 'Y')
g.put(5, 12, 'P').put(29, 12, 'S')
level(g, name='move_the_pad.pxl', world=3, ink=5, par=4, tools='select, pencil, picker', colors='',
      hint='Move the spring pad to the wall, then mend the wire.',
      bot=['move 2 13 2 1 9 0', 'pick 27 4', 'pencil 19 12 yellow', 'auto 10'])

# 13 relay: move the bar, mend the wire for the door, then flood the hot strip behind it.
g = Grid().ground(13, 0, 11).ground(13, 20)
g.rect(4, 12, 11, 12, '#')
g.rect(25, 0, 25, 7).rect(25, 8, 25, 12, 'D')
g.put(21, 12, '+').put(22, 12, 'Y').put(24, 12, 'Y').rect(26, 13, 30, 14, 'R')
g.put(16, 4, 'Y').put(4, 4, 'B').put(2, 11, 'P').put(31, 12, 'S')
level(g, name='relay.pxl', world=3, ink=9, par=7, tools='select, pencil, picker, fill', colors='',
      hint='Move the bar, mend the wire, then flood the red.',
      bot=['move 4 12 8 1 8 1', 'pick 16 4', 'pencil 23 12 yellow', 'pick 4 4', 'fill 27 13 blue', 'auto 14'])

# ------------------------------------------------------------------ World 4: The Glitch
# Corruption spreads; water and locked pixels stop it. The Glitch's core burns on hot red.

# 14 corruption: it spreads behind you. Cover the hot strip, bridge the gap and run.
g = Grid().ground(12, 0, 15).ground(12, 21)
g.rect(8, 12, 14, 12, 'R').put(0, 12, '%')
g.put(6, 11, 'P').put(29, 11, 'S')
level(g, name='corruption.pxl', world=4, ink=14, par=12, corrupt=0.7, tools='pencil', colors='black',
      hint='Cover the red, bridge the gap, then run.',
      bot=['line 8 12 14 12 black', 'line 16 12 20 12 black', 'auto 8'])

# 15 last stand: plug the corruption with water, mend the wire, then bridge the gap to the door.
g = Grid().ground(12, 0, 11).ground(12, 17)
g.rect(22, 0, 22, 7).rect(22, 8, 22, 11, 'D')
g.rect(0, 0, 3, 4).rect(1, 1, 2, 3, '.').put(1, 1, '%').put(2, 4, '.')
g.put(4, 2, '+').rect(5, 2, 21, 2, 'Y').put(14, 2, '.').rect(21, 3, 21, 8, 'Y')
g.put(27, 5, 'B').put(14, 5, 'Y').put(6, 11, 'P').put(29, 11, 'S')
level(g, name='last_stand.pxl', world=4, ink=9, par=7, corrupt=1.2, tools='pencil, picker', colors='black',
      hint='Plug the box with water, mend the wire, then bridge.',
      bot=['pick 27 5', 'pencil 2 4 blue', 'pick 14 5', 'pencil 14 2 yellow', 'line 12 12 16 12 black', 'auto 10'])

# 16 GLITCH.EXE: the core floods its quarantine box with corruption and poisons the pool you hide in.
# Three pools: the first drains after the first burn, the second after the next, and a pit lies before the third.
g = Grid().ground(15)
g.rect(0, 13, 5, 14, 'B').rect(6, 13, 6, 14)
g.rect(12, 13, 12, 14).rect(13, 13, 17, 14, 'B').rect(18, 13, 18, 14)
g.rect(19, 15, 24, 17, '.')
g.rect(25, 13, 28, 14, 'B')
g.rect(11, 1, 22, 11).rect(12, 2, 21, 10, '.').rect(14, 4, 19, 8, 'C')
g.rect(28, 1, 30, 3).put(29, 2, 'R')
g.put(2, 14, 'P').put(30, 14, 'S')
level(g, name='glitch_exe.pxl', world=4, ink=60, par=30, corrupt=2.0, tools='pencil, eraser, picker, fill', colors='black',
      hint='Burn the core with red. Hide in the pools.',
      bot=['pick 29 2', 'line 19 15 24 15 black', 'wait 4.5', 'fill 13 6 red', 'until 15 1 j', 'wait 0.5',
           'fill 14 6 red', 'until 27 1 j', 'wait 0.5', 'fill 15 6 red', 'wait 1', 'walk 1 4'])


if __name__ == '__main__':
    write_all()
