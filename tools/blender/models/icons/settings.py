# BRIEF
# idea      : game UI icon: a cog wheel
# finish    : outlined toy (style guide section 5) | game_height 4 | dominant feature: the gear's teeth
# masses    : gear, hub
# palette   : steel grey, dark hub
import math
import facet_kit as F

M = F.Model(__file__, 'Icon_settings', game_height=4, pitch=.5, outline=.06, bg='1e2235',
            palette=dict(gear='9aa6bd', hub='3b4560'))

G = []
for i in range(16):
    a = math.radians(i * 22.5)
    r = 2.0 if i % 2 == 0 else 1.55
    for da in (-7, 7):
        G.append((r * math.cos(a + math.radians(da)), 2.0 + r * math.sin(a + math.radians(da))))
M.plate('gear', 'gear', G, thick=.7)
with M.at((0, -.4, 2.0), rot=(90, 0, 0)):
    M.lathe('hub', 'hub', [(0, -.1), (.7, -.1), (.7, .25), (0, .25)], 8, studs=False)
M.run()
