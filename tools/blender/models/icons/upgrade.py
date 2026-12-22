# BRIEF
# idea      : game UI icon: a double up-chevron
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the two stacked chevrons
# masses    : two chevrons
# palette   : gold, orange
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_upgrade', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(a='f5b82e', b='f08a1c'))

CH = [(-1.8, 0), (0, 1.8), (1.8, 0), (1.8, -.9), (0, .9), (-1.8, -.9)]
M.plate('lower', 'b', [(x, z + 1.2) for x, z in CH], thick=.6)
M.plate('upper', 'a', [(x * .86, z + 2.0) for x, z in CH], thick=.6, at=(0, -.15, 0))
M.run()
