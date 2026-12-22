# BRIEF
# idea      : game UI icon: a square floor tile of planks
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the flat slab
# masses    : four planks
# palette   : two wood tones
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_floor', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(a='c48d52', b='a8743f'))

for i in range(4):
    M.box('plank %d' % i, 'ab'[i % 2], (-1.5 + i, 0, .25), (.96, 4.0, .5), bevel=.05)
M.run()
