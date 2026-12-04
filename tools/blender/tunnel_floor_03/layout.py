"""Finished positions in metres relative to the local waterline."""

def layout(put):
    tiles = {(x, y) for y in range(-8, 6)
             for x in range((-10 if -6 <= y <= -2 else -8) + (y == -8),
                            (9 if -6 <= y <= 3 else 7) - (y == -8))}
    for x, y in sorted(tiles, key=lambda p: (p[1], p[0])):
        px, py = x + .5, y + .5
        if not (-6 <= x < 6 and -5 <= y < 4):
            put('paving_tile', (px, py, .10), 90*((x+2*y)%4), stage=1)
        edges = [(0, -1, 0), (1, 0, 90), (0, 1, 180), (-1, 0, -90)]
        for dx, dy, yaw in edges:
            if (x+dx, y+dy) in tiles:
                continue
            edge = (px + .19*dx, py + .19*dy)
            for course, z in enumerate((-.65, -1.38)):
                shift = (-.22 if (x+y)%2 else .16) if course else 0
                put('foundation_block',
                    (edge[0]+dy*shift, edge[1]-dx*shift, z),
                    yaw, stage=0, scale=(.85 if course == 0 else .69, .88, .96))
    for x in (-4, 0, 4):
        for y in (-3.5, -.5, 2.5):
            for stage, base in ((1, .10), (4, 5.20), (7, 10.30)):
                put('floor_panel', (x, y, base), stage=stage,
                    hide={'street'} if stage > 1 else set())
    for x in (-5, -2.5, 0, 2.5, 5):
        for y in (-3.5, 0, 3):
            for z in (-1.15, -.42):
                put('foundation_block', (x, y, z), stage=0, scale=(1.02, 1.0, 1.0))

    put('dock', (3.8, -9.25, .10), stage=1, label='MainDock')
    for z, stage, hide in ((.30, 2, {'street','home'}), (5.40, 5, {'street','home'})):
        upper = z > 1
        front = ['wall_door', 'wall_window', 'wall_window', 'wall_bay'] if upper else [
                 'wall_window', 'wall_door', 'wall_shop', 'wall_shop']
        for i, key in enumerate(front):
            x = -4.5 + 3*i
            put(key, (x, -4.78, z), stage=stage, hide=hide)
            put('wall_window' if i in (0,2) else 'wall_solid', (x, 3.78, z), 180, stage=stage)
        for i, y in enumerate((-3.50, -.5, 2.50)):
            west = ('wall_window', 'wall_window', 'wall_door') if upper else (
                   'wall_window', 'wall_solid', 'wall_window')
            east = ('wall_window', 'wall_window', 'wall_door') if upper else (
                   'wall_solid', 'wall_window', 'wall_solid')
            put(west[i], (-5.78, y, z), -90, stage=stage, hide=hide)
            put(east[i], (5.78, y, z), 90, stage=stage, hide={'street','home'})
        for x in (-6.0, 6.0):
            for y in (-5.0,4.0):
                put('column', (x,y,z), stage=stage, hide=hide if y < 0 else set())
        for x in (-4.5,-1.5,1.5,4.5):
            put('masonry_band', (x,-5.02,z+4.63), stage=stage, hide=hide)
    for x in (1.40, 4.67):
        put('awning', (x,-5.62,3.22), stage=3, hide={'street','home'})
    put('awning_teal', (-5.82,-5.45,8.43), stage=6, hide={'street','home'})
    put('roof_tile', (4.64,-5.33,9.13), stage=6, scale=(.89,.56,.77), hide={'street','home'})
    put('stair_landing', (-5.58,-5.76,5.20), stage=6, scale=(1.9,1.15,1), hide={'street','home'})
    put('rail', (-5.03,-6.69,5.40), stage=6, hide={'street','home'})
    put('rail', (-7.00,-5.86,5.40), 90, stage=6, scale=(.73,1,1), hide={'street','home'})

    for y,z,stage in [(-5.175,.30,3),(1.325,2.85,4)]:
        put('stair_flight', (-7.36,y,z), stage=stage, hide={'street','home'})
    put('stair_landing',(-7.36,-1.925,2.65),stage=4,hide={'street','home'})
    put('stair_landing',(-7.20,3.80,5.20),stage=6,scale=(1.08,1.60,1),hide={'street','home'})
    put('stair_landing',(-6.18,2.72,5.20),stage=6,scale=(.72,1.02,1),hide={'street','home'})
    put('rail',(-8.08,3.82,5.40),90,stage=6,scale=(1.25,1,1),hide={'street','home'})
    put('rail',(-7.14,5.13,5.40),stage=6,scale=(.91,1,1),hide={'street','home'})
    put('stair_landing',(6.74,3.07,5.20),stage=6,scale=(1.16,1.21,1),hide={'street','home'})
    put('stair_flight',(6.91,-.32,5.40),180,stage=6,hide={'street','home'})
    put('stair_landing',(7.78,-3.57,7.75),stage=6,scale=(2.10,1,1),hide={'street','home'})
    put('stair_flight',(8.66,-.32,7.95),stage=6,hide={'street','home'})
    put('stair_landing',(7.33,2.94,10.30),stage=7,scale=(2.55,1.02,1))
    put('rail',(7.33,3.76,10.50),stage=8,scale=(2.08,1,1))

    # The little rooftop room leaves the center and right terrace open.
    for datum, yaw, key in [((-4.45,-4.52,10.50),0,'upper_wall'),
                            ((-5.94,-3.02,10.50),-90,'quarter_wall'),
                            ((-4.45,-1.52,10.50),180,'quarter_wall'),
                            ((-2.96,-3.02,10.50),90,'upper_wall')]:
        put(key, datum, yaw, stage=8)
    put('roof_tile', (-4.45,-3.12,13.44),stage=9,scale=(1.13,1.44,1))
    for x in (-4.8,-2.4,0,2.4,4.8):
        put('parapet',(x,3.87,10.50),180,stage=8)
    for x in (-1.76,.64,3.04,5.14):
        put('parapet',(x,-4.89,10.50),stage=8,scale=(.75 if x>5 else 1,1,1))
    for y in (-.35,2.05):
        put('parapet',(-5.88,y,10.50),-90,stage=8)
    for y in (-3,-.60):
        put('rail',(5.88,y,10.50),90,stage=8,scale=(1.20,1,1))

    # Street-level shop with dining and a clear entrance aisle.
    for key, xyz, yaw in [
        ('counter',(2.45,-2.38,.30),0),('counter',(4.64,-3.60,.30),90),
        ('shelf',(3.53,3.15,.30),0),('shelf',(1.20,3.15,.30),0),
        ('shelf',(5.15,.96,.30),-90),('shelf',(-5.05,1.55,.30),90),
        ('kitchenette',(-3.35,3.23,.30),0),('table',(-2.47,.45,.30),0),
        ('chair',(-2.44,-.39,.30),180),('chair',(-2.42,1.30,.30),0),
        ('table',(-3.78,-2.68,.30),11),('chair',(-4.30,-3.42,.30),152),
        ('chair',(-3.48,-1.74,.30),-16),('table',(-8.52,-5.99,.30),0),
        ('chair',(-9.20,-5.40,.30),-48),('chair',(-8.14,-6.91,.30),178),
        ('umbrella',(-8.62,-5.85,.30),-9),('vending',(-2.67,-5.38,.30),-8),
        ('side_display',(1.72,-5.68,.30),-9),
    ]:
        put(key,xyz,yaw,stage=3,hide={'street','home'} if key=='umbrella' else set())

    # Upstairs bedroom, sitting area, and a screened bathroom.
    for key,xyz,yaw in [
        ('bed',(-3.52,1.65,5.40),0),('dresser',(-5.14,1.48,5.40),90),
        ('dresser',(-.96,3.27,5.40),0),('rug',(-2.38,-.76,5.40),0),
        ('table',(.94,-1.60,5.40),-5),('chair',(.35,-2.28,5.40),149),
        ('chair',(1.51,-.79,5.40),-22),('kitchenette',(.40,3.21,5.40),0),
        ('partition',(3.63,1.36,5.40),0),('partition',(2.06,2.63,5.40),90),
        ('vanity',(4.87,2.73,5.40),-90),('bath',(3.08,3.19,5.40),0),
        ('dresser',(4.49,-2.78,5.40),-90),
    ]:
        put(key,xyz,yaw,stage=6,hide={'street','home'} if key=='partition' and yaw==0 else {'street'})

    for key,xyz,yaw in [
        ('tank_stand',(4.21,1.87,10.50),0),('water_tank',(4.21,1.87,12.90),0),
        ('sail',(-.78,.24,10.50),-6),('laundry',(-.65,-3.55,10.50),4),
        ('table',(-.94,.45,10.50),10),('chair',(-1.74,.88,10.50),-52),
        ('chair',(-.22,-.14,10.50),131),('table',(3.82,-2.89,10.50),-4),
        ('chair',(3.71,-3.63,10.50),177),
    ]:
        put(key,xyz,yaw,stage=9,hide={'street','home'})

    for xyz,yaw in [((6.045,.30,7.63),90),((-6.05,-.86,2.02),-90),((.51,4.02,7.92),180)]:
        put('aircon',xyz,yaw,stage=8,hide={'street','home'})
    for xyz,yaw in [((-8.64,-3.91,.30),-8),((6.48,-6.35,.30),12),
                     ((-3.69,-5.43,5.40),2),((2.95,-4.34,10.50),2),
                     ((-4.82,2.82,10.50),90),((1.75,2.98,10.50),7),
                     ((3.45,3.17,10.50),-5),((4.81,-.34,10.50),90)]:
        put('planter',xyz,yaw,stage=9,hide={'street','home'} if xyz[2]>2 else set())
        put('potted_bloom',(xyz[0]-.24,xyz[1],xyz[2]+.44),yaw,stage=9,
            hide={'street','home'} if xyz[2]>2 else set())
    for i,(x,y,z) in enumerate([(6.77,-7.20,.30),(7.39,-6.60,.30),(-5.95,-7.02,.30),
                                 (-8.23,-6.94,.30),(5.93,-5.74,.30),(5.26,-5.65,.30),
                                 (5.46,-3.58,10.50),(.84,-4.15,10.50),(-4.45,3.21,10.50),
                                 (-4.83,-4.38,10.50),(2.68,-3.77,10.50)]):
        hidden={'street','home'} if z>2 else set()
        put('flowerpot',(x,y,z),i*17,stage=9,hide=hidden)
        put('potted_bloom',(x,y,z+.31),i*17,stage=9,scale=(.78,.78,.83),hide=hidden)
    for i,(x,y,z,yaw) in enumerate([(-5.77,-5.01,10.83,0),(-1.66,-5.08,10.69,0),
                                     (-.12,-5.12,10.63,0),(6.09,-4.75,10.63,63),
                                     (6.05,.11,10.63,90),(5.37,-5.12,5.46,0),
                                     (-5.99,-4.85,5.42,-45),(6,-6.94,.27,0),
                                     (-4.62,-8.06,.26,0),(-8.63,-5.93,.27,-47),
                                     (3.14,4.04,10.85,180),(-6.13,3.54,10.83,-90)]):
        put('vine',(x,y,z),yaw,stage=9,scale=(1+.16*(i%3),1,1+.19*(i%3)),
            hide={'street','home'} if z>2 else set())
