# BRIEF
# idea      : game UI icon: a diesel generator with a lightning badge
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the yellow body
# masses    : body, grille, feet, exhaust, badge
# palette   : yellow, dark grey, white
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_generator', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(body='f2b22e', grille='2a3148', bolt='ffffff'))

M.box('body', 'body', (0, 0, 1.5), (3.2, 2.0, 2.2), bevel=.12)
M.box('grille', 'grille', (-.6, -1.0, 1.5), (1.4, .12, 1.4), bevel=.02, studs=False)
for x in (-1.2, 1.2):
    M.box('foot %g' % x, 'grille', (x, 0, .2), (.5, 1.8, .4), bevel=.03, studs=False)
M.path('exhaust', 'grille', [(1.0, .4, 2.5), (1.0, .4, 3.4)], [.35, .3], studs=False)
M.plate('badge', 'bolt', [(.1, 1.1), (.6, 1.6), (.4, 1.6), (.65, 2.0), (.95, 2.0), (.75, 1.65), (.95, 1.65), (.45, 1.1)], thick=.12, at=(.6, -1.05, 0), studs=False)
M.run()
