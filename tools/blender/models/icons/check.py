# BRIEF
# idea      : game UI icon: a tick mark
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the green tick
# masses    : one tick and a darker back
# palette   : green, dark green
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_check', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(a='6cc93e', b='3f8f24'))

T = [(-1.8, 2.0), (-.6, .8), (1.8, 3.4), (2.4, 2.8), (-.6, 0), (-2.4, 1.6)]
M.plate('back', 'b', T, thick=.5, at=(.12, .25, -.03))
M.plate('tick', 'a', T, thick=.5)
M.run()
