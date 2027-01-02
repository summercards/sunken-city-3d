"""Shared, metre-scale modules. Godot coordinates (Y up, front +Z)."""
from math import pi, sin, cos
from random import Random


def architecture(city):
    for key, label, w, d, levels, h in (
        ('flats','退台公寓',24,18,7,24),('office','商务楼',18,18,9,32),
        ('shop','社区店铺',16,12,2,9),('condo','海湾高层',22,16,12,43),
        ('block','错层街坊',24,20,4,15)):
        m=city.model(key,label)
        slab=(h-1.65)/levels
        flat=key in ('flats','condo','block')
        m.box((0,.25,0),(w,.5,d),'slate')
        for j in range(levels):
            y=.5+slab*j
            setback=(1.5 if j>=levels-2 and levels>3 and flat else 0)
            a,b=w-2*setback,d-2*setback
            m.box((0,y+slab*.5-.19,-.55),(a-.7,slab-.37,b-2.3),'glass' if j%4 else 'glass_dark')
            m.box((0,y+slab-.19,0),(a,.38,b),'ice' if flat else 'concrete')
            if flat and j:
                for sign in (-1,1):
                    x=sign*(a/2-4)
                    m.box((x,y+.46,b/2-.1),(7.6,.96,.12),'steel',solid=False)
                    m.box((x,y+.95,b/2-.1),(7.7,.1,.18),'cream',solid=False)
                    m.box((x,y+1.32,b/2-1.62),(.15,2.64,.18),'ice',solid=False)
                m.box((0,y+slab/2,b/2-1),(3.2,slab,.9),'concrete')
            elif key=='shop':
                m.box((0,y+slab*.74,b/2-.2),(a-.2,.48,1.1),'orange' if not j else 'blue')
            if j==0:
                m.box((0,1.86,d/2-.73),(4.3,2.72,1.27),'deep')
                m.box((0,3.04,d/2-.55),(5,.28,1.55),'white')
                for side in (-1,1):
                    m.box((.9*side,1.65,d/2-.066),(1.66,2.26,.084),'glass',solid=False)
                    m.box((.2*side,1.62,d/2+.017),(.074,.64,.12),'brass',solid=False)
                    m.box((2*side,1.69,d/2-.07),(.22,2.35,.14),'steel',solid=False)
                m.box((0,2.83,d/2-.005),(2.5,.13,.14),'lamp_glow',solid=False)
            # The mullions follow each setback. Recess the glass behind the blades.
            for side in (-1,1):
                z=(b/2-1.12)*side-.55
                for k in (-.435,-.225,0,.225,.435):
                    m.box((side*(a/2-.30),y+slab*.5,k*(b-2.3)-.55),
                          (.32,slab-.23,.21),'ice' if flat else 'steel',solid=False)
                for k in (-.42,-.28,-.14,.14,.28,.42):
                    m.box((k*a,y+slab*.5,z),(.18,slab-.22,.36),'steel',solid=False)
                if j:
                    m.box((0,y+.31,z),(a-.56,.46,.16),'deep' if flat else 'steel',solid=False)
            if flat and j:
                # Timber shades and a salt-stained fascia, staggered between balconies.
                x=(a/2-3.6)*(-1 if (j//2)%2 else 1)
                for i in range(5):
                    m.box((x-.96+.48*i,y+(slab-.38)/2,b/2-.81),(.16,slab-.34,.42),
                          'timber',rot=(0,23,0),solid=False)
                m.box((x,y+.52,b/2-.023),(2.37,.6,.06),'algae' if j%3 else 'aqua',solid=False)
            elif key=='office':
                for side in (-1,1):
                    for k in range(3):
                        m.box((side*(a/2-.10),y+slab-.66-k*.27,0),(.63,.115,b-.4),
                              'ice',rot=(0,0,-12*side),solid=False)
            elif key=='shop':
                for i in range(10):
                    m.box((-7.02+1.56*i,y+slab*.74,b/2-1.10),(1.55,.12,1.36),
                          'cream' if i%2 else ('orange' if not j else 'blue'),
                          rot=(14,0,0),solid=False)
        m.box((-2,h-.59,-1),(6,1.18,5),'concrete')
        for i in range(4):
            m.box((-2,h-.89+.22*i,1.53),(5.4,.12,.23),'slate',solid=False)
        for x in (2.4,4.6):
            m.box((x,h-.85,2),(1.9,.8,2),'steel')
            m.cyl((x,h-.4,2),.69,.13,'slate',n=12,solid=False)
            for i in range(5):
                m.box((x-.45+.225*i,h-.33,2),(.073,.062,1.08),'ice',solid=False)
    m=city.model('car','家用轿车')
    m.box((0,.64,0),(1.87,.72,4.58),'aqua')
    m.box((0,1.21,-.22),(1.76,.59,2.63),'deep')
    m.box((0,1.52,-.22),(1.77,.15,2.47),'ice')
    for side in (-1,1):
        m.box((side*.88,1.2,-.27),(.065,.6,.1),'steel',solid=False)
        for end in (-1,1):
            m.cyl((.91*side,.35,1.44*end),.35,.18,'black',(0,0,90),12)
            m.cyl((.99*side,.35,1.44*end),.19,.055,'concrete',(0,0,90),10,False)
            m.box((side*.65,.8,2.295*end),(.44,.19,.045),'red' if end<0 else 'white',solid=False)
    for side in (-1,1):
        m.box((side*1,1.14,.82),(.3,.14,.22),'aqua',solid=False)
        m.box((0,.51,2.30*side),(1.52,.14,.09),'steel',solid=False)
        m.box((0,.75,2.30*side),(.59,.2,.06),'sand',solid=False)
    m=city.model('lamp','街灯')
    m.cyl((0,2.8,0),.089,5.6,'steel',n=8)
    m.cyl((0,.35,0),.18,.7,'slate',n=10)
    m.beam((0,5.5,0),(0,5.93,1.4),.072,'concrete')
    m.box((0,5.93,1.56),(.43,.14,.85),'steel')
    m.box((0,5.84,1.56),(.35,.06,.75),'white',solid=False)
    m=city.model('street','双车道与路缘')
    m.box((0,.03,0),(12,.18,46),'asphalt')
    for side in (-1,1):
        m.box((side*5.53,.15,0),(.72,.19,46),'concrete')
        m.box((side*4.8,.135,0),(.13,.035,46),'white',solid=False)
    for z in range(-20,21,8):
        m.box((0,.14,z),(.14,.05,3.5),'yellow',solid=False)


def garden(city):
    r=Random(72)
    for key,sz in [('kelp',1),('meadow',.31)]:
        m=city.model(key,'波叶巨藻' if sz==1 else '海草丛')
        for i in range(18):
            a=r.random()*pi*2
            x,z=r.uniform(-1.6,1.6),r.uniform(-1.2,1.2)
            h=r.uniform(1.8,7.4)*sz
            width=.23*sz**.4
            verts,faces=[],[]
            for j in range(9):
                t=j/8
                q=width*(.08+sin(pi*t)**.65)
                for u,v in ((-q,0),(0,.034),(q,0),(0,-.034)):
                    f=i*.76+5*t
                    verts.append((x+u*cos(a)-v*sin(a)+h*t*(.32*sin(a)+.14*sin(f)),
                                  t*h-.08,z+u*sin(a)+v*cos(a)+h*t*.31*cos(a)))
                if j:
                    for b in range(4):
                        c,k=4*j+b,4*j+(b+1)%4
                        faces.append((c-4,k-4,k,c))
            faces.extend([(3,2,1,0),(32,33,34,35)])
            m.mesh(verts,faces,r.choice(['green','green','mint','aqua']),False)
    m=city.model('garden','层盘珊瑚与鹿角珊瑚')
    for i in range(12):
        x,z=r.uniform(-2,2),r.uniform(-1.4,1.4)
        h=r.uniform(.25,1.12)
        m.cyl((x,h/2-.09,z),r.uniform(.33,.95),h,'slate',n=7,solid=False)
        for j in range(3):
            m.cyl((x+j*.16,h+j*.23,z),.73-.13*j,.23,['red','orange','pink'][j],(0,i*20,9),9,False)
    for i in range(5):
        x,z=r.uniform(-2,2),r.uniform(-1.4,1.4)
        for j in (-1,0,1):
            stem=(x+.52*j,1.84+r.random(),z+j*.23)
            m.beam((x,0,z),stem,.12,'pink',6,False)
            for sign in [1,-1]:
                m.beam(stem,(stem[0]+sign*.28,stem[1]+.49,stem[2]),.087,'yellow',6,False)


def surround(city):
    """Continue the authored street ends. All outer modules use the sand datum."""
    zone=city.zone
    r=Random(346+ord(zone[0]))
    # Each run starts at its first kerb and advances by full 46 m blocks.
    # End streets against the side of their collector, not over a coplanar crossing.
    # The N1 freight yard sits high above its old service streets.
    east, south = {
        'w1': ([(-223,29,3),(85,29,3),(-223,-183,8),(-158,229,8)],
               [(-229,-224,9),(229,-153,6),(-36,-177,2),(28,-131,1),(-36,85,3),(28,85,2)]),
        's1': ([(-177,-48,2),(-177,26,2),(85,-48,3),(85,26,3),
                (-177,-183,8),(-177,229,8)],
               [(-183,-221,10),(229,-147,8),(-57,-177,2),(0,-177,2),(48,-177,2),
                (-57,85,1),(0,85,3),(48,85,1)]),
        'e1': ([(-176,-60,2),(-176,60,2),(84,-60,3),(84,60,3),
                (-159,-182,6),(-176,228,7),(-176,-135,2),(84,163,3)],
               [(-182,-218,10),(228,-166,8),(0,-176,2),(0,84,3)]),
        'n1': ([(-176,-90,9),(-176,106,4),(105,121,3),(-176,-211,6),(-176,211,2)],
               [(-182,-238,11),(99,-84,5),(-59,112,3),(249,-84,7),(-38,-205,2)]),
    }[zone]

    roads=[]
    parcels=[(0,0,87,87)]   # reserve entire authored centre
    shade=[]
    def free(x,z,hx,hz,gap=1.6):
        return (abs(x)+hx<300 and abs(z)+hz<300 and
                all(abs(x-a)>=hx+w+gap or abs(z-b)>=hz+d+gap for a,b,w,d in parcels))
    for runs,dx,dz in [(east,1,0),(south,0,1)]:
        for x0,z0,n in runs:
            for i in range(n):
                x,z=x0+dx*(23+46*i),z0+dz*(23+46*i)
                half_x,half_z=6+17*dx,6+17*dz
                assert all(abs(a-x)>=w+half_x or abs(b-z)>=d+half_z for a,b,w,d in parcels[1:])
                parcels.append((x,z,half_x,half_z))
                city.put('street',(x,0,z),(0,90*dx,0))
                roads.append((x,z,dx,dz))
                if i==0 or i==n-1:
                    shade.extend((x+11*side*dz,z+11*side*dx) for side in (-1,1))
    for x,z,dx,dz in roads:
        side=r.choice((-1,1))
        angle=90*dx
        if r.random()<.68:
            vehicle='car'
            if zone=='s1' and r.random()<.32: vehicle='s1_bus'
            if zone=='n1' and r.random()<.52: vehicle='n1_truck'
            u=r.randint(-12,12)
            city.put(vehicle,(x+u*dx+side*2.45*dz,.12,z+u*dz-side*2.45*dx),
                     (0,angle+180*(side<0)+r.randint(-3,3),0))
        for j in range(1+(r.random()<.29)):
            u=-12+24*j
            side=-side
            city.put('lamp',(x+u*dx+side*5.53*dz,.245,z+u*dz-side*5.53*dx),
                     (0,angle-90*side,0))

    # Include projecting bay windows, the jib and loading aprons in the reservation.
    # In XYZ Euler order the last rotation tips a tower along world X.
    dims={'flats':(24,19,24),'office':(18,19,32),'condo':(22,17,43),'shop':(16,13,9),
          'block':(24,21,15),'w1_bays':(31,20,36),'w1_court':(26,36,6),
          's1_corner':(21,20,29),'s1_books':(23,17,12),'s1_stop':(8,3.2,4),
          'e1_lab':(25,28,27),'e1_parking':(33,51,16),'n1_hangar':(37,25,14),
          'n1_crane':(68,21,37),'n1_box':(12.1,2.8,3),'n1_coral_box':(12.1,2.8,3)}
    def site(key,x,z,yaw=0,tip=0):
        w,d,h=dims[key]
        a,t=yaw*pi/180,tip*pi/180
        hx=(w*abs(cos(a))+d*abs(sin(a)))*.5
        hz=(d*abs(cos(a))+w*abs(sin(a)))*.5
        shift=-sin(t)*h*.5
        if not free(x+shift,z,hx+abs(shift),hz):
            return False
        parcels.append((x+shift,z,hx+abs(shift),hz))
        base=-hx*abs(sin(t))-.64 if tip else 0
        city.put(key,(x,base,z),(0,yaw,tip))
        return True

    # Anchor larger civic lots before subdividing the remaining frontages.
    anchors={
        'w1':[('w1_court',-138,-46,10),('w1_bays',-124,-101,20),
              ('w1_bays',-164,-89,20),('w1_bays',131,-138,-35),('w1_court',161,104,-19)],
        's1':[('s1_books',-127,-66,0),('s1_corner',-157,-26,90),
              ('s1_corner',202,48,-90),('s1_books',131,45,180),
              ('s1_stop',104,36,180),('s1_stop',-105,-58,0),('s1_stop',-10,158,90)],
        'e1':[('e1_lab',-141,-90,0),('e1_lab',-106,-90,0),('e1_parking',144,7,90),
              ('e1_lab',30,144,-90),('e1_lab',30,110,-90),('e1_lab',129,-121,-25)],
        'n1':[('n1_crane',-114,-161,0),('n1_crane',152,40,180),
              ('n1_hangar',-130,-111,0),('n1_hangar',-150,82,0),
              ('n1_hangar',-108,82,0),('n1_hangar',145,98,0),('n1_hangar',187,98,0)]
    }
    for anchor in anchors[zone]:
        if not site(*anchor): raise ValueError(anchor)
    if zone=='n1':
        for x,z in ((-117,-138),(142,63),(192,63),(-123,137)):
            for i in range(2):
                for j in range(3):
                    key='n1_coral_box' if r.random()<.38 else 'n1_box'
                    if site(key,x+15*i,z+5*j) and r.random()<.45:
                        city.put('n1_box',(x+15*i,2.9,z+5*j))

    # Apartment promenades, a dense transfer district, research campuses, port sheds.
    mix={
        'w1':['flats','flats','condo','block','condo','shop'],
        's1':['office','block','flats','shop','office','shop'],
        'e1':['office','office','block','condo','office','shop'],
        'n1':['block','shop','flats','block','office','block'],
    }[zone]
    r.shuffle(roads)
    for x,z,dx,dz in roads:
        for side in (-1,1):
            if r.random()<(.31 if zone=='s1' else .46):
                continue
            if zone=='n1' and abs(x-24)<56:  # open ferry channel
                continue
            for u in (-12,12):
                key=r.choice(mix)
                distance=side*r.uniform(19.5,25)
                yaw=(180 if side>0 else 0) if dx else -90*side
                if z>86 and x>86 and x+z<275: key='shop'
                site(key,x+dx*u+dz*distance,z+dz*u+dx*distance,yaw)
    # Staggered fans across the ends of the streets. Keep open breaks between
    # groups and bury the uphill edge of the leaning buildings.
    clusters={
        'w1':[(-171,145,25),(-180,-243,-15),(172,-204,-39),(193,184,-34),(-61,261,12),
              (117,-49,21),(-267,32,70),(-115,77,9),(73,147,-24)],
        's1':[(-109,121,12),(161,-115,-13),(-241,7,-8),(83,174,-23),(-194,-249,15),
              (73,-240,-18),(171,252,4),(-235,187,14),(173,-240,-15)],
        'e1':[(130,-216,15),(-226,146,22),(176,106,28),(94,-126,-18),(-89,175,-23),
              (-217,-149,18),(-59,-241,26),(154,224,-25),(-133,8,29)],
        'n1':[(-227,-131,19),(-219,158,5),(174,-160,4),(-144,254,-11),(171,215,15),
              (38,-230,25),(73,269,3),(-250,-243,-14),(212,-10,-27)]
    }
    for x,z,yaw in clusters[zone]:
        a=yaw*pi/180
        for u,v in [(0,0),(32,0),(-32,0),(0,33),(32,33),(-32,33),(0,-34),(-32,-34)]:
            cx,cz=x+u*cos(a)+v*sin(a),z+v*cos(a)-u*sin(a)
            remote=max(abs(cx),abs(cz))>201
            key=r.choice(mix) if u or v else 'condo'
            if remote and not u and not v:
                site(key,cx,cz,yaw,r.choice((-1,1))*r.randint(16,25))
            elif r.random()>.21:
                site(key,cx,cz,yaw+180*(v>0))

    # Kelp crowns over a screen of shorter fronds, meadows and patches of coral.
    # Roots sit 8–9 cm below the sand; avoid the travel lanes and building walls.
    def grove(x,z,count,angle,corner=False):
        a=angle*pi/180
        for j in range(count):
            u,v=r.gauss(0,3 if corner else 8),r.gauss(0,2.1 if corner else 4.5)
            px,pz=x+u*cos(a)+v*sin(a),z+v*cos(a)-u*sin(a)
            key='kelp' if j<3 or (abs(u)<5 and j%3==0) else ('garden' if j%4==1 else 'meadow')
            if free(px,pz,2.5,2.5,.15):
                city.put(key,(px,0,pz),(0,r.randrange(360),0))
    for x,z in shade:
        grove(x,z,7,r.randrange(180),True)
    for _ in range(44):
        for attempt in range(16):
            x,z=r.uniform(-289,289),r.uniform(-289,289)
            if free(x,z,4,4):
                grove(x,z,r.randint(6,13),r.randrange(180))
                break

    # Keep central vegetation near plaza edges, off the actual approach and sightlines.
    edges={
        'w1':[(-64,11),(-70,76),(3,53),(14,64),(55,12),(38,65),(-22,-25),(-58,-73)],
        's1':[(-51,-9),(14,9),(14,44),(70,49),(-49,51),(31,78),(-44,-60),(56,-63)],
        'e1':[(-71,14),(-57,47),(-20,44),(26,36),(39,47),(76,3),(-51,-22),(43,-52)],
        'n1':[(28,24),(43,44),(72,50),(26,71),(10,67),(78,74),(29,-49),(28,-32)]
    }[zone]
    for x,z in edges:
        for j in range(14):
            dx,dz=r.uniform(-3.8,3.8),r.uniform(-3.1,3.1)
            key='kelp' if j<4 else ('garden' if j%4==0 else 'meadow')
            city.put(key,(x+dx,0,z+dz),(0,r.randrange(360),0))
    for key,(x,y,z),(_,yaw,tip) in city.instances.copy():
        if key in ('flats','office','condo','block','shop') and not tip and r.random()<.42:
            a=yaw*pi/180
            # Slab sits 1.15 m below the mechanical roof line.
            city.put('garden',(x+4.4*cos(a)-2.8*sin(a),y+dims[key][2]-1.15,
                               z-4.4*sin(a)-2.8*cos(a)),(0,yaw,0))
