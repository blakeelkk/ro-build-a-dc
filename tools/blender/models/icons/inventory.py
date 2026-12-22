# BRIEF
# idea      : game UI icon: a cardboard storage box
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the box with its open flaps
# masses    : box, tape strip, two flaps
# palette   : cardboard tan, tape
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_inventory', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(box='d4a160', tape='f0d39a', dark='a87638'))

M.box('box', 'box', (0, 0, 1.4), (3.2, 2.6, 2.6), taper=1.02, bevel=.08)
M.box('tape', 'tape', (0, -1.31, 1.9), (3.25, .06, .5), bevel=0, studs=False)
for s in (-1, 1):
    M.hull('flap %d' % s, 'dark', [(s * .1, -1.25, 2.55), (s * .1, 1.25, 2.55), (s * 1.6, -1.25, 2.55), (s * 1.6, 1.25, 2.55), (s * 2.0, -1.25, 3.4), (s * 2.0, 1.25, 3.4)], studs=False)
M.run()
