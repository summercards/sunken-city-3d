import math

from mathutils import Matrix, Vector

from forms import BLUE, DARK, GAP, GREEN, IRON, IVORY, RED, STEEL, STONE, WOOD
from structure import brickwork, door, railing, window


X0, X1 = -17.37, -11.51
Y0, Y1 = -4.78, 2.82
HOLE = (-15.60, -12.32, -1.49, 2.50)


def floor(model, key):
    roof = key == 'west_roof'
    a, b, c, d = HOLE
    chunks = [(X0, X1, Y0, c), (X0, X1, d, Y1),
              (X0, a, c+GAP, d-GAP), (b, X1, c+GAP, d-GAP)]
    for i, (x0,x1,y0,y1) in enumerate(chunks):
        model.within(f'concrete_{i}',x0,x1,y0,y1,0,.20,STONE,bevel=.045,one_axis=True,
                     kind='horizontal_cover')
        if not roof:
            continue
        nx, ny = max(1,math.ceil((x1-x0)/1.25)), max(1,math.ceil((y1-y0)/1.12))
        dx, dy = (x1-x0)/nx, (y1-y0)/ny
        for ix in range(nx):
            for iy in range(ny):
                x, y = x0+ix*dx, y0+iy*dy
                palette = STONE[ix%4:]+STONE[:ix%4]
                model.within(f'paver_{i}_{ix}_{iy}',x+.016,x+dx-.016,y+.017,y+dy-.017,.208,.263,
                             palette,bevel=.012,one_axis=True)
    if roof:
        for x0,x1,y0,y1 in [(X0,X1,Y0-.12,Y0+.13),(X0,X0+.22,Y0+.14,Y1),
                            (X0+.23,X1,Y1-.20,Y1)]:
            model.within(f'coping_{x0}_{y0}',x0,x1,y0,y1,.208,.39,IVORY,bevel=.070,one_axis=True)


def terrace(model):
    model.within('concrete_terrace',X0-.17,X1-.008,-9.23,Y0-GAP,0,.20,STONE,
                 kind='horizontal_cover',bevel=.045,one_axis=True)
    model.within('fascia_front',X0-.16,X1-.012,-9.24,-9.00,-.28,-.008,STONE,bevel=.054,one_axis=True)
    model.within('fascia_side',X0-.17,X0+.04,-8.99,Y0-GAP,-.28,-.008,STONE,bevel=.054,one_axis=True)
    for i in range(6):
        x = X0-.06 + i*.96
        model.within(f'deck_strip_{i}',x,x+.924,-8.94,Y0-.05,.208,.251,
                     STONE[i%3:]+STONE[:i%3],bevel=.015,one_axis=True)


def facade(model, key, *, trackside=False):
    upper = key == 'west_upper'
    plinth = key == 'west_plinth'
    color = STONE if plinth else (IVORY if upper else GREEN)
    accent = ('stone','lightgray','sand','plaster','silver') if plinth else color

    def wall_side(tag, center, angle, length, openings):
        before = set(model.collection.objects)
        def span(label,a,b,z0,z1):
            if b-a>.05 and z1-z0>.06:
                model.within(f'{tag}_{label}',a,b,-.17,.17,z0,z1,color,
                             bevel=.039,taper_axis=2,kind='shell')
        cursor = -length/2
        for i,(a,b,lo,hi,kind) in enumerate(openings):
            span(f'jamb_{i}',cursor,a-GAP,0,4.89)
            span(f'header_{i}',a+.005,b-.005,hi+GAP,4.89)
            span(f'spandrel_{i}',a+.005,b-.005,0,lo-GAP)
            mid = (a+b)/2
            if kind=='door':
                door(model,tag+f'_entry_{i}',mid,b-a,opened=True,color=BLUE)
            else:
                window(model,f'{tag}_window_{i}_',mid,b-a,lo,hi-lo,opened=kind=='open',
                       frame=DARK if upper else IVORY,panes=3 if upper else 4)
                model.box(f'{tag}_sill_{i}',(mid,-.175,lo-.072),(b-a+.18,.37,.115),IVORY,
                          bevel=.033,one_axis=True,kind='horizontal_cover')
                if plinth or not upper:
                    brickwork(model,f'{tag}_sill_brick_{i}',a+.10,b-.10,-.224,.07,
                              min(4,int(lo/.31)),accent)
            cursor=b+GAP
        span('last_jamb',cursor,length/2,0,4.89)
        model.box(tag+'_cornice',(0,-.198,4.74),(length,.47,.22),color,bevel=.070,one_axis=True,
                  kind='horizontal_cover')
        for s in (-1,1):
            for j in range(4):
                width=.33 if (j+s)%2 else .45
                model.box(f'{tag}_quoin_{s}_{j}',(s*(length/2-.32),-.233,.29+j*1.28),
                          (width,.122,.24),accent,bevel=.025,taper_axis=2)
        meshes = set(model.collection.objects)-before
        model.rotate(meshes,(0,0,0),(0,0,angle))
        for mesh in meshes:
            mesh.data.transform(Matrix.Translation(center))

    front = [(-2.33,-.53,0,3.10,'door'),(-.22,2.25,1.06,3.57,'grid')]
    if upper:
        front = [(-2.45,-.49,1.30,3.69,'open'),(-.20,2.47,1.40,3.80,'grid')]
    side = [(-2.87,-.40,1.34,3.52,'open'),(.10,2.75,1.37,3.68,'grid')]
    wall_side('front',((X0+X1)/2,Y0,0),0,5.36,front)
    wall_side('side',(X0,(Y0+Y1)/2,0),-90,7.10,side)
    rear = [(-1.30,1.3,1.40,3.70,'grid')]
    if trackside and key=='west_shop':
        rear = [(-2.43,-1.02,1.14,3.64,'grid'),(-.74,1.06,0,3.10,'door')]
    wall_side('back',((X0+X1)/2,Y1,0),180,5.36,rear)
    if trackside:
        wall_side('track',(X1-.18,(Y0+Y1)/2,0),90,7.10,
                  [(-2.70,-.56,1.38,3.70,'grid'),(.32,2.61,1.38,3.70,'grid')])
    if plinth:
        model.within('concrete_subdeck',X0-.14,X1-.008,Y0-.12,Y1+.07,-.20,0,STONE,
                     bevel=.045,one_axis=True)
        for i in range(3):
            x=X0+.43+i*2.52
            model.box(f'column_quay_{i}',(x,-8.80,2.365),(.50,.50,4.73),STONE,bevel=.095)
            model.box(f'column_shoe_{i}',(x,-8.80,.16),(.76,.77,.31),STEEL,bevel=.07)
        model.within('quay_beam',X0-.16,X1-.008,-9.03,-8.54,4.52,4.888,STONE,bevel=.083,one_axis=True)


