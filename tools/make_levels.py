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
    order = ['name', 'world', 'ink', 'par', 'tools', 'colors', 'corrupt', 'hint', 'intro_title']
    for i, (grid, h) in enumerate(LEVELS, 1):
        with open(os.path.join(OUT, '%02d.txt' % i), 'w', newline='\n') as f:
            for k in order:
                if k in h:
                    f.write(f'{k}: {h[k]}\n')
            for line in h.get('intro', []):
                f.write(f'intro: {line}\n')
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
      hint='Hold the left mouse button and drag across the gap to draw a bridge.',
      intro_title='Welcome to CANVAS.EXE',
      intro=['You are Pip, the last sprite in this file. Reach the floppy disk to save it.',
             'A/D or the arrows move, W or Space jumps. Hold jump to jump higher.',
             'The gap is too wide to jump. Drag the mouse across it to draw a bridge with the Pencil.'],
      bot=['line 10 12 15 12 black', 'auto 6'])

# 2 wrong way: erase a way through a wall, then cover a hot strip.
g = Grid().ground(12)
g.rect(6, 8, 14, 8).rect(10, 9, 10, 11, '#')
g.rect(16, 12, 22, 12, 'R')
g.put(2, 11, 'P').put(28, 11, 'S')
level(g, name='wrong_way.pxl', world=1, ink=9, par=8, tools='pencil, eraser', colors='black',
      hint='Erase one pixel of the wall (2), then cover the red with black (1).',
      intro_title='Erase and cover',
      intro=['Pip is only 1 pixel tall, so a 1 pixel hole is a doorway. Erase it with the Eraser (2).',
             'Red pixels are hot: touch one and the level restarts. Draw black over them to walk across.',
             'Every pixel you change costs 1 ink, so plan before you draw.'],
      bot=['erase 10 11', 'line 16 12 22 12 black', 'auto 6'])

# 3 pick a colour: take green from the sky and place a spring under the cliff.
g = Grid().ground(12)
g.rect(14, 6, 31, 11).put(12, 12, '.')
g.put(4, 5, 'G')
g.put(2, 11, 'P').put(28, 5, 'S')
level(g, name='pick_a_colour.pxl', world=1, ink=3, par=1, tools='pencil, picker', colors='',
      hint='Right-click the green pixel to pick it up, then draw a spring in the dip.',
      intro_title='Colours are materials',
      intro=['You can only draw colours you own. Right-click any coloured pixel to pick it up.',
             'Green is a spring: stand on it and it throws you high into the air.',
             'Pick up the green pixel in the sky, then pencil a spring into the dip by the cliff.'],
      bot=['pick 4 5', 'pencil 12 12 green', 'until 12 1', 'auto 8'])

# 4 undo bridge: ink for one bridge, three gaps, and a ceiling that stops jumping.
g = Grid().ground(11)
g.rect(0, 9, 31, 9)
for x0 in (6, 14, 22):
    g.rect(x0, 11, x0 + 4, 17, '.')
g.put(1, 10, 'P').put(30, 10, 'S')
level(g, name='undo_bridge.pxl', world=1, ink=6, par=5, tools='pencil', colors='black',
      hint='Bridge, cross, press Z to undo it and get the ink back, then the next one.',
      intro_title='Undo gives ink back',
      intro=['Press Z to undo your last edit. You get all of its ink back! Y redoes it.',
             'You only have ink for one bridge, but there are three gaps.',
             'Build a bridge, cross it, undo it, then build the next one.'],
      bot=['line 6 11 10 11 black', 'until 12 1', 'undo', 'line 14 11 18 11 black', 'until 20 1', 'undo',
           'line 22 11 26 11 black', 'auto 5'])

