# BRIEF
# idea      : game UI icon: a chunk of brick wall
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the brick courses
# masses    : three rows of bricks
# palette   : two brick reds
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_wall', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(a='c9563c', b='a8432e'))

for row in range(3):
    off = .5 if row % 2 else 0
    for i in range(3):
        x = -1.5 + i * 1.5 + off
        M.box('brick %d %d' % (row, i), 'ab'[(row + i) % 2], (x, 0, .45 + row * .92), (1.42, .9, .96), bevel=.05)
M.run()
