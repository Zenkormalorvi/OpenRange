"""Draw the range atlases from scratch with Pillow. Only needed to rebuild the art."""
from math import cos, sin, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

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
            d.ellipse((5,51,60,59),(37,24,27,85))
            d.ellipse((12,52,50,57),(39,21,20,117))
            if col < 2:
                tuft(d,30,55,31,grass,col==1)
                tuft(d,44,56,17,grass)
            elif col < 4:
                rock(d,29,55,47,rand(20,36),stone)
                rock(d,49,56,20,15,stone)
                if col==3:
                    tuft(d,16,56,17,grass)
            elif col==4:
                for _ in range(48):
                    x,y=rand(14,48),rand(32,49)
                    r=rand(4,10)
                    d.ellipse((x-r,y-r,x+r,y+r),grass[0])
                    d.ellipse((x-r,y-r,x+2,y+1),grass[1])
                    d.line((x-r+3,y-r+2,x,y-r+1),grass[2])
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
                for x,h in [(31,49),(18,32),(44,39)]:
                    y0=54-h*.7
                    d.line((x,54,x,y0),'#594231',3)
                    for i in range(26):
                        u,v=x+rand(-8,8),y0+rand(-11,8)
                        r=rand(3,7)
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
                for _ in range(145):
                    x,y=rand(1,94),rand(1,94)
                    r,g,b,a=cell.getpixel((x,y))
                    if a and r>90:
                        d.point((x,y),(r-28,g-20,max(0,b-18)))
                for x in (() if i==0 else (27,68)):
                    d.ellipse((x-3,10,x+3,16),ink)
                    d.ellipse((x-2,10,x+1,13),'#d7d0bc')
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


def horizon(index, sky, sunlight, ridge, shade, fore):
    w,h = 1024,256
    card = Image.new("RGB",(w,h))
    d = ImageDraw.Draw(card)
    for y in range(h):
        d.line((0,y,w,y),mix(sky,sunlight,(y/147)**1.6))
    for i in range(28):
        x,y=rand(0,w-1),rand(27,137)
        size=rand(28,120)
        for j in range(14):
            a,b=rand(-size,size),rand(3,13)
            height=int(b*(1-abs(a)/size))
            for u in ((x+a)%w,(x+a)%w-w,(x+a)%w+w):
                d.ellipse((u-b*2,y-height,u+b*2,y+3),'#fff5d9')
                d.line((u-b*3,y+3,u+b*2,y+3),'#ffeed4',2)
                d.line((u-b,y+5,u+b*4,y+5),mix(sunlight,sky,.16))
    # Periodic, faceted mountain ranges. The first and last columns meet.
    for layer in range(3):
        profile=[]
        for count,amp in [(6,28),(16,13),(64,5),(256,2),(1024,1)]:
            heights=[rng.uniform(-amp,amp) for _ in range(count)]
            for x in range(w):
                t=x*count/w
                a,b=heights[int(t)],heights[(int(t)+1)%count]
                v=a+(b-a)*(t%1)
                if layer==1 and index==1 and count==6:
                    v=max(-42,min(15,(v+2)*5))
                if count==6:
                    profile.append(v)
                else:
                    profile[x]+=v
        top=[int(125+layer*31+v*(.55 if layer==2 else 1)) for v in profile]
        for x,y in enumerate(top):
            dark=(top[(x+12)%w]-top[x-12])/28+.45
            dark=min(1,max(0,round(dark*4)*.25))
            lit=mix(shade,fore,dark*.5+.35) if layer==2 else mix(ridge,shade,.5)
            d.line((x,y,x,h),lit)
        # Slanted facets shaded towards the foot of each ridge.
        if layer < 2:
            for x in range(-36,w+36):
                y=top[x%w]
                dark=(top[(x+11)%w]-top[(x-11)%w])/25+.45
                dark=min(1,max(0,round(dark*4)*.25))
                offset = int(16*sin(x*pi/128))
                lit=mix(ridge,shade,dark)
                if layer==0:
                    lit=tuple((a+b)//2 for a,b in zip(lit,bytes.fromhex(sunlight)))
                d.line((x,y,x+offset,y+83),lit,3)
        for x,y in enumerate(top):
            dark=(top[(x+11)%w]-top[x-11])/25+.45
            if layer<2:
                depth=int((1-dark)*12+20+sin(x*pi/32)*10+rand(-3,3))
                if index==3:
                    d.line((x,y,x+int(8*sin(x*pi/128)),y+depth),mix('fff9e2','90b5d4',dark),2)
                elif index==1:
                    for dy in [0,4,13,15,28,39]:
                        d.line((x,y+dy,x,y+dy+1),mix('ffba76',shade,dark))
                else:
                    d.line((x,y,x+int(6*sin(x*pi/128)),y+depth),mix(ridge,shade,dark*.82),2)
        if layer==2:
            for x in range(0,w,2):
                d.line((x,top[x],x,top[x]-rand(1,3)), '#'+fore)
            if index==0:
                for x in [226,792]:
                    mill(d,x,top[x]+1)
                    d.rectangle((x+26,top[x]-9,x+47,top[x]+3),'#aa5b39')
                    d.polygon([(x+24,top[x]-8),(x+33,top[x]-16),(x+44,top[x]-16),(x+49,top[x]-8)],'#624639')
                    d.rectangle((x+31,top[x]-7,x+36,top[x]+2),'#523d34')
                for x in range(10,w-18,7):
                    if abs(x-226)<60 or abs(x-792)<60 or sin(x/19)<0:
                        continue
                    r=rand(3,9)
                    d.ellipse((x-r,top[x]-2*r,x+r,top[x]+3),'#626836')
                    d.ellipse((x-r,top[x]-2*r,x+1,top[x]-r),'#a59942')
            elif index==2:
                for x in range(24,w-20,45):
                    joshua(d,x,top[x]+3,rand(10,25),['#675353','#786045','#907652'])
            elif index==3:
                for x in range(8,w-8,4):
                    pine(d,x,top[x]+3,rand(9,31),['#234254','#2a5059','#527778'])
    # Feather the top into the dynamic sky at high camera angles.
    card=card.convert("RGBA")
    d=ImageDraw.Draw(card)
    for y in range(24):
        d.line((0,y,w,y),(*mix(sky,sunlight,(y/147)**1.6),round(255*y/24)))
    return card


if __name__=="__main__":
    faces()
    plants()
    scenes = [
        ('prairie','4a9eca','ffeab8','91afaf','677d92','77713c'),
        ('canyon','459bcc','ffe3ac','ed9562','99505a','a9492c'),
        ('desert','70b4d7','ffdfa3','db9978','845875','bb754c'),
        ('alpine','468bba','edfbff','72a1c6','455981','2c575d'),
    ]
    for i,(name,*colors) in enumerate(scenes):
        horizon(i,*colors).save(OUT/(name+'.png'),optimize=True)