# 5 spring over: a hot pit too wide to jump; a spring before it throws you onto the ledge.
g = Grid().ground(13).ground(11, 16)
g.rect(11, 13, 15, 13, 'R').put(10, 13, '.')
g.rect(6, 2, 14, 2, 'R')
g.put(3, 6, 'G').put(2, 12, 'P').put(29, 10, 'S')
level(g, name='spring_over.pxl', world=1, ink=3, par=1, tools='pencil, picker', colors='',
      hint='A spring just before the pit throws you over it. Mind the hot ceiling.',
      intro_title='Over the pit',
      intro=['Springs keep your speed, so a running bounce flies far.',
             'Put one spring right before the hot pit and run at it.'],
      bot=['pick 3 6', 'pencil 10 13 green', 'until 10 1', 'auto 8'])

# 6 hilltop: three obstacles. The ink covers the plain way; gold needs two springs.
g = Grid().ground(13).ground(7, 19)
g.rect(4, 7, 8, 7).rect(7, 8, 7, 12, '#')
g.rect(11, 13, 15, 13, 'R').put(10, 13, '.').put(18, 13, '.')
g.put(16, 3, 'G').put(2, 12, 'P').put(29, 6, 'S')
level(g, name='hilltop.pxl', world=1, ink=8, par=3, tools='pencil, eraser, picker', colors='black',
      hint='Doorway, pit, cliff. Gold: 3 ink. Springs keep you moving...',
      intro_title='Hilltop',
      intro=['Every level has a gold floppy for saving it with little ink. See the gold line on the ink bar.',
             'The plain way costs 8 ink. Can you do it with 3?'],
      bot=['erase 7 12', 'pick 16 3', 'pencil 10 13 green', 'pencil 18 13 green', 'auto 10'])

# 7 one spring: two cliffs, one ink. Bounce, undo, bounce again.
g = Grid().ground(14).ground(9, 10).ground(4, 22)
g.rect(15, 9, 17, 9, 'R').put(8, 14, '.').put(20, 9, '.')
g.put(2, 2, 'G').put(2, 13, 'P').put(29, 3, 'S')
level(g, name='one_spring.pxl', world=1, ink=1, par=1, tools='pencil, picker', colors='',
      hint='One ink, two cliffs. Undo (Z) the first spring once you are up.',
      intro_title='One spring',
      intro=['World 1 exam: one ink and two cliffs.',
             'Undo gives back ink from anything, springs too.'],
      bot=['pick 2 2', 'pencil 8 14 green', 'until 12 1', 'undo', 'pencil 20 9 green', 'until 14 1', 'jump 1 0.7', 'until 20 1', 'auto 8'])

# ------------------------------------------------------------------ World 2: Caves
# Fill Bucket and water; pixel bugs that eat the ink you draw.

# 8 make a splash: fill a hot pit with water and swim across.
g = Grid().ground(12)
g.rect(0, 0, 31, 1).rect(10, 12, 17, 14, 'R')
g.put(4, 4, 'B').put(2, 11, 'P').put(28, 11, 'S')
level(g, name='make_a_splash.pxl', world=2, ink=6, par=6, tools='picker, fill', colors='',
      hint='Pick up blue, then fill the hot pit: 1 ink per 4 pixels.',
      intro_title='The Fill Bucket',
      intro=['The Fill Bucket (4) recolours a whole connected area for 1 ink per 4 pixels.',
             'Blue is water: you sink slowly and press jump to swim up.',
             'Pick up blue and fill the hot pit with water.'],
      bot=['pick 4 4', 'fill 12 13 blue', 'auto 10'])

# 9 leaky bucket: the pit leaks into a huge hot lake below. Plug it first.
g = Grid().ground(10)
g.rect(0, 0, 31, 1).rect(10, 10, 19, 11, 'R').rect(14, 12, 14, 13, 'R').rect(1, 14, 30, 16, 'R')
g.put(3, 4, 'B').put(2, 9, 'P').put(28, 9, 'S')
level(g, name='leaky_bucket.pxl', world=2, ink=8, par=6, tools='pencil, picker, fill', colors='black',
      hint='The pit leaks into the lake below. Plug the leak before you fill.',
      intro_title='Leaky bucket',
      intro=['A fill spreads through every touching pixel of the same colour.',
             'This pit leaks into a huge lake. Plug the leak with one black pixel, then fill.'],
      bot=['pencil 14 12 black', 'pick 3 4', 'fill 12 10 blue', 'auto 10'])

