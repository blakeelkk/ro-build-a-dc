# BRIEF
# idea      : game UI icon: a pitched roof on a little house
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the red gable roof
# masses    : house box, two roof slopes, door
# palette   : grey, red, dark
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_roof', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(house='c8ccd6', roof='e5484d', door='3b4560'))

M.box('house', 'house', (0, 0, 1.0), (2.8, 2.2, 2.0), bevel=.06)
for s in (-1, 1):
    M.hull('slope %d' % s, 'roof', [(0, -1.4, 3.2), (0, 1.4, 3.2), (s * 1.9, -1.4, 1.4), (s * 1.9, 1.4, 1.4), (s * 1.9, -1.4, 1.7), (s * 1.9, 1.4, 1.7), (0, -1.4, 3.5), (0, 1.4, 3.5)])
M.box('door', 'door', (0, -1.12, .6), (.8, .08, 1.2), bevel=0, studs=False)
M.run()