GLYPHS = {
    'A': ('01110','11011','11011','11111','11011','11011','11011'),
    'H': ('11011','11011','11011','11111','11011','11011','11011'),
    'I': ('111','010','010','010','010','010','111'),
    'N': ('11011','11011','11111','11111','11111','11011','11011'),
    'W': ('1100011','1100011','1101011','1101011','1111111','1110111','1100011'),
    'T': ('11111','00100','00100','00100','00100','00100','00100'),
    'R': ('11110','11011','11011','11110','11100','11010','11001'),
    'M': ('10001','11011','11111','10101','10001','10001','10001'),
    '2': ('01110','11011','00011','00110','01100','11000','11111'),
    '0': ('01110','11011','11011','11011','11011','11011','01110'),
}


def lettering(model, word, z, size, y, color, *, x=0):
    width = sum(len(GLYPHS[c][0])+1 for c in word)-1
    left = x-width*size/2
    for col, char in enumerate(word):
        glyph = GLYPHS[char]
        for row, line in enumerate(glyph):
            start=0
            for run in line.split('0'):
                if run:
                    model.box(f'{word}_{z}_{col}_{row}_{start}',(left+(start+len(run)/2)*size,y,z+(3-row)*size),
                              (size*(len(run)-.025),.018,size*.97),color,bevel=0,one_axis=True)
                start+=len(run)+1
        left += (len(glyph[0])+1)*size


def sign(model,key):
    roof = key=='sign_roof'
    w,h,angle=(4.04,2.65,-8) if roof else (1.02,3.74,7)
    before=set(model.collection.objects)
    model.box('sign_chassis',(0,0,h/2+.19),(w,.176,h),IVORY if roof else BLUE,
              bevel=.072,rho=.024,kind='flat_attached',tilt=abs(angle))
    if roof:
        vermilion=('red_dark','red','coral','red_dark','red','coral')
        model.box('vermilion_print',(0,-.111,1.52),(3.74,.039,2.18),vermilion,
                  bevel=.018,kind='flat_attached',one_axis=True)
        lettering(model,'HAIWAN',1.99,.097,-.156,IVORY)
        lettering(model,'TRAM',1.13,.117,-.156,IVORY)
        for i in range(5):
            model.box(f'enamel_divider_{i}',((i-2)*.62,-.144,.72),(.43,.022,.044),
                      ('gold','ochre','honey'),bevel=.008,one_axis=True)
        for side in (-1,1):
            x=side*1.48
            model.box(f'tram_badge_{side}',(x,-.146,1.18),(.36,.025,.33),IVORY,bevel=.012)
            model.box(f'badge_window_{side}',(x,-.17,1.20),(.229,.02,.137),BLUE,bevel=.007)
    else:
        for x in (-.36,.36):
            model.box(f'enamel_border_{x}',(x,-.107,1.91),(.047,.025,3.24),IVORY,bevel=.009)
        lettering(model,'0',2.29,.121,-.125,IVORY)
        lettering(model,'2',1.25,.121,-.125,IVORY)
        model.round('station_roundel',(0,.083,h+.90),(0,-.20,h+.90),.705,.662,BLUE,n=12,bevel=.045)
        model.box('tram_pictogram',(0,-.223,h+.91),(.65,.027,.58),IVORY,bevel=.013)
        for side in (-1,1):
            model.box(f'tram_window_{side}',(side*.144,-.245,h+1.02),(.224,.02,.175),BLUE,bevel=.006)
            model.round(f'tram_wheel_{side}',(side*.16,-.240,h+.573),(side*.16,-.273,h+.573),
                        .074,.069,IVORY,n=10,bevel=.008)
    model.rotate(set(model.collection.objects)-before,(0,0,h/2),(0,angle,0))
    if roof:
        for obj in set(model.collection.objects)-before:
            obj.data.transform(Matrix.Translation((0,0,1.12)))
        for x in (-1.52,1.52):
            model.box(f'roof_sign_standard_{x}',(x,.16,1.01),(.16,.19,2.02),IRON,role='Metal')
    else:
        for z in (.58,3.25):
            model.box(f'wall_bracket_{z}',(.29,.435,z),(.15,.73,.11),IRON,role='Metal',bevel=.026)