# 10 bug bridge: a bug eats bridges. Squash it or jump it.
g = Grid().ground(12, 0, 11).ground(12, 18)
g.put(26, 11, 'q').put(2, 11, 'P').put(29, 11, 'S')
level(g, name='bug_bridge.pxl', world=2, ink=8, par=7, tools='pencil, eraser', colors='black',
      hint='Bugs eat the ink you draw, and bite. Erase a bug to squash it (1 ink).',
      intro_title='Pixel bugs',
      intro=['Pixel bugs crawl along the ground and eat any ink you drew.',
             'They bite, too. Erase a bug to squash it (1 ink), or jump over it.',
             'Bugs drown in water and burn on hot pixels.'],
      bot=['line 12 12 17 12 black', 'squash', 'auto 6'])

# 11 dam the lake: wall off part of the lake so the fill stays cheap.
g = Grid().ground(13)
g.rect(0, 0, 31, 1).rect(8, 13, 23, 14, 'R').rect(20, 15, 22, 15, 'R').rect(2, 16, 30, 16, 'R')
g.put(4, 4, 'B').put(2, 12, 'P').put(28, 12, 'S')
level(g, name='dam_the_lake.pxl', world=2, ink=12, par=11, tools='pencil, picker, fill', colors='black',
      hint='The hot lake runs on under the floor. Dam it with black before you fill.',
      intro_title='Dam the lake',
      intro=['The lake runs on under the floor to the right. Filling all of it costs too much.',
             'Draw a black dam to cut it off, then fill only the part you need.'],
      bot=['line 20 15 22 15 black', 'pick 4 4', 'fill 12 14 blue', 'auto 10'])

# 12 cave in: bugs in the way, a hot pool, and only enough ink if you use water on the bugs.
g = Grid().ground(12, 0, 9).ground(12, 16)
g.rect(0, 0, 31, 1).rect(10, 15, 15, 17, 'R').rect(10, 12, 15, 14, '.')
g.rect(19, 12, 25, 13, 'R')
g.put(20, 11, 'b').put(24, 11, 'q').put(5, 4, 'B').put(2, 11, 'P').put(29, 11, 'S')
level(g, name='cave_in.pxl', world=2, ink=12, par=10, tools='pencil, eraser, picker, fill', colors='black',
      hint='Bridge the hole, then deal with the hot pool and its bugs. Gold: 10 ink.',
      intro_title='Cave in',
      intro=['World 2 exam. A hole, a hot pool and two hungry bugs.',
             'Water drowns bugs. Water is also something you can swim through.'],
      bot=['line 10 12 15 12 black', 'pick 5 4', 'fill 21 12 blue', 'auto 10'])

# ------------------------------------------------------------------ World 3: Blocks
# Select & Move; wires, batteries and doors.

# 13 cut and paste: move a bar across the gap.
g = Grid().ground(13, 0, 11).ground(13, 20)
g.rect(4, 12, 11, 12, '#')
g.put(2, 11, 'P').put(28, 12, 'S')
level(g, name='cut_and_paste.pxl', world=3, ink=3, par=3, tools='select', colors='',
      hint='Press 5, drag a box over the black bar, then click where it should go.',
      intro_title='Select & Move',
      intro=['Select & Move (5): drag a box over pixels, then click where its top-left should go.',
             'Each move costs 3 ink, however many pixels you move.',
             'Move the black bar into the gap.'],
      bot=['move 4 12 8 1 8 1', 'auto 6'])

