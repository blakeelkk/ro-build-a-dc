# BRIEF
# idea      : game UI icon: a cut log lying on its side, with a leaf on a twig
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the log's pale cut end
# masses    : the log, its cut end, rings, a twig and a leaf
# palette   : bark brown, pale wood, leaf green
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_wood', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(bark='8a5a2e', cut='e8c07f', ring='c8975a', leaf='5cc04a'))

with M.at((0, 0, 1.1), rot=(0, -90, 55)):
    M.lathe('log', 'bark', [(1.05, -1.6), (1.1, -.8), (1.05, 1.5)], 8)
    M.lathe('cut end', 'cut', [(0, 1.48), (.92, 1.48), (.92, 1.62), (0, 1.62)], 8, studs=False)
    M.lathe('ring', 'ring', [(0, 1.61), (.45, 1.61), (.45, 1.66), (0, 1.66)], 8, studs=False)
M.path('twig', 'bark', [(-.6, .1, 2.0), (-.9, .1, 2.7)], [.22, .14], studs=False)
M.blade('leaf', 'leaf', (-.9, .05, 2.65), (-.6, -.2, 1), 1.0, .6, thick=.14, belly=.45, studs=False)
M.run()
