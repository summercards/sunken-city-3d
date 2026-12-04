from forms import DARK, GREEN, IRON, IVORY, STEEL, STONE, WOOD


WATER = 5.59
STREET = 5.89
TRACK_BASE = 5.069
STONE_BASE = ('steel', 'gray', 'slate', 'steel', 'silver', 'gray')
STONE_BANDS = (
    ('stone','lightgray','gray','silver','stone','gray'),
    ('gray','silver','slate','gray','lightgray','steel'),
    ('stone','sand','gray','stone','lightgray','stone'),
)


def foundation(model, wearing_course):
    height = 5.69 if wearing_course else 5.06
    model.box('foundation_core',(0,0,height/2),(6.0,6.0,height),STONE_BASE,
              bevel=.105,rho=.017,kind='shell')
    palette = STONE_BANDS
    for side in range(4):
        for row,z in enumerate((.52, 1.21, 1.90, 2.59, 3.28, height-.66)):
            depth = .055 if row < 5 else .095
            side_offset = 3.014 - .008*z
            for j in range(6):
                lo = max(-2.97, -2.96+j*1.02 - (.47 if row%2 else 0))
                hi = min(2.97, -2.96+(j+1)*1.02 - (.47 if row%2 else 0)-.016)
                if hi-lo < .19:
                    continue
                u=(lo+hi)/2
                center=((-side_offset,u,z),(side_offset,u,z),(u,-side_offset,z),(u,side_offset,z))[side]
                size=(depth,hi-lo,.46) if side<2 else (hi-lo,depth,.46)
                model.box(f'ashlar_{side}_{row}_{j}',center,size,palette[(j*7+row+side)%3],bevel=.021,
                          taper_axis=2,kind='shell')
                model.relief+=1
    if wearing_course:
        model.box('waterline_course',(0,0,height-.073),(6.03,6.03,.146),STONE,bevel=.042,one_axis=True)


def street_deck(model):
    model.box('walking_slab',(0,0,.10),(6.0,6.0,.20),IVORY,bevel=.044,one_axis=True,
              kind='horizontal_cover')
    # Face tone changes convey pavement courses without introducing a raised lip.
    for x in (-2.60,2.60):
        model.box(f'edge_course_{x}',(x,0,.022),(.32,5.95,.044),STONE,bevel=.016,
                  one_axis=True,kind='horizontal_cover')


def street_rail(model):
    model.box('concrete_underdeck',(0,0,.10),(6.50,5.99,.20),STONE,bevel=.045,one_axis=True)
    model.box('track_ballast',(0,0,.255),(3.50,5.98,.10),IRON,bevel=.035,one_axis=True)
    for j in range(9):
        model.box(f'rail_tie_{j}',(0,-2.68+j*.67,.370),(3.34,.26,.142),DARK,bevel=.036,one_axis=True)
    for side in (-1,1):
        model.box(f'rail_flange_{side}',(side*1.03,0,.465),(.247,5.982,.054),STEEL,role='Metal',bevel=.012,one_axis=True)
        model.box(f'rail_head_{side}',(side*1.03,0,.529),(.112,5.982,.059),IRON,role='Metal',bevel=.015,one_axis=True)
        top=STREET-TRACK_BASE
        model.box(f'walkway_{side}',(side*2.51,0,top-.1),(1.50,5.995,.2),IVORY,bevel=.043,one_axis=True)
        model.box(f'walkway_base_{side}',(side*2.51,0,.40),(1.41,5.96,.598),STONE,bevel=.065,one_axis=True)


def crossing(model):
    model.box('crossing_deck',(0,0,.10),(3.68,1.90,.20),STONE,bevel=.035,one_axis=True,
              kind='horizontal_cover')
    for i in range(7):
        x=(i-3)*.51
        model.box(f'crossing_plank_{i}',(x,0,.213),(.493,1.84,.026),
                  WOOD[i%3:]+WOOD[:i%3],bevel=.008,one_axis=True,kind='horizontal_cover')


MODELS = {
    'bank_foundation': lambda m: foundation(m, True),
    'rail_foundation': lambda m: foundation(m, False),
    'street_deck': street_deck,
    'rail_crossing': crossing,
    'viaduct': street_rail,
}
