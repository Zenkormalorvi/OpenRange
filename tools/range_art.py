"""Rebuild the original game art with Pillow and NumPy."""
from math import cos, sin, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
import landscape

OUT = Path(__file__).resolve().parents[1] / "src/art"
rng = Random(8274)
pick, rand = rng.choice, rng.randint


def mix(a, b, t):
    t = max(0, min(1, t))
    return tuple(round(i+(j-i)*t) for i, j in zip(bytes.fromhex(a), bytes.fromhex(b)))


def tuft(d, x, y, size, colors, flower=False):
    for i in range(45):
        u = rng.uniform(-1, 1)
        h = (1 - abs(u)*.58)*size*rng.uniform(.42, 1)
        x1, y1 = round(x+u*size*.8), round(y-h)
        d.line((x+u*size*.24, y, x1, y1), pick(colors[:2]))
        d.line(((x+u*size*.63), y-h*.7, x1, y1), pick(colors[1:]))
        if flower and i % 4 == 1:
            d.rectangle((x1-1,y1-1,x1+1,y1), pick(('#ffd264','#fff4bc','#ef8a44')))


def pine(d, x, y, h, colors):
    d.line((x,y,x,y-h), colors[0], max(1,h//16))
    for i in range(15):
        t = i/15
        a = y-h*(.14+.8*t)
        r = h*(1-t*.87)*rng.uniform(.16,.25)
        for hand in (-1,1):
            end = x+hand*r
            d.polygon([(x,a-h*.24),(end,a),(x,a-r*.23)], colors[1 if hand==-1 else 0])
            d.line((x,a-h*.17,end,a), colors[2 if hand==-1 else 1])
            d.line((end,a,end-hand*r*.3,a-h*.026), colors[0])


def joshua(d, x, y, h, colors):
    for hand in (-1, 1, 0):
        u, v = x+hand*h*.27, y-h*(.85 if hand==0 else rng.uniform(.5,.78))
        d.line([(x,y),(x,y-h*.32),(u,y-h*.45),(u,v)],colors[0],max(1,h//12))
        for i in range(26):
            a = i*2.4
            r = h*rng.uniform(.08,.18)
            d.line((u,v,u+cos(a)*r,v+sin(a)*r),pick(colors),max(1,h//26))


def rock(d, x, y, w, h, colors):
    dark, mid, lit, top = colors
    def face(c, *pts):
        d.polygon([(x+u*w,y+v*h) for u,v in pts], c)
    face(dark, (-.5,-.08),(-.38,-.59),(-.2,-.9),(.11,-1),(.39,-.7),(.5,-.1),(.26,.03),(-.22,.05))
    face(mid, (-.5,-.08),(-.34,-.65),(.04,-.73),(.2,-.26),(-.13,-.08))
    face(mid, (.12,-.92),(.39,-.7),(.42,-.48),(.25,-.29))
    face(lit, (-.48,-.2),(-.38,-.59),(-.2,-.9),(.11,-1),(.19,-.73),(-.18,-.54))
    face(top, (-.34,-.71),(-.2,-.9),(.11,-1),(-.08,-.79))


def plants():
    atlas = Image.new("RGBA", (512,256))
    for row, (grass, stone) in enumerate([
        (["#474522","#858037","#ddaf47","#ffe48a"],["#574537","#92775d","#c1a17a","#f5d898"]),
        (["#35392e","#616942","#acaa67","#ece09b"],["#602f32","#9a4631","#cc633c","#ffa55d"]),
        (["#544332","#998348","#ddba68","#fff0a5"],["#684247","#ae775a","#d8986b","#ffe4a2"]),
        (["#183b35","#35613d","#7da749","#ceea88"],["#243842","#495761","#7b878a","#c7ced2"]),
    ]):
        for col in range(8):
            cell = Image.new("RGBA",(64,64))
            d = ImageDraw.Draw(cell)
            if col==7:
                # Shared soft cast shadow. Stretch along the projected sunlight.
                for i in range(20,0,-1):
                    d.ellipse((32-i*1.5,32-i,32+i*1.5,32+i),(18,16,28,145-i*7))
                atlas.paste(cell,(64*col,64*row))
                continue
            d.ellipse((12,52,50,57),(39,21,20,130))
            if col < 2:
                tuft(d,30,55,31,grass,col==1)
                tuft(d,44,56,17,grass)
            elif col < 4:
                rock(d,29,55,47,rand(20,36),stone)
                rock(d,49,56,20,15,stone)
                if col==3:
                    tuft(d,16,56,17,grass)
            elif col==4:
                for _ in range(65):
                    x,y=rand(14,48),rand(32,49)
                    r=rand(2,7)
                    d.ellipse((x-r,y-r,x+r,y+r),grass[0])
                    d.ellipse((x-r,y-r,x+2,y+1),grass[1])
                    d.line((x-r+2,y-r+1,x,y-r+1),grass[2])
                    if _%4==0:
                        d.rectangle((x-1,y-r-1,x+1,y-r),grass[3])
                tuft(d,35,56,13,grass)
            elif row==3:
                pine(d,32,55,51,grass)
                if col>5:
                    pine(d,17,56,32,grass)
                    pine(d,45,56,rand(25,44),grass)
            elif row==2:
                joshua(d,32,54,45,grass)
                tuft(d,19,55,15,grass)
            elif row==1:
                # Weathered sandstone fins with a pale cap and dark joints.
                for x,y,w in [(38,rand(14,32),18),(22,rand(6,26),15),(8,rand(28,39),12)]:
                    d.polygon([(x-5,54),(x,y),(x+w,y),(x+w+6,54)],stone[0])
                    d.polygon([(x-5,49),(x,y),(x+w*.6,y),(x+w*.75,43)],stone[1])
                    for v in (y,y+3,y+10,y+12,y+20):
                        d.line((x-1,v,x+w*.6,v-1),stone[2 if v>y else 3],2)
                for i in range(3):
                    rock(d,rand(12,48),55,25,rand(9,18),stone)
                tuft(d,42,55,13,grass)
            else:
                for x,h in ([(31,49),(16,31),(48,38)] if col==5 else [(30,49)]):
                    y0=54-h*.7
                    d.line((x,54,x,y0),'#594231',3)
                    for i in range(85):
                        u,v=x+rand(-10,10),y0+rand(-13,8)
                        r=rand(2,5)
                        d.ellipse((u-r,v-r,u+r,v+r),pick(('#36462f','#50582e','#697432')))
                        d.ellipse((u-r,v-r,u+1,v),pick(('#a39538','#88913e','#d0aa39')))
            atlas.paste(cell,(64*col,64*row))
    atlas.save(OUT/"flora.png",optimize=True)


def faces():
    # The second row uses broader marks, fewer colours and a heavier edge.
    atlas = Image.new("RGBA",(576,192))
    for small in (False,True):
        weight = 10 if small else 4
        ink, ivory, red = '#152335','#fffcde','#e9341b'
        for i in range(6):
            cell = Image.new('RGBA',(96,96))
            d = ImageDraw.Draw(cell)
            if i==0:
                d.polygon([(0,95),(0,33),(18,18),(33,18),(33,0),(62,0),(62,18),
                           (77,18),(95,33),(95,95)],'#fcce7e',ink,weight)
                if not small:
                    d.rectangle((5,39,90,90), '#edac54')
                    d.rectangle((18,19,77,81),'#fce2a2','#863f25',2)
                    d.rectangle((38,3,57,17),'#fff4ce','#863f25',2)
                d.rectangle((32,22,63,59),ivory,'#a03c1c',3 if not small else 6)
            elif i==1:
                d.rectangle((0,0,95,95),red,ink,weight)
                d.rectangle((weight,weight,94-weight,weight+9),'#ffb23e')
                d.rectangle((weight,77,94-weight,85),'#ae2731')
                d.rectangle((weight,26,94-weight,37),ivory)
            else:
                shape = d.rectangle if i==2 else d.ellipse
                shape((0,0,95,95),ivory,ink,weight)
                if i==4:
                    for r,c in [(42,'#657e96'),(38,'#cddae1'),(30,'#36465c'),(25,'#7d9db3'),(17,'#ffbd46')]:
                        d.ellipse((48-r,48-r,47+r,47+r),c)
                    d.arc((13,13,82,82),185,285,'#ffffff',5)
                elif i==5:
                    d.ellipse((24,24,71,71),red)
                    if not small:
                        d.ellipse((37,37,58,58),ivory)
                        d.ellipse((11,11,84,84),outline='#a29a83',width=2)
                elif not small:
                    shape((10,10,85,85),outline='#82919a',width=3)
                    shape((17,17,78,78),outline='#e05923',width=5)
            if not small:
                # Print grain, flaked paint and a directional metallic sheen.
                wear = Random(355+i)
                for y in range(96):
                    for x in range(96):
                        r,g,b,a=cell.getpixel((x,y))
                        if not a or r<30:
                            continue
                        if i==0:
                            v=wear.randint(-5,5)+int(6*sin(x/4))-y//7
                            if x%13==0: v-=8
                        else:
                            v=int(14*cos((x+y*.68)*.084)-y*.26+6)+wear.randint(-7,7)
                            if 48<x+y*.68<60: v+=26
                            if i==4: v+=int(24*cos((x-y)*.13))
                        d.point((x,y),tuple(min(255,max(0,c+v)) for c in (r,g,b)))
                if i==0:
                    for x in (10,79):
                        d.line((x,36,x+5,36),'#402d29',3)
                        d.line((x,35,x+4,35),'#f1ede2',1)
                    d.line((4,84,91,84),'#aa6b3b')
                    d.line((4,85,91,85),'#fcd48a')
                else:
                    for _ in range(85):
                        x,y=wear.randrange(96),wear.randrange(96)
                        dist=max(abs(x-48),abs(y-48)) if i<=2 else ((x-48)**2+(y-48)**2)**.5
                        if 32<dist<43:
                            d.line((x,y,x+wear.randrange(4),y-1),wear.choice(['#8a6656','#686976','#f7f2df']))
                    if i>=3:
                        d.arc((4,4,91,91),193,297,'#fffcec',3)
                        d.arc((4,4,91,91),22,138,'#484456',3)
                for _ in range(145):
                    x,y=rand(1,94),rand(1,94)
                    r,g,b,a=cell.getpixel((x,y))
                    if a and r>90:
                        d.point((x,y),(r-28,g-20,max(0,b-18)))
                for x in (() if i==0 else (27,68)):
                    d.ellipse((x-4,9,x+5,19),ink)
                    d.ellipse((x-3,10,x+3,16),'#a2a6ab')
                    d.arc((x-3,10,x+3,16),180,300,'#fffdf1',2)
                    d.line((x-2,14,x+1,12),ink)
            atlas.paste(cell,(96*i,96*int(small)))
    atlas.save(OUT/"faces.png",optimize=True)


def mill(d,x,y):
    ink,light='#6a4f40','#ffdda3'
    for side in (-1,1):
        d.line((x,y-31,x+side*5,y),ink,2)
        d.line((x-side*4,y,x+side*3,y-15),ink)
    for i in range(12):
        a = pi*i/6
        d.polygon([(x+cos(a)*4,y-31+sin(a)*4),(x+cos(a)*12,y-31+sin(a)*12),
                   (x+cos(a+.32)*12,y-31+sin(a+.32)*12)],ink)
    d.ellipse((x-2,y-33,x+2,y-29),light,ink)
    d.line((x,y-31,x+19,y-32),ink)
    d.rectangle((x+16,y-34,x+21,y-30),'#a14e34')


if __name__=="__main__":
    faces()
    plants()
    landscape.skies()
    for index in range(4):
        landscape.ground(index)
        landscape.panorama(index,mill,pine,joshua)
