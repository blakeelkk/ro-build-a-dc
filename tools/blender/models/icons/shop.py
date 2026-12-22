# BRIEF
# idea      : game UI icon: a shopping basket
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the red basket
# masses    : basket, rim, handle
# palette   : red, dark red
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_shop', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(basket='e5484d', rim='a12e33'))

M.loft('basket', 'basket', [(0, 0, 0, 2.6, 1.8), (0, 0, 1.6, 3.4, 2.4)], 4)
M.box('rim', 'rim', (0, 0, 1.7), (3.6, 2.6, .3), bevel=.05, studs=False)
M.path('handle', 'rim', [(-1.4, 0, 1.8), (-1.0, 0, 3.2), (1.0, 0, 3.2), (1.4, 0, 1.8)], [.28, .28, .28, .28], studs=False)
M.run()
