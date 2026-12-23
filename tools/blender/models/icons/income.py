# BRIEF
# idea      : game UI icon: a green arrow rising behind the cash icon's star coin
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the up arrow
# masses    : arrow, a coin with a raised rim and a star (the same coin as cash.py)
# palette   : gold, green
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_income', game_height=4, pitch=.6, outline=.07, bg='1e2235',
            palette=dict(gold='ffc22e', rim='ffdc62', deep='e08a12', arrow='6cc93e'))

M.plate('arrow', 'arrow', [(.4, .1), (1.3, .1), (1.3, 2.3), (2.0, 2.3), (.85, 4.0), (-.3, 2.3), (.4, 2.3)], thick=.6, at=(.65, .05, 0))
with M.at((-.45, -.2, 1.22), rot=(82, 0, -24)):
    M.lathe('coin', 'gold', [(0, -.2), (1.1, -.2), (1.22, -.1), (1.22, .1), (1.1, .2), (0, .2)], 14, studs=False)
    M.lathe('rim', 'rim', [(.88, .15), (.92, .3), (1.08, .3), (1.14, .15)], 14, studs=False, line=False)
    star = []
    for k in range(10):
        a, r = math.radians(90 + 36 * k), (.66, .31)[k % 2]
        star.append((r * math.cos(a), r * math.sin(a)))
    with M.at((0, 0, .24), rot=(-90, 0, 0)):
        M.plate('star', 'deep', star, thick=.14, studs=False, line=False)
M.run()
