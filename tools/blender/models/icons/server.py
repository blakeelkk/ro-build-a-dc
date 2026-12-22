# BRIEF
# idea      : game UI icon: a server blade with lights
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the wide grey blade
# masses    : blade, front panel, lights
# palette   : light grey, dark panel, green and blue lights
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_server', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(blade='b9c2d6', panel='2a3148', led='6cc93e', ledb='3faae8'))

M.box('blade', 'blade', (0, 0, 1.0), (3.6, 2.4, 1.2), bevel=.08)
M.box('panel', 'panel', (0, -1.2, 1.0), (3.2, .12, .8), bevel=.02, studs=False)
for i, (x, c) in enumerate(((-1.1, 'led'), (-.6, 'led'), (-.1, 'ledb'))):
    M.box('led %d' % i, c, (x, -1.28, 1.0), (.25, .08, .25), bevel=0, studs=False)
M.run()
