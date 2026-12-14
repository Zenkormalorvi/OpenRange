"""Original seamless terrain, mountains and weather sprites. Offline only."""
from math import pi, sin
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "src/art"
VENUES = ("prairie", "canyon", "desert", "alpine")


def rgb(code):
    return np.array(tuple(bytes.fromhex(code)), dtype=float)


def blend(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def raster(data):
    return Image.fromarray(np.uint8(np.clip(data, 0, 255)))


def noise(rng, x, y, nx, ny):
    """Periodic value noise with four-corner interpolation."""
    field = rng.uniform(-1, 1, (ny, nx))
    u, v = x*nx, y*ny
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u-i, v-j
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    left, right = i % nx, (i+1) % nx
    top, bot = j % ny, (j+1) % ny
    return ((field[top,left]*(1-a)+field[top,right]*a)*(1-b) +
            (field[bot,left]*(1-a)+field[bot,right]*a)*b)


def ground(index):
    rng = np.random.default_rng(108+index)
    y, x = np.mgrid[:256,:256]/256
    warp = noise(rng,x,y,6,5)
    u = x + .025*warp
    v = y + .038*noise(rng,x,y,4,4)
    patch = noise(rng,u,v,5,7)*.66 + noise(rng,u,v,13,17)*.34
    fleck = noise(rng,x,y,57,87)
    dust = rng.normal(0, 1, x.shape)
    if index == 1:
        shelf = np.sin(2*pi*(y*9 + warp*.37 + fleck*.045))
        joint = noise(rng,u,y,39,8)
        field = patch*.78 + .21*shelf + .12*joint - .38*(joint<-.72)
    elif index == 2:
        ripple = np.sin(2*pi*(y*23 + warp*.8 + patch*.55))
        field = patch*.72 + .13*ripple - .13*(patch<-.35)
    else:
        blades = noise(rng,u,v,99,40)
        field = patch*.82 + .25*blades + .12*warp
    # Three material tones, with sparsely exposed earth and grit.
    dark, mid, lit, earth = map(rgb, [
        ("696136","98a248","e2c468","af7742"),
        ("833a35","c36439","ffb267","965039"),
        ("b57347","e8b674","ffe1a1","a06449"),
        ("23524c","53834a","b5b95c","737374"),
    ][index])
    data = blend(blend(dark,mid,1+field),lit,field)
    data = blend(data,earth,(-patch-.48)*2.5)
    data += (fleck*10 + dust*4)[...,None]
    # Short, irregular strokes and paired highlight/shadow pixels.
    for _ in range(1300):
        a,b = rng.integers(0,256,2)
        if index in (0,3) and patch[b,a]>-.39:
            data[b,a] *= .71
            data[(b+1)%256,a] *= 1.19
            data[(b+2)%256,(a+1)%256] *= 1.12
        else:
            data[b,a] *= .74
            data[(b+1)%256,a] *= 1.23
    raster(data).save(OUT/("ground-"+VENUES[index]+".png"),optimize=True)


def skies():
    # Four vertical sky gradients, a soft sun and one looping bank of clouds.
    pixels = np.zeros((256,512,4))
    y,x = np.mgrid[:128,:512]
    for i,colors in enumerate([("2877ad","7bcbe0","fff1bc"), ("515d99","e68b94","ffdf8c"),
                               ("43528a","e8775c","ffd36f"), ("526981","92adbc","e2e1ca")]):
        a,b,c = map(rgb,colors)
        band = blend(blend(a,b,y[:,:16]/84),c,(y[:,:16]-75)/51)
        pixels[:128,i*16:i*16+16,:3] = band
        pixels[:128,i*16:i*16+16,3] = 255
    r = np.hypot(x[:,:128]-63.5,y[:,:128]-63.5)
    pixels[:128,64:192,:3] = blend(rgb("fffcca"),rgb("ffbf4c"),(r-11)/31)
    pixels[:128,64:192,3] = np.where(r<11,255,170*np.maximum(1-r/64,0)**3)
    rng = np.random.default_rng(123)
    u,v = x/512,y/128
    field = sum(noise(rng,u,v,6*k,4*k)*k**-.82 for k in (1,2,4,8,16))
    field -= ((v-.57)*2)**4 + .07
    bright = .6 + .23*field + (np.roll(field,3,axis=0)-field)*-.85
    pixels[128:,:,:3] = blend(rgb("657493"),rgb("fffff4"),np.round(bright*6)/6)
    pixels[128:,:,3] = np.clip(field*6,0,1)*236*np.clip((1-v)*12,0,1)
    raster(pixels).save(OUT/"atmosphere.png",optimize=True)


def ridges(index):
    """Generate distant layers, cliff joints and lit facets from wrapped profiles."""
    img = Image.new("RGBA",(1024,256))
    rng = np.random.default_rng(42+index)
    y,x = np.mgrid[:256,:1024]
    u,v = x/1024,y/256
    coarse = noise(rng,u,v,20,8)
    fine = noise(rng,u,v,135,73)
    grain = noise(rng,u,v,464,148)
    shadows, sunlit, haze, base = map(rgb, [
        ("395767","9aa882","f3dcb0","505d36"),
        ("783447","ec7946","ffd095","9b4935"),
        ("5b4972","ce8071","ffdba0","9a693f"),
        ("29446a","a1cbdf","e1f5ff","1d4b51"),
    ][index])
    for layer in range(3):
        t = u[0]
        profile = sum(noise(rng,t,0,6*k,1)*k**-.88 for k in (1,2,4,8,16,32,64))
        if index==1:
            profile = np.clip(profile*2.7,-1.1,1.1)+fine[0]*.12
        amplitude = [24,33,34,46][index]
        line = [133,151,183][layer] + profile*amplitude*[.8,.82,.3][layer]
        depth = y-line
        # Follow branching spurs down from the ridgeline.
        off = np.int32((coarse*.21+.26)*depth+fine*2+grain*.5)
        slope = np.roll(line,-5)-np.roll(line,5)
        facet = slope[(x+off)%1024]/16 + coarse*.45 + fine*.2 + grain*.1
        light = np.clip(np.floor((.45+facet)*5)/5,0,1)
        col = blend(shadows,sunlit,light)
        if index==3 and layer<2:
            snow = blend(rgb("82a9d9"),rgb("fff8da"),light)
            col = np.where((depth<24+fine*12+coarse*17+facet*14)[...,None],snow,col)
        if index==1:
            stripe = (y+coarse*4+grain*1.2)%16
            col *= (1+.14*(stripe<3)-.22*(stripe>14))[...,None]
        if layer==2:
            col = blend(col,base,.73+fine*.12)
        else:
            col = blend(col,haze,(.45 if layer==0 else .15)+depth*.004)
        img.paste(raster(col),(0,0),raster(255*(depth>=0)))
    # A few sloping fields visually connect the valleys and foothills.
    if index in (0,2):
        d = ImageDraw.Draw(img)
        for x,h in enumerate(line):
            y = int(193 + 3*sin(x*pi/64)+4*sin(x*pi/128))
            color = ("#968d52" if index==0 else "#cc8953")
            d.line((x,max(y,int(h)),x,255),color)
    return img,line


def panorama(index, mill, pine, joshua):
    img,line = ridges(index)
    d = ImageDraw.Draw(img)
    rng = Random(319+index)
    for x in range(4,1020,3):
        y = int(line[x])+3
        if index==3:
            pine(d,x,y,rng.randint(10,29),['#163c4c','#20525a','#567c72'])
        elif index==0 and sin(x/31)>.1:
            r=rng.randint(3,8)
            d.ellipse((x-r,y-r*2,x+r,y+1),'#46532d')
            d.ellipse((x-r,y-r*2,x+1,y-r),'#868437')
        elif index==2 and x%67==0:
            joshua(d,x,y,19,['#64434b','#765341','#9e7847'])
    if index==0:
        for x in range(5,1010,17):
            y=int(195+2*sin(x*pi/64)+2*sin(x*pi/128))
            d.line((x,y-4,x,y+1),'#5a4a3c')
            d.line((x,y-3,x+16,y-3),'#746046')
        for x in (219,):
            y=int(line[x])
            mill(d,x,y)
            # Barn boards, shaded roof, cupola and bright doors.
            d.rectangle((x+16,y-11,x+47,y+2),'#93392a')
            for k in range(18,47,4):
                d.line((x+k,y-10,x+k,y),'#c25631')
            d.rectangle((x+26,y-22,x+30,y-14),'#ecc88c')
            d.polygon([(x+13,y-11),(x+21,y-19),(x+42,y-19),(x+49,y-11)],'#413945')
            d.line((x+21,y-19,x+42,y-19),'#ffd589')
            d.rectangle((x+34,y-9,x+42,y+1),'#482d2a','#ffd58f')
            d.line((x+34,y-9,x+42,y+1),'#ffd58f')
            d.line((x+42,y-9,x+34,y+1),'#ffd58f')
    img.save(OUT/(VENUES[index]+".png"),optimize=True)