# 14 power on: close the gap in the wire to open the door.
g = Grid().ground(12)
g.rect(20, 0, 20, 7).rect(20, 8, 20, 11, 'D')
g.put(6, 11, '+').rect(7, 11, 12, 11, 'Y').rect(14, 11, 19, 11, 'Y')
g.put(16, 4, 'Y').put(2, 11, 'P').put(28, 11, 'S')
level(g, name='power_on.pxl', world=3, ink=2, par=1, tools='pencil, picker', colors='',
      hint='Pick up the yellow wire and close the gap. Power opens doors.',
      intro_title='Wires and doors',
      intro=['A battery powers any yellow wire touching it. Powered wire opens the doors it touches.',
             'Pick up yellow and close the gap in the wire.'],
      bot=['pick 16 4', 'pencil 13 11 yellow', 'auto 6'])

# 15 trapdoor: the floor over the pit is a powered door. Cut the power to close it.
g = Grid().ground(12, 0, 9).ground(12, 18)
g.rect(10, 12, 17, 12, 'D').rect(10, 13, 17, 17, 'R')
g.put(13, 15, '+').rect(13, 14, 13, 14, 'Y').put(13, 13, 'Y')
g.rect(10, 13, 12, 13, 'R').rect(14, 13, 17, 13, 'R')
g.put(2, 11, 'P').put(28, 11, 'S')
level(g, name='trapdoor.pxl', world=3, ink=2, par=1, tools='eraser', colors='',
      hint='An open door is a hole. Cut its power and it shuts into a floor.',
      intro_title='Trapdoor',
      intro=['Doors are solid when shut and open when powered.',
             'This floor is a door, held open by the battery below. Cut the wire.'],
      bot=['erase 13 14', 'auto 6'])

# 16 move the pad: carry the spring pad to where it is needed, then power a door.
g = Grid().ground(13)
g.rect(13, 6, 13, 12).rect(24, 0, 24, 8).rect(24, 9, 24, 12, 'D')
g.rect(2, 13, 3, 13, 'G').rect(11, 13, 12, 13, '.')
g.put(15, 12, '+').rect(16, 12, 18, 12, 'Y').rect(20, 12, 23, 12, 'Y').put(27, 4, 'Y')
g.put(5, 12, 'P').put(29, 12, 'S')
level(g, name='move_the_pad.pxl', world=3, ink=5, par=4, tools='select, pencil, picker', colors='',
      hint='Move the spring pad into the groove by the wall, then mend the wire.',
      intro_title='Move the pad',
      intro=['Select & Move works on springs too.',
             'Move the pad up to the wall, bounce over, then fix the wire to the door.'],
      bot=['move 2 13 2 1 9 0', 'pick 27 4', 'pencil 19 12 yellow', 'auto 10'])

# 17 circuit breaker: one gap feeds both doors. Cross the trapdoor while it is still shut.
g = Grid().ground(12)
g.rect(8, 12, 13, 12, 'D').rect(8, 13, 13, 17, 'R')
g.rect(24, 0, 24, 3).rect(24, 8, 24, 11, 'D')
g.put(20, 2, '+').put(20, 3, '.').rect(14, 4, 24, 4, 'Y').rect(24, 5, 24, 7, 'Y')
g.rect(14, 5, 14, 11, 'Y').put(13, 11, 'Y')
g.put(2, 11, 'P').put(29, 11, 'S')
level(g, name='circuit_breaker.pxl', world=3, ink=3, par=1, tools='pencil, eraser, picker', colors='',
      hint='One gap powers both doors: the wall door and the trapdoor. Think about order.',
      intro_title='Circuit breaker',
      intro=['World 3 exam. Mending the wire under the battery powers both doors at once.',
             'The open wall door lets you through, the open trapdoor drops you into the heat.',
             'You could cut the trapdoor wire first... or is there a cheaper way?'],
      bot=['pick 18 4', 'until 17 1', 'pencil 20 3 yellow', 'auto 6'])

