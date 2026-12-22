# BRIEF
# idea      : game UI icon: a stack of green banknotes with a gold coin in front
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the banknote stack
# masses    : three bills, their light bands, a coin
# palette   : bill greens, gold
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_cash', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(bill='4fb33c', band='a6e07e', gold='f5b82e', goldd='c98a17'))

for i in range(3):
    with M.at((0, .1 * i, .3 + .42 * i), rot=(0, 0, (-8, 4, -3)[i])):
        M.box('bill %d' % i, 'bill', (0, 0, 0), (3.2, 1.7, .36), bevel=.05)
        M.box('band %d' % i, 'band', (0, 0, .02), (.7, 1.74, .37), bevel=0, studs=False)
with M.at((1.1, -1.0, 1.05), rot=(90, 0, -15)):
    M.lathe('coin', 'gold', [(0, -.18), (.85, -.18), (.95, -.08), (.95, .08), (.85, .18), (0, .18)], 10)
    M.lathe('coin face', 'goldd', [(0, .17), (.55, .17), (.55, .22), (0, .22)], 10, studs=False)
M.run()
