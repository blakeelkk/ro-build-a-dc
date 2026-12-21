# BRIEF
# idea      : warehouse building detail: a multi-pane factory window band for one 12-stud wall tile (frame only;
#             BuildingService puts a glass pane behind it, since one exported mesh can't be partly see-through)
# finish    : clean prop (no outline, static) | game_height 8 (12 wide, 8 tall, 0.6 deep) | dominant feature: the steel grid
# masses    : 2 rails, 2 stiles, 3 mullions, 2 transoms, a concrete sill sticking out in front
# palette   : steel blue-grey, darker steel for the grid, pale concrete sill
import facet_kit as F

M = F.Model(__file__, 'Building_window_band', game_height=8, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(steel='5b7184', grid='465a6b', sill='cdc7bb'))
W, H, D = 12, 8, .6
M.box('rail bottom', 'steel', (0, 0, .5), (W, D, .6), bevel=.05)
M.box('rail top', 'steel', (0, 0, H - .3), (W, D, .6), bevel=.05)
for x in (-W / 2 + .3, W / 2 - .3):
    M.box('stile %g' % x, 'steel', (x, 0, H / 2 + .1), (.6, D, H - .2), bevel=.05)
for x in (-3, 0, 3):
    M.box('mullion %g' % x, 'grid', (x, .02, H / 2 + .1), (.3, D - .1, H - 1), bevel=0, studs=False)
for z in (2.9, 5.3):
    M.box('transom %g' % z, 'grid', (0, .02, z), (W - .8, D - .1, .3), bevel=0, studs=False)
M.box('sill', 'sill', (0, -.25, .1), (W, D + .6, .2), taper=(1, .8), bevel=.04)
M.run()
