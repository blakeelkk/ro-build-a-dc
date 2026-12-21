# BRIEF
# idea      : warehouse building detail: a stepped stone cap for a 1.5-stud stone pillar
# finish    : clean prop | game_height 0.9 | dominant feature: the overhanging slab
# masses    : a wide slab and a tapered block on it
# palette   : two stone greys
import facet_kit as F

M = F.Model(__file__, 'Building_pillar_cap_stone', game_height=.84, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(stone='9c9ca5', light='c2c2ca'))
M.box('slab', 'stone', (0, 0, .2), (2.1, 2.1, .4), bevel=.05)
M.box('top', 'light', (0, 0, .62), (1.8, 1.8, .44), taper=.75, bevel=.04)
M.run()
