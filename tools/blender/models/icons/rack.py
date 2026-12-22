# BRIEF
# idea      : game UI icon: a server rack cabinet with glowing slots
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the tall dark cabinet
# masses    : cabinet, three slot fronts, lights
# palette   : dark steel, light grey, green and blue lights
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_rack', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(steel='3b4560', slot='b9c2d6', led='6cc93e', ledb='3faae8'))

M.box('cabinet', 'steel', (0, 0, 2.0), (2.2, 1.6, 4.0), taper=.96, bevel=.08)
for i, z in enumerate((3.1, 2.0, .9)):
    M.box('slot %d' % i, 'slot', (0, -.78, z), (1.8, .1, .8), bevel=.03, studs=False)
    M.box('led %d' % i, ('led', 'ledb', 'led')[i], (.6, -.85, z), (.2, .08, .2), bevel=0, studs=False)
M.run()
