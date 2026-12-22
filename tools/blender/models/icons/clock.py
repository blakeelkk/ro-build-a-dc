# BRIEF
# idea      : game UI icon: an alarm clock
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the round white face
# masses    : rim, face, hands, bells
# palette   : red, white, dark
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_clock', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(rim='e5484d', face='ffffff', hand='2a3148'))

with M.at((0, 0, 1.9), rot=(90, 0, 0)):
    M.lathe('rim', 'rim', [(0, -.45), (1.8, -.45), (1.9, -.2), (1.9, .2), (1.8, .45), (0, .45)], 12)
    M.lathe('face', 'face', [(0, .44), (1.5, .44), (1.5, .5), (0, .5)], 12, studs=False)
M.box('hour', 'hand', (0, -.52, 2.3), (.18, .06, .9), bevel=0, studs=False)
M.box('minute', 'hand', (.45, -.53, 1.9), (.9, .06, .16), bevel=0, studs=False)
for s in (-1, 1):
    with M.at((s * 1.2, 0, 3.6), rot=(0, s * 30, 0)):
        M.lathe('bell %d' % s, 'rim', [(.55, -.25), (.5, .1), (0, .35)], 8, studs=False)
M.run()
