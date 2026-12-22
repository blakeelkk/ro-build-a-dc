# BRIEF
# idea      : game UI icon: a woodcutter's axe
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the steel head
# masses    : handle, head, edge
# palette   : wood brown, steel, bright edge
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_axe', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(handle='9a6235', head='8c96a8', edge='e6ecf5'))

M.path('handle', 'handle', [(-1.3, 0, .2), (0, 0, 2.0), (.9, 0, 3.6)], [.38, .36, .34], studs=False)
M.hull('head', 'head', [(.2, -.25, 3.2), (.2, .25, 3.2), (1.6, -.15, 3.6), (1.6, .15, 3.6), (1.7, -.15, 2.2), (1.7, .15, 2.2), (.6, -.25, 2.8), (.6, .25, 2.8)])
M.hull('edge', 'edge', [(1.4, -.1, 3.55), (1.4, .1, 3.55), (2.0, 0, 3.75), (1.5, -.1, 2.3), (1.5, .1, 2.3), (2.0, 0, 2.05)], studs=False)
M.run()
