# BRIEF
# idea      : game UI icon: a claw hammer
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the steel head
# masses    : handle, grip, head
# palette   : wood, red grip, steel
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_build', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(handle='9a6235', grip='e5484d', head='8c96a8'))

M.path('handle', 'handle', [(-1.2, 0, .2), (.6, 0, 3.0)], [.4, .36], studs=False)
M.path('grip', 'grip', [(-1.3, 0, 0), (-.7, 0, 1.0)], [.5, .48], studs=False)
M.hull('head', 'head', [(-.3, -.4, 3.4), (-.3, .4, 3.4), (1.5, -.4, 2.3), (1.5, .4, 2.3), (-.8, -.4, 2.6), (-.8, .4, 2.6), (1.0, -.4, 1.6), (1.0, .4, 1.6)])
M.run()
