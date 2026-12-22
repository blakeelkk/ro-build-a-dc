# BRIEF
# idea      : game UI icon: a green arrow rising from a gold coin
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the up arrow
# masses    : coin, arrow
# palette   : gold, green
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_income', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(gold='f5b82e', goldd='c98a17', arrow='6cc93e'))

with M.at((-.5, 0, 1.0), rot=(90, 0, 0)):
    M.lathe('coin', 'gold', [(0, -.2), (1.0, -.2), (1.1, -.08), (1.1, .08), (1.0, .2), (0, .2)], 10)
    M.lathe('coin face', 'goldd', [(0, .19), (.62, .19), (.62, .25), (0, .25)], 10, studs=False)
M.plate('arrow', 'arrow', [(.55, .1), (1.15, .1), (1.15, 2.4), (1.75, 2.4), (.85, 4.0), (-.05, 2.4), (.55, 2.4)], thick=.55, at=(0, -.3, 0))
M.run()
