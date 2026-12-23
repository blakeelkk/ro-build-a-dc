# BRIEF
# idea      : the stand where players sell wood, in the classic Roblox look: chunky studded pieces, bright plastic colours
# finish    : clean prop | game_height 9.6 (8.5 wide, 4.2 deep) | dominant feature: the fat red and white awning
# masses    : plank counter, thick top, four posts, awning, sign (log -> coin), three big logs, cash and coins
# palette   : two bright woods, dark wood, red, white, gold, cash green
# The same from both sides: players come from the path and from their plot.
import facet_kit as F

M = F.Model(__file__, 'WoodStand', game_height=9.6, pitch=1, outline=0, bg='cfe3ee',
            palette=dict(wood='e09a4a', plank='c97f35', top='efb06a', post='8a4f26', bark='9a5a2c', cut='ffdca6', ring='d98f48',
                         red='ee3a35', white='fbf7ee', gold='f7a81b', shine='ffcb4d', cash='4fc93f', note='fbf7ee'))


def both(fn):
    """Build a detail on the front, and the same again on the back."""
    for side, turn in (('front', 0), ('back', 180)):
        fn(side, turn)


for i in range(5):  # the counter: fat planks in two tones
    M.box('plank %d' % i, ('wood', 'plank')[i % 2], ((i - 2) * 1.44, 0, 1.24), (1.44, 2.5 + .1 * (i % 2), 2.4), bevel=0)
M.box('top', 'top', (0, 0, 2.65), (8.1, 3.5, .6), bevel=.08)
for x in (-3.65, 3.65):
    for y in (-1.35, 1.35):
        M.box('post %g %g' % (x, y), 'post', (x, y, 3.25), (.76, .76, 6.5), bevel=0, studs=False)

for i in range(6):  # the awning: six fat stripes a side, each ending in a hanging flap
    a, b = (i - 3) * 1.42, (i - 2) * 1.42
    colour, lift = (('red', .06), ('white', 0))[i % 2]
    for s in (-1, 1):
        M.hull('stripe %d %d' % (i, s), colour, [(x, s * y, z + d) for x in (a, b) for y, z in ((2.0, 5.9), (0, 7.3)) for d in (0, .5 + lift)], bevel=0)
        M.hull('flap %d %d' % (i, s), colour, [(x, s * y, 6.5) for x in (a, b) for y in (1.75, 2.08 + lift)]
               + [(x, s * y, 5.25) for x in (a + .3, b - .3) for y in (1.75, 2.08 + lift)] + [(x, s * y, 5.5) for x in (a, b) for y in (1.75, 2.08 + lift)], bevel=0, studs=False)

M.box('sign', 'post', (0, 0, 8.5), (5.5, .7, 2.2), bevel=.08, studs=False)
M.box('ridge', 'post', (0, 0, 7.15), (8.3, .4, .5), bevel=0, studs=False)  # carries the stripes


def sign(side, turn):
    s = -1 if side == 'front' else 1
    M.box('board ' + side, 'top', (0, s * .4, 8.5), (5.0, .2, 1.75), bevel=0, studs=False)
    for name, x, rim, face, mark in (('log', -1.6, 'bark', 'cut', 'ring'), ('coin', 1.6, 'gold', 'shine', 'gold')):
        with M.at((x, s * .45, 8.5), rot=(-90 * s, 0, 0)):
            M.lathe('%s rim %s' % (name, side), rim, [(0, 0), (.74, 0), (.74, .25), (0, .25)], 8, studs=False)
            M.lathe('%s face %s' % (name, side), face, [(0, .2), (.55, .2), (.55, .31), (0, .31)], 8, studs=False)
            if name == 'log':
                M.lathe('log heart ' + side, mark, [(0, .25), (.24, .25), (.24, .37), (0, .37)], 8, studs=False)
            else:
                M.box('coin mark ' + side, mark, (0, 0, .32), (.2, .62, .1), bevel=0, studs=False)
    M.box('arrow shaft ' + side, 'red', (-.2, s * .55, 8.5), (.75, .16, .36), bevel=0, studs=False)
    M.hull('arrow head ' + side, 'red', [(x, s * y, z) for y in (.46, .64) for x, z in ((.1, 8.0), (.1, 9.0), (.72, 8.5))], bevel=0, studs=False)


both(sign)

for i, (x, z, colour) in enumerate(((-2.35, 3.6, 'bark'), (-1.0, 3.6, 'bark'), (-1.68, 4.72, 'post'))):  # big logs, cut ends to both sides
    with M.at((x, 0, z), rot=(90, 0, 0)):
        M.lathe('log %d' % i, colour, [(0, -1.4 + i * .02), (.66, -1.4 + i * .02), (.66, 1.4 - i * .02), (0, 1.4 - i * .02)], 8, studs=False)
        for e in (-1, 1):
            M.lathe('cut %d %d' % (i, e), 'cut', [(0, 1.35), (.52, 1.35), (.52, 1.47), (0, 1.47)] if e > 0 else [(0, -1.47), (.52, -1.47), (.52, -1.35), (0, -1.35)], 8, studs=False)
            M.lathe('heart %d %d' % (i, e), 'ring', [(0, 1.4), (.22, 1.4), (.22, 1.53), (0, 1.53)] if e > 0 else [(0, -1.53), (.22, -1.53), (.22, -1.4), (0, -1.4)], 8, studs=False)

M.box('cash', 'cash', (1.0, 0, 3.35), (1.3, 2.2, .85), bevel=0, studs=False)  # a fat bundle of notes with its paper band
M.box('band', 'note', (1.0, 0, 3.36), (1.38, .6, .92), bevel=0, studs=False)
for i, (x, y, h) in enumerate(((2.45, -.8, .8), (2.45, .8, .8), (2.6, 0, 1.4))):  # stacks of coins
    M.lathe('coins %d' % i, 'gold', [(0, 2.9), (.5, 2.9), (.5, 2.95 + h), (0, 2.95 + h)], 8, at=(x, y, 0), studs=False)
    M.lathe('coins top %d' % i, 'shine', [(0, 2.9 + h), (.36, 2.9 + h), (.36, 3.03 + h), (0, 3.03 + h)], 8, at=(x, y, 0), studs=False)
M.run()