# ------------------------------------------------------------------ World 4: The Glitch
# Corruption spreads; water and locked pixels stop it. The Glitch's core burns on hot red.

# 18 corruption: it eats the floor behind you. Run, and bridge fast.
g = Grid().ground(12, 0, 15).ground(12, 21)
g.rect(0, 12, 0, 12, '%')
g.put(3, 11, 'P').put(29, 11, 'S')
level(g, name='corruption.pxl', world=4, ink=6, par=5, corrupt=0.6, tools='pencil', colors='black',
      hint='Corruption spreads every moment. Bridge the gap and run!',
      intro_title='Corruption',
      intro=['Something is eating the file. Corruption spreads into the pixels next to it.',
             'It eats paper, ink, springs, hot pixels and wire. Water and locked pixels stop it.',
             'Touch it and the level restarts. Move fast.'],
      bot=['line 16 12 20 12 black', 'auto 8'])

# 19 water wall: a blob grows towards the only path. Wall it off with water.
g = Grid().ground(12)
g.rect(0, 0, 31, 1).rect(10, 2, 10, 8).rect(10, 9, 10, 11, '.')
g.rect(3, 4, 4, 5, '%')
g.rect(11, 4, 11, 11, '.')
g.put(20, 4, 'B').put(14, 11, 'P').put(29, 11, 'S')
level(g, name='water_wall.pxl', world=4, ink=4, par=3, corrupt=0.5, tools='pencil, picker, fill', colors='',
      hint='Water stops corruption. Plug the doorway with water before it gets through.',
      intro_title='Water wall',
      intro=['Corruption cannot cross water.',
             'Block the doorway with water, then walk calmly to the disk.'],
      bot=['pick 20 4', 'line 10 9 10 11 blue', 'auto 8'])

# 20 power cut: corruption in a box with one way out. Plug it, then mend the wire before it eats it.
g = Grid().ground(12)
g.rect(22, 0, 22, 7).rect(22, 8, 22, 11, 'D')
g.rect(0, 0, 3, 4).rect(1, 1, 2, 3, '.').put(1, 1, '%').put(2, 4, '.')
g.put(4, 2, '+').rect(5, 2, 21, 2, 'Y').put(14, 2, '.').rect(21, 3, 21, 8, 'Y')
g.put(27, 5, 'B').put(6, 11, 'P').put(29, 11, 'S')
level(g, name='power_cut.pxl', world=4, ink=4, par=2, corrupt=0.9, tools='pencil, picker', colors='',
      hint='Plug the hole in the box with water, then mend the wire to the door.',
      intro_title='Power cut',
      intro=['Corruption eats wire too. If it eats this wire, the door stays shut for good.',
             'It can only get out of its box through one hole. Water stops it.'],
      bot=['pick 27 5', 'pencil 2 4 blue', 'pick 5 2', 'pencil 14 2 yellow', 'auto 8'])

# 21 GLITCH.EXE: the core floods its quarantine box with corruption and poisons the pool you hide in.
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
      hint='Burn the core with red, but keep moving: the boss poisons the pool you hide in.',
      intro_title='GLITCH.EXE',
      intro=['GLITCH.EXE seals the floppy disk until its core is burnt away. Its box holds it in, for now.',
             'Corruption cannot enter water, so hide in a pool. Fill red into the corruption by the core to burn a layer.',
             'Each burn poisons your pool: it flashes, then drains. Run to the next pool before it does.',
             'There is a pit before the last pool. Draw a bridge over it with the Pencil.'],
      bot=['pick 29 2', 'line 19 15 24 15 black', 'wait 4.5', 'fill 13 6 red', 'until 15 1 j', 'wait 0.5',
           'fill 14 6 red', 'until 27 1 j', 'wait 0.5', 'fill 15 6 red', 'wait 1', 'walk 1 4'])

if __name__ == '__main__':
    write_all()
