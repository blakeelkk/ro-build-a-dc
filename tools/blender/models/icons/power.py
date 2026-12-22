# BRIEF
# idea      : game UI icon: a lightning bolt
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the zigzag bolt
# masses    : one thick bolt and a darker back layer
# palette   : yellow, orange
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_power', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(bolt='ffd23f', back='f08a1c'))

BOLT = [(.35, 4.0), (-1.1, 1.6), (.05, 1.6), (-.55, 0), (1.25, 2.55), (.05, 2.55), (.85, 4.0)]
M.plate('bolt back', 'back', BOLT, thick=.5, at=(.06, .18, -.06))
M.plate('bolt', 'bolt', BOLT, thick=.5)
M.run()
