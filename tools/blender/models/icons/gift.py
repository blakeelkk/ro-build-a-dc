# BRIEF
# idea      : game UI icon: a wrapped present
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the red box with a gold bow
# masses    : box, lid, ribbons, bow loops
# palette   : red, gold
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_gift', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(box='e5484d', ribbon='f5b82e'))

M.box('box', 'box', (0, 0, 1.1), (2.8, 2.8, 2.2), bevel=.08)
M.box('lid', 'box', (0, 0, 2.4), (3.1, 3.1, .5), bevel=.08)
M.box('ribbon x', 'ribbon', (0, 0, 1.33), (.5, 2.86, 2.54), bevel=0, studs=False)
M.box('ribbon y', 'ribbon', (0, 0, 1.33), (2.86, .5, 2.54), bevel=0, studs=False)
for s in (-1, 1):
    M.blade('loop %d' % s, 'ribbon', (0, 0, 2.65), (s * .8, 0, 1), 1.2, .9, thick=.3, belly=.6, root=.3, tip=.6, studs=False)
M.run()
