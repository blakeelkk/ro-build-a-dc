# BRIEF
# idea      : game UI icon: three cut logs stacked in a pyramid
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the three pale cut ends
# masses    : three logs, their cut ends with one ring and a heart each, a leaf
# palette   : bark browns, pale wood, leaf green
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_wood', game_height=4, pitch=.6, outline=.07, bg='1e2235',
            palette=dict(bark='7d4a24', bark2='8f562b', cut='ffdca6', ring='d98f48', leaf='5fd048'))

with M.at((0, 0, 0), rot=(0, 0, 26)):
    for i, (y, z, colour) in enumerate(((-1.02, 1.0, 'bark'), (1.02, 1.0, 'bark'), (0, 2.72, 'bark2'))):
        with M.at(((-.25, .1, -.05)[i], y, z), rot=(0, -90, 0)):  # local +Z: the cut end, facing the camera's side
            M.lathe('log %d' % i, colour, [(0, -1.75), (.98, -1.75), (1.04, -1.6), (1.04, 1.5), (.98, 1.65), (0, 1.65)], 10)
            M.lathe('cut %d' % i, 'cut', [(0, 1.6), (.84, 1.6), (.84, 1.76), (0, 1.76)], 10, studs=False, line=False)
            M.lathe('ring %d' % i, 'ring', [(.44, 1.7), (.44, 1.82), (.58, 1.82), (.58, 1.7)], 10, studs=False, line=False)
            M.lathe('heart %d' % i, 'ring', [(0, 1.7), (.18, 1.7), (.18, 1.82), (0, 1.82)], 8, studs=False, line=False)
    M.blade('leaf', 'leaf', (.1, -.25, 3.6), (.55, -.25, 1), 1.25, .8, thick=.16, belly=.45, studs=False)
M.run()
