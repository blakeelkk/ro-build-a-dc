# BRIEF
# idea      : game UI icon: a box fan
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the fan blades in a square frame
# masses    : frame, hub, four blades
# palette   : blue-grey, ice blue, white
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_cooler', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(frame='4f6a8a', blade='8fd3ff', hub='ffffff'))

with M.at((0, 0, 2.0), rot=(90, 0, 0)):
    M.tube('frame', 'frame', 3.6, -.3, .3, wall=.35, studs=False)
    M.lathe('hub', 'hub', [(0, -.25), (.45, -.25), (.45, .35), (0, .4)], 8, studs=False)
for i in range(4):
    a = math.radians(45 + 90 * i)
    M.blade('blade %d' % i, 'blade', (0, -.05, 2.0), (math.cos(a), 0, math.sin(a)), 1.5, .9, thick=.12, face=(0, -1, 0), belly=.6, root=.4, tip=.6, studs=False)
M.run()
