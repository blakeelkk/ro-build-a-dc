# BRIEF
# idea      : warehouse building detail: a steel roof truss spanning one 12-stud tile, hung under a flat roof
# finish    : clean prop | game_height 2.6 (12 long along Y, 0.6 wide) | dominant feature: the zigzag web
# masses    : top chord, shorter bottom chord, 6 diagonals, 2 end posts, yellow gusset plates at the ends
# palette   : steel, darker steel web, safety yellow
import facet_kit as F

M = F.Model(__file__, 'Building_truss_industrial', game_height=2.6, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(steel='5b7184', web='465a6b', hazard='e3a512'))
L, H = 12, 2.6
M.box('top chord', 'steel', (0, 0, H - .25), (.6, L, .5), bevel=.04)
M.box('bottom chord', 'steel', (0, 0, .25), (.6, L - 1.4, .5), bevel=.04)
for y in (-(L - 1) / 2 + .2, (L - 1) / 2 - .2):
    M.box('post %g' % y, 'web', (0, y, H / 2), (.45, .4, H - .4), bevel=0, studs=False)
xs = [-(L - 1) / 2 + .2 + i * (L - 1.4) / 6 for i in range(7)]
for i in range(6):
    lo, hi = (xs[i], .45), (xs[i + 1], H - .45)
    a, b = (lo, hi) if i % 2 == 0 else ((xs[i], H - .45), (xs[i + 1], .45))
    M.path('web %d' % i, 'web', [(0, a[0], a[1]), (0, b[0], b[1])], [.35, .35], studs=False, bevel=0)
for y in (-(L - 1) / 2 + .2, (L - 1) / 2 - .2):
    M.box('gusset %g' % y, 'hazard', (0, y, H - .7), (.66, .9, .5), bevel=0, studs=False)
M.run()
