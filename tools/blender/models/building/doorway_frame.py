# BRIEF
# idea      : warehouse building detail: a steel frame round a 4 x 7 doorway, with a hazard-striped header
# finish    : clean prop | game_height 7.8 | dominant feature: the heavy header with its yellow stripe
# masses    : 2 jambs, a header slightly wider than the jambs, a low threshold, a yellow stripe on the header front
# palette   : steel, darker steel, safety yellow
import facet_kit as F

M = F.Model(__file__, 'Building_doorway_frame', game_height=7.8, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(steel='5b7184', dark='465a6b', hazard='e3a512'))
for x in (-2.3, 2.3):
    M.box('jamb %g' % x, 'steel', (x, 0, 3.6), (.6, 1.2, 7.2), bevel=.05)
M.box('header', 'steel', (0, 0, 7.4), (5.8, 1.3, .8), taper=(1, .85), bevel=.06)
M.box('stripe', 'hazard', (0, -.66, 7.35), (4.2, .1, .3), bevel=0, studs=False)
M.box('threshold', 'dark', (0, 0, .07), (3.96, 1.1, .14), bevel=0, studs=False)
M.run()
