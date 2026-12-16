"""Build the shared 8 by 8 trim sheet in sRGB and matching +Y tangent normals."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import numpy as np, random, math
rng=random.Random(214)
rand=np.random.default_rng(95)
dest=Path('godot/assets/models/tideward')
C=['f6ebce','39413e','d9b775','ae6046','699c8e','c69077','97ada9','849874','c78957','775243','c29a71','a6a69a','293f41','e6d8bb','64867d','a96d54']
C=['#'+c for c in C]
names=['海湾咖啡','旧书屋','海角旅社','海鸥影院','码头鱼铺','唱片室']
desc=['COFFEE HOUSE','BOOK SHOP','GUEST HOUSE','PICTURES','FISH MARKET','RECORDS']
ac=[8,5,4,3,7,6]
def title(d,s,x,y,w,h,fg,bg):
    f=ImageFont.truetype('godot/assets/fonts/NotoSansSC-Regular.otf',130)
    r=Image.new('RGBA',(2400,240))
    ImageDraw.Draw(r).text((12,0),s,font=f,fill=fg,stroke_width=2,stroke_fill=fg)
    r=r.crop(r.getbbox()).resize((w,h),Image.Resampling.LANCZOS)
    im.paste(r,(x,y),r)
atlas=Image.new('RGB',(4096,4096))
normal=atlas.copy()
yy,xx=np.mgrid[0:512,0:512]
edge=np.minimum.reduce([xx,yy,511-xx,511-yy])
def noise(w,h):
    return (np.array(Image.fromarray(rand.random((w,h)).astype('f')).resize((512,512),Image.Resampling.BICUBIC))-.5)
for t in range(64):
    k=t%6
    ink=C[1]; milk=C[0]
    im=Image.new('RGB',(512,512),C[t%16])
    d=ImageDraw.Draw(im)
    if t in [9,10,13,14,15,22,23,30,31,60,61,62,63]:
        base={22:0,23:1,30:8,31:6,60:4,61:5,62:7,63:3}.get(t,t)
        d.rectangle((0,0,512,512),fill="#a9967c")
        w,h=(256,42) if t in (9,10) else (128,52) if t in (14,15) else (128,128)
        for y in range(0,512,h):
            for x in range(-w if w==85 else -w+rng.randrange(0,w//8)*8,512,w):
                a=tuple(int(C[base][j:j+2],16) for j in (1,3,5))
                b=tuple(max(0,min(255,m+rng.randint(-17,12))) for m in a)
                d.rounded_rectangle((x,y,x+w-3,y+h-3),5,b)
                d.line((x+4,y+2,x+w-6,y+2),milk,1)
                if t in (9,10):
                    for j in range(6):
                        u=rng.randrange(x,x+w);v=rng.randrange(y,y+h)
                        d.line((u,v,min(x+w,u+rng.randrange(16,90)),v),C[t],2)
    if 16<=t<22:
        k=t-16
        d.rectangle((0,0,512,512),fill=C[9])
        d.rounded_rectangle((16,16,496,496),26,C[14] if k%2 else C[9],outline=C[2],width=6)
        title(d,names[k],52,74,408,230,milk,ink)
        title(d,desc[k],110,354,292,69,C[2],ink)
    if 32<=t<=37 or 44<=t<=49:
        # Faded framed harbour prints. Each has a different horizon and sail plan.
        d.rectangle((0,0,512,512),fill=C[9])
        d.rectangle((18,18,494,494),fill=milk)
        d.rectangle((43,43,469,469),fill=C[6])
        d.ellipse((95+k*35,81,199+k*35,185),C[2])
        d.polygon([(43,245),(137,153),(184,179),(259,127),(417,242),(469,178),(469,305),(43,305)],C[7])
        d.rectangle((43,265,469,469),fill=C[14])
        for j in range(31):
            x=rng.randrange(53,409);y=rng.randrange(270,459)
            d.line((x,y,x+rng.randrange(9,54),y),C[6],3)
        x=218+k*16
        d.polygon([(x-121,338),(x+126,338),(x+78,380),(x-80,380)],C[9])
        d.polygon([(x,122),(x,327),(x-107,327)],milk)
        d.polygon([(x+9,164),(x+9,327),(x+106,327)],C[5])
        for j in range(3):
            u=305+j*40;v=92+24*(j%2)
            d.line([(u-14,v),(u,v+8),(u+14,v-4)],ink,4)
    if 24<=t<=29:
        d.rectangle((0,0,512,512),ink)
        for i in range(3):
            x=12+165*i
            d.rectangle((x,17,x+157,490),C[11])
            q=rng.choice(['#3a514d','#465657','#405453','#344d49','#51685d'])
            d.rectangle((x+6,26,x+151,480),q)
            d.polygon([(x+7,415),(x+148,195),(x+148,244),(x+7,462)],'#607d78')
            d.rectangle((x+6,26,x+151,90),ink)
            if (t+i)%4==1:
                for y in range(48,rng.randrange(155,420),16):
                    d.rectangle((x+6,y,x+151,y+11),C[[10,0,6,13,4,11][t-24]])
            elif i==t%3:
                d.polygon([(x+7,355),(x+64,388),(x+51,332),(x+104,375),(x+115,285),(x+149,288),(x+149,480),(x+7,480)],ink)
            d.rectangle((x,145,x+155,155),C[11])
    if 38<=t<=43:
        d.rectangle((0,0,512,512),C[ac[t-38]])
        for x in range(0,512,112):d.rectangle((x,0,x+48,512),milk)
    if 50<=t<56:
        d.rectangle((0,0,512,512),C[14 if t%2 else 9])
        for j in [20,36,470,486]:
            d.line((j,0,j,512),C[10],4)
    if t in (22,30,31,60,61,62,63):
        d.rectangle((0,0,512,512),{22:'#e5d9be',30:'#caa885',31:'#c3c8b9',60:'#a2b6a4',61:'#c6ac95',62:'#c6c0a9',63:'#d7c4a6'}[t])
        for j in range(14):
            x=rng.randrange(500)
            d.line((x,0,x+1,rng.randrange(20,88)),'#b0a38b',2)
    if 56<=t<=59:
        d.rectangle((0,0,512,512),ink)
        for i in range(15,490,23):
            d.rectangle((23,i,490,i+13),C[11])
            d.rectangle((23,i,490,i+4),milk)
    # Only the three coral trims keep chroma. Everything manufactured belongs
    # to a single weathered limestone / driftwood value scale.
    if t in (57,58,59):
        d.rectangle((0,0,512,512), ['#ff5539','#ffad48','#fb5681'][t-57])
    else:
        gray=np.asarray(im.convert('L'),dtype=float)
        neutral=gray[:,:,None]*np.array([1.02,1.,.961])
        im=Image.fromarray(np.clip(.035*np.array(im)+.965*neutral,0,255).astype('uint8'))
    if t in (22,30,31,60,61,62,63):
        # Glazed pale blue cement. Keep broad value changes below one stop.
        tint=[(151,177,193),(158,180,193),(164,187,200),(146,172,190)][t%4]
        im=Image.new('RGB',(512,512),tint)
    if 24<=t<=29:
        # Old window units have a single broad reflection and two slim mullions.
        arr=np.zeros((512,512,3))
        arr[:]=[123,151,169]
        arr+=((yy-265)*-.033 + 6*np.sin((xx+yy*.68)*.013))[:,:,None]
        arr[(xx+.68*yy>420)&(xx+.68*yy<487)]+=6
        im=Image.fromarray(arr.astype('uint8'))
        d=ImageDraw.Draw(im)
        d.rectangle((9,9,502,502),outline=(136,162,179),width=13)
        d.line((249,8,249,506),fill=(150,172,185),width=8)
        if t%3==0:d.line((14,151,498,151),fill=(144,166,177),width=8)
    if t in (57,58,59):
        im=Image.new('RGB',(512,512),[(209,133,121),(225,172,132),(195,128,148)][t-57])
    grain=noise(512,512)
    patch=noise(13,13)+noise(39,39)*.5+noise(105,105)*.22+grain*.12
    streak=noise(5,94)
    dirt=np.clip((patch+.36*streak+.5*yy/512-.62)*3,0,1)
    shade=.99+.025*patch+.014*grain+.007*streak-.067*np.exp(-edge/23)-.045*(yy/512)**3
    a=np.asarray(im)*shade[:,:,None]
    a=a*(1-.015*dirt[:,:,None])+np.array([36,73,50])*dirt[:,:,None]*.014
    height=np.array(im.convert('L').filter(ImageFilter.GaussianBlur(1.4)))/112+patch*.28+grain*.075-dirt*.14
    y,x=np.gradient(height)
    v=np.stack([-x,y,np.ones_like(x)],2)
    v/=np.linalg.norm(v,axis=2)[:,:,None]
    pos=(512*(t%8),512*(t//8))
    atlas.paste(Image.fromarray(np.clip(a,0,255).astype('uint8')),pos)
    normal.paste(Image.fromarray((127.5+127.5*v).astype('uint8')),pos)
atlas.save(dest/'boardwalk.png')
normal.save(dest/'boardwalk_n.png')
