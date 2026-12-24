"""Build the shared 8 by 8 trim sheet in sRGB and matching +Y tangent normals."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import numpy as np, random, math
rng=random.Random(214)
rand=np.random.default_rng(95)
dest=Path('godot/assets/models/tideward')
# Unified analogous coastal sea-blue / powder-slate / soft seafoam-mist palette.
# Value range is compressed so trims, walls, windows and masonry transition gently
# without harsh chalk-white or charcoal-black jumps.
C=[
    'b4cedc', # 0: soft sea-mist cornice / sill highlight
    '7696ab', # 1: muted harbor-slate ironwork / mullion
    'a9c5d4', # 2: pale mist-blue accent line
    '86a6bc', # 3: dusty periwinkle-blue accent
    '84abb7', # 4: calm seafoam-teal stone
    '92b3c4', # 5: powder coastal blue
    '9cbac9', # 6: mist blue-grey
    '89afb5', # 7: soft sea-celadon neighbor
    '89aac0', # 8: soft cerulean-slate
    '7b9bb0', # 9: muted deep harbor-blue lintel / frame
    '9ab8c8', # 10: sky-stone trim
    '8faebe', # 11: coastal pier slate
    '7292a7', # 12: calm deep slate shadow accent
    'aec9d7', # 13: pale sea-shell mist
    '81a6b6', # 14: harbor teal-slate masonry
    '88a8ba', # 15: soft slate roof shingle
]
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
        d.rectangle((0,0,512,512),fill="#9bb8c8")
        w,h=(256,42) if t in (9,10) else (128,52) if t in (14,15) else (128,128)
        for y in range(0,512,h):
            for x in range(-w if w==85 else -w+rng.randrange(0,w//8)*8,512,w):
                a=tuple(int(C[base][j:j+2],16) for j in (1,3,5))
                b=tuple(max(0,min(255,m+rng.randint(-6,6))) for m in a)
                d.rounded_rectangle((x,y,x+w-3,y+h-3),5,b)
                d.line((x+4,y+2,x+w-6,y+2),milk,1)
                if t in (9,10):
                    for j in range(5):
                        u=rng.randrange(x,x+w);v=rng.randrange(y,y+h)
                        d.line((u,v,min(x+w,u+rng.randrange(16,90)),v),C[t],2)
    if 16<=t<22:
        k=t-16
        d.rectangle((0,0,512,512),fill='#7394aa')
        d.rounded_rectangle((16,16,496,496),26,'#7d9fb4' if k%2 else '#7596ac',outline='#a6c3d3',width=6)
        title(d,names[k],52,74,408,230,'#d4e6ef',ink)
        title(d,desc[k],110,354,292,69,'#b5cfdd',ink)
    if 32<=t<=37 or 44<=t<=49:
        # Faded framed harbour prints in analogous coastal blues.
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
    if 38<=t<=43:
        # Soft analogous coastal awning stripes (no high-contrast white/black stripes).
        d.rectangle((0,0,512,512),C[ac[t-38]])
        for x in range(0,512,112):d.rectangle((x,0,x+48,512),'#aac6d5')
    if 50<=t<56:
        d.rectangle((0,0,512,512),C[14 if t%2 else 9])
        for j in [20,36,470,486]:
            d.line((j,0,j,512),C[10],4)
    if 56<=t<=59:
        d.rectangle((0,0,512,512),'#7d9eb3')
        for i in range(15,490,23):
            d.rectangle((23,i,490,i+13),'#8fb0c2')
            d.rectangle((23,i,490,i+4),'#9ebccd')
    # Harmonize all architectural tiles in the coastal blue-slate-seafoam family,
    # keeping value transitions soft while preserving coral chroma on 57..59.
    if t not in (57,58,59):
        arr=np.asarray(im,dtype=float)
        lum=arr[:,:,0]*.2126+arr[:,:,1]*.7152+arr[:,:,2]*.0722
        cool_ref=lum[:,:,None]*np.array([0.855,1.015,1.105])
        arr=0.84*arr+0.16*cool_ref
        # Gently compress value span around mid coastal blue so no tile is too dark or chalky.
        mid=np.array([148.,176.,191.])
        arr=mid+(arr-mid)*0.74
        im=Image.fromarray(np.clip(arr,108,216).astype('uint8'))
    if t in (22,30,31,60,61,62,63):
        # Seven analogous coastal wall tones: mist sky, powder slate, harbor blue-grey,
        # seafoam mist, soft periwinkle-blue, pale teal-stone, light coastal blue.
        wall_tints={
            22:(156,182,197),
            30:(148,175,192),
            31:(153,179,194),
            60:(145,176,188),
            61:(151,176,195),
            62:(149,178,191),
            63:(159,185,199),
        }
        im=Image.new('RGB',(512,512),wall_tints[t])
    if 24<=t<=29:
        # Frosted sea-glass windows harmonized closely with the surrounding walls.
        win_tints=[
            (134,162,180),
            (131,160,178),
            (136,164,182),
            (130,159,176),
            (135,163,180),
            (132,161,179),
        ]
        arr=np.zeros((512,512,3))
        arr[:]=win_tints[t-24]
        arr+=((yy-265)*-.022 + 4.2*np.sin((xx+yy*.68)*.013))[:,:,None]
        arr[(xx+.68*yy>420)&(xx+.68*yy<487)]+=4.5
        im=Image.fromarray(np.clip(arr,0,255).astype('uint8'))
        d=ImageDraw.Draw(im)
        d.rectangle((9,9,502,502),outline=(147,174,190),width=13)
        d.line((249,8,249,506),fill=(153,179,194),width=8)
        if t%3==0:d.line((14,151,498,151),fill=(150,176,191),width=8)
    if t in (57,58,59):
        im=Image.new('RGB',(512,512),[(209,133,121),(225,172,132),(195,128,148)][t-57])
    grain=noise(512,512)
    patch=noise(13,13)+noise(39,39)*.5+noise(105,105)*.22+grain*.12
    streak=noise(5,94)
    dirt=np.clip((patch+.36*streak+.5*yy/512-.62)*3,0,1)
    shade=.994+.016*patch+.009*grain+.005*streak-.034*np.exp(-edge/23)-.024*(yy/512)**3
    a=np.asarray(im)*shade[:,:,None]
    a=a*(1-.010*dirt[:,:,None])+np.array([68,108,118])*dirt[:,:,None]*.010
    height=np.array(im.convert('L').filter(ImageFilter.GaussianBlur(1.4)))/112+patch*.24+grain*.065-dirt*.10
    y,x=np.gradient(height)
    v=np.stack([-x,y,np.ones_like(x)],2)
    v/=np.linalg.norm(v,axis=2)[:,:,None]
    pos=(512*(t%8),512*(t//8))
    atlas.paste(Image.fromarray(np.clip(a,0,255).astype('uint8')),pos)
    normal.paste(Image.fromarray((127.5+127.5*v).astype('uint8')),pos)
atlas.save(dest/'boardwalk.png')
normal.save(dest/'boardwalk_n.png')
