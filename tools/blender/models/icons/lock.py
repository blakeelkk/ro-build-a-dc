# BRIEF
# idea      : game UI icon: a padlock
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the gold body
# masses    : body, shackle, keyhole
# palette   : gold, steel, dark
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_lock', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(body='f5b82e', shackle='9aa6bd', hole='3b4560'))

M.path('shackle', 'shackle', [(-.9, 0, 1.8), (-.9, 0, 3.0), (0, 0, 3.6), (.9, 0, 3.0), (.9, 0, 1.8)], [.42, .42, .42, .42, .42], studs=False)
M.box('body', 'body', (0, 0, 1.15), (2.6, 1.4, 2.2), bevel=.12)
M.box('keyhole', 'hole', (0, -.71, 1.2), (.35, .06, .8), bevel=0, studs=False)
M.run()
