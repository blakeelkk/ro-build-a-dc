# BRIEF
# idea      : game UI icon: a fat bundle of banknotes with a big gold coin in front
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the coin
# masses    : two thick bundles, their paper bands, a printed seal on top, a coin with a raised rim and a star
# palette   : bill greens, cream band, gold
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_cash', game_height=4, pitch=.6, outline=.07, bg='1e2235',
            palette=dict(bill='43b538', note='7fd65f', band='fff0c2', gold='ffc22e', rim='ffdc62', deep='e08a12'))

for i, turn in enumerate((-7, 5)):
    with M.at((0, .35, .5 + 1.0 * i), rot=(0, 0, turn)):
        M.box('bundle %d' % i, 'bill', (0, 0, 0), (3.7, 2.3, .96), bevel=.12)
        M.box('band %d' % i, 'band', (-.55, 0, 0), (.85, 2.36, 1.02), bevel=.05, studs=False, line=False)
with M.at((0, .35, 1.98), rot=(0, 0, 5)):
    M.box('print', 'note', (.98, 0, .02), (1.3, 1.6, .08), bevel=0, studs=False, line=False)

# the coin leans back a little against the bundles, turned to the icon camera (front left)
with M.at((.75, -1.45, 1.22), rot=(82, 0, -24)):
    M.lathe('coin', 'gold', [(0, -.2), (1.1, -.2), (1.22, -.1), (1.22, .1), (1.1, .2), (0, .2)], 14, studs=False)
    M.lathe('rim', 'rim', [(.88, .15), (.92, .3), (1.08, .3), (1.14, .15)], 14, studs=False, line=False)
    star = []
    for k in range(10):
        a, r = math.radians(90 + 36 * k), (.66, .31)[k % 2]
        star.append((r * math.cos(a), r * math.sin(a)))
    with M.at((0, 0, .24), rot=(-90, 0, 0)):
        M.plate('star', 'deep', [(x, y) for x, y in star], thick=.14, studs=False, line=False)
M.run()
