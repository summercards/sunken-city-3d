from mathutils import Euler

from forms import AQUA, DARK, IVORY, RED, STONE, WOOD


def build(model, key):
    box = model.box
    if key == 'partition':
        for idx, x in enumerate((-1.15, 1.15)):
            box(f'partition_jamb_{idx}', (x,0,1.549), (.68,.17,3.098), IVORY, bevel=.042)
        box('partition_header', (0,0,3.515), (2.98,.17,.80), IVORY, bevel=.038)
        for idx, x in enumerate((-.78,.78)):
            box(f'door_jamb_{idx}', (x,-.02,1.55), (.11,.20,3.10), WOOD, bevel=.027)
        box('door_top_jamb',(0,-.02,3.13),(1.66,.20,.092),WOOD,bevel=.025)
    elif key in ('parapet','masonry_band'):
        if key == 'parapet':
            length, height, depth = 2.39, .90, .32
        else:
            length, height, depth = 2.984, .32, .29
        rows = 2 if key == 'parapet' else 1
        pitch = (height-.13)/rows
        for j in range(rows):
            edges = (-length/2, -.47, .37, length/2) if j else (-length/2,-.72, .12, .76,length/2)
            for i,(a,b) in enumerate(zip(edges,edges[1:])):
                color = (STONE, IVORY, IVORY)[(i+2*j)%3]
                box(f'cut_stone_{j}_{i}',((a+b)/2, .012*((i+j)%2),pitch*(j+.5)),
                    (b-a-.009, depth, pitch-.009),color, bevel=min(.08,pitch*.37))
                model.relief += 1
        box('coping',(0,-.024,height-.061),(length,depth+.125,.122), IVORY,
            bevel=.047,rho=-.024,kind='horizontal_cover')
    elif key == 'quarter_wall':
        box('plaster_masonry',(0,0,1.55),(2.98,.30,3.10),IVORY,bevel=.053,taper_axis=2)
        for col in (-1,1):
            for j,z in enumerate((.22,.53,.84,1.15)):
                box(f'quoin_{col}_{j}',(col*(1.12+.10*(j%2)),-.205,z),
                    (.44-.12*(j%2),.095,.22),STONE,bevel=.033)
                model.relief += 1
    else:
        box('menu_plate',(0,-.10,.80),(.63,.063,.93),DARK,rho=.04,bevel=.023,
            tilt=8,kind='flat_attached',rotation=Euler((.139626,0,0)).to_matrix())
        box('menu_foot',(0,.0,.08),(.64,.47,.16),WOOD,bevel=.032)
        for i,w in enumerate((.38,.29,.34,.24,.32)):
            box(f'menu_decoration_{i}',(-.03,-.141,1.07-i*.135),(w,.018,.035),
                (IVORY,AQUA,RED)[i%3],bevel=.008)
