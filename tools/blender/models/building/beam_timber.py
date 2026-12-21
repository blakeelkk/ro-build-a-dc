# BRIEF
# idea      : warehouse building detail: a timber roof beam spanning one 12-stud tile, with iron straps, hung under a flat roof
# finish    : clean prop | game_height 1.4 (12 long along Y, 0.9 wide) | dominant feature: the long beam with dark straps
# masses    : the beam, two corbel blocks at the ends, three iron straps
# palette   : timber, darker timber, iron
import facet_kit as F

M = F.Model(__file__, 'Building_beam_timber', game_height=1.43, pitch=.5, outline=0, bg='dfe6ec',
            palette=dict(timber='b47c44', dark='8e5d30', iron='3b4048'))
L, H = 12, 1.4
M.box('beam', 'timber', (0, 0, H / 2 + .1), (.9, L, H - .2), taper=(1, 1), bevel=.06)
for y in (-L / 2 + .8, L / 2 - .8):
    M.box('corbel %g' % y, 'dark', (0, y, .45), (1.0, 1.2, .9), taper=(1, 1.3), bevel=.05)
for y in (-3, 0, 3):
    M.box('strap %g' % y, 'iron', (0, y, H / 2 + .1), (.96, .3, H - .14), bevel=0, studs=False)
M.run()
