# BRIEF
# idea      : warehouse building detail: a concrete cap with a steel bearing plate for a 1.5-stud concrete pillar
# finish    : clean prop | game_height 0.8 | dominant feature: the steel plate on the concrete block
# masses    : concrete block, steel plate, 4 bolt heads
# palette   : pale concrete, steel, safety yellow bolts
import facet_kit as F

M = F.Model(__file__, 'Building_pillar_cap_industrial', game_height=.85, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(concrete='cfc9bd', steel='5b7184', hazard='e3a512'))
M.box('block', 'concrete', (0, 0, .3), (2.0, 2.0, .6), taper=.92, bevel=.05)
M.box('plate', 'steel', (0, 0, .69), (1.6, 1.6, .2), bevel=.03, studs=False)
for x in (-.55, .55):
    for y in (-.55, .55):
        M.box('bolt %g %g' % (x, y), 'hazard', (x, y, .79), (.22, .22, .12), bevel=0, studs=False)
M.run()
