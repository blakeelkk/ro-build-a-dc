# BRIEF
# idea      : game UI icon: a flame
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the outer flame
# masses    : outer flame, inner flame
# palette   : orange-red, yellow
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_heat', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(outer='ff6a2a', inner='ffd23f'))

OUT = [(0, 0), (1.2, .5), (1.45, 1.6), (1.0, 2.6), (.9, 2.1), (.45, 3.0), (.2, 4.0), (-.4, 3.1), (-1.05, 2.4), (-1.45, 1.5), (-1.2, .5)]
M.plate('flame', 'outer', OUT, thick=.6)
INN = [(0, .25), (.75, .6), (.9, 1.4), (.45, 2.2), (.05, 2.9), (-.35, 2.2), (-.85, 1.4), (-.7, .6)]
M.plate('core', 'inner', INN, thick=.3, at=(0, -.4, 0))
M.run()
