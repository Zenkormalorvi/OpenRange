"""Draw the Campaign road and awards. Only this tool requires Pillow."""
from math import cos, pi, sin
from pathlib import Path
from random import Random
import re
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
# Use the same pixel centres as the numbered markers on the interactive map.
stops = [tuple(map(int, v)) for v in re.findall(
    r"\{(\d+),(\d+)\}",
    (ROOT / 'src/campaign_road.lua').read_text().split("\n}", 1)[0])]
assert len(stops) == 16
rng = Random(418)
rand = rng.randint
art = Image.new("RGBA", (320, 160))
pen = ImageDraw.Draw(art)
ink = "#142738"
ivory = "#fff7c7"


def box(c, x0, y0, x1, y1):
    pen.rectangle((x0, y0, x1, y1), fill=c)


def disk(c, x, y, r):
    pen.ellipse((x-r, y-r, x+r, y+r), fill=c)


def poly(c, *points):
    pen.polygon(points, fill=c)


def stroke(c, *points, w=1):
    pen.line(points, fill=c, width=w, joint="curve")


def pine(x, y, size):
    light, dark = ("#619870", "#236063") if size < 7 else ("#357868", "#1a474d")
    box(dark, x, y-size, x, y)
    for h in range(2, size, 3):
        w = 1 + h//4
        stroke(dark, (x-w, y-size+h), (x, y-size+h-2), (x+w, y-size+h))
        stroke(light, (x-w, y-size+h), (x-1, y-size+h-2))


def mesa(x, y, width, base):
    b = x+width
    poly("#9f4147", (x-6,base), (x-1,y+10), (x,y), (b,y), (b,y+11), (b+6,base))
    poly("#cd5240", (x,y), (b-2,y), (b-2,base-9), (x-3,base-5), (x,y+11))
    box("#f7824c", x-1,y,x+width-4,y+1)
    box("#e97848", x, y+2, x+1, base-11)
    for j in range(y+5, base-6, 5):
        box("#b64a40", x+1, j, b-3, j)
        box("#f58b55", x, j+1, x+rand(1,3), j+1)
    stroke("#893648", (b,y+3), (b,base-7), (b+4,base-2))


def mountain(x, y, r):
    poly("#487288", (x-r,y+r), (x-r//2,y+r//3), (x-6,y+5),
         (x,y), (x+9,y+10), (x+12,y+10), (x+r,y+r))
    poly("#264864", (x,y), (x+9,y+10), (x+12,y+10), (x+r,y+r),
         (x+6,y+r-5), (x,y+r//3), (x-9,y+r//2))
    poly("#e7f7e4", (x,y), (x+8,y+9), (x+12,y+10), (x+16,y+15),
         (x+10,y+12), (x+9,y+14), (x+2,y+8), (x,y+14), (x-3,y+10),
         (x-11,y+18), (x-7,y+9), (x-18,y+15), (x-9,y+7))
    stroke("#a6c7d0", (x,y+4), (x+5,y+14), (x+4,y+11), (x+12,y+16), w=2)
    stroke("#92b3b4", (x-16,y+14), (x-21,y+18), (x-21,y+21), (x-30,y+28))


def cabin(x,y):
    box("#803f33",x,y-7,x+12,y)
    box("#cc6545",x,y-7,x+5,y)
    box("#483636",x+2,y-4,x+4,y)
    box("#ffca6c",x+8,y-4,x+10,y-2)
    poly("#752d39", (x-2,y-6), (x+2,y-12), (x+10,y-12),
         (x+14,y-6), (x+6,y-6), (x+2,y-11))
    stroke("#ffbf63",(x-1,y-7),(x+2,y-12),(x+10,y-12))


def landscape():
    # Sunset in bands, with backlit clouds and distant foothills.
    for y, tone in enumerate(["#e77f5e", "#f38f65", "#ffa971", "#ffba79",
                              "#ffcc86", "#ffda93", "#ffe6a7"]):
        box(tone,0,y*6,319,119)
    disk("#ffe7a0",55,26,19)
    disk(ivory,55,26,14)
    for x,y in [(1,9),(33,26),(69,18),(119,7),(146,18),(237,16),(268,9),(301,29)]:
        for offset in (0,1,3,5):
            a = x+rand(-6,6)
            box("#ffdf9b" if offset<4 else "#ffe6ac",a,y+offset,a+rand(6,26),y+offset)
    for x,y in [(27,17),(34,13),(38,19),(252,14),(258,10)]:
        stroke("#663f48", (x-2,y), (x,y+1), (x+2,y))
    for offset, tone in [(0,"#dd8066"), (7,"#b66858"), (14,"#8d5550")]:
        poly(tone, (0,92), *((x,rand(28,39)+offset) for x in range(0,329,8)), (327,92))

    # Prairie, sandstone rim, Alpine range and dry country.
    for values in [(80,33,8),(94,19,12),(110,31,9),(134,25,11),(150,37,9)]:
        mesa(*values,62)
    for values in [(174,19,37),(212,14,46),(195,6,54),(232,20,38)]:
        mountain(*values)
    for x in range(0,320):
        boundary = int(50+sin(x/11)*4+sin(x/6))
        tone = "#82a25a" if x<78 else "#dc7450" if x<151 else "#3e806f" if x<241 else "#dc7646"
        box(tone,x,boundary,x,119)
    for _ in range(100):
        x = rand(151,242)
        pine(x,rand(49,62),rand(4,9))
    poly("#aeae4b",(0,54),(28,58),(46,51),(79,67),(85,119),(0,119))
    poly("#e9ad4c",(0,74),(21,60),(42,63),(41,69),(0,81))
    poly("#73923d",(0,79),(30,70),(54,72),(83,99),(74,119),(0,119))
    poly("#e09450",(69,119),(78,94),(84,62),(110,49),(134,64),(163,56),(175,119))
    poly("#68a663",(131,119),(146,77),(162,63),(176,66),(217,51),(264,94),(252,119))
    poly("#eab45f",(235,119),(244,77),(258,58),(281,49),(319,56),(319,119))
    poly("#d88945",(249,119),(266,92),(294,78),(319,83),(319,119))
    for _ in range(1350):
        x,y=rand(0,319),rand(57,119)
        tone = ("#abc258","#669244") if x < 78 else ("#629350","#8ebb6a") if 153<x<236 else ("#f2b459","#d57445")
        box(rng.choice(tone),x,y,min(x+rand(0,4),319),y)

    # The lower lake and winding river.
    water = [(134,54),(131,63),(108,78),(107,84),(124,100),(143,113),(140,121)]
    for shade,width in [("#ffca6d",10),("#ad5b46",8),("#238397",6),("#4cc0b4",3)]:
        stroke(shade,*water,w=width)
    poly("#31869a",(158,119),(171,89),(193,84),(210,92),(207,101),(201,105),(211,119))
    poly("#54b9ae",(165,119),(173,92),(190,87),(205,92),(201,98),(194,104),(204,119))
    for _ in range(23):
        x,y=rand(174,198),rand(92,118)
        box("#95d6b1",x,y,x+rand(0,5),y)

    for x,y in [(4,62),(6,63),(48,54),(65,56),(165,62),(207,67),(227,65),(239,64),
                (145,102),(151,100),(153,96),(166,107),(225,109),(240,106)]:
        pine(x,y,rand(9,17))
    for x,y in [(9,60),(49,65),(211,104),(228,107)]:
        cabin(x,y)
    # Four blades of a farm windmill.
    stroke("#623e3b",(31,62),(35,37),(39,62))
    stroke("#623e3b",(33,51),(37,51),(32,56),(38,56))
    for i in range(4):
        a=i*pi/2+.5
        dx,dy=cos(a),sin(a)
        poly("#703e32", (35,37), (round(35+9*dx),round(37+9*dy)),
             (round(35+9*dx-3*dy),round(37+9*dy+3*dx)))
    disk(ivory,35,37,1)
    for x,y in [(250,57),(268,69),(288,57),(309,70),(254,105),(297,113),(305,112)]:
        box("#435135",x,y-14,x+2,y)
        stroke("#435135",(x-4,y-10),(x-4,y-6),(x,y-6),(x+6,y-9),(x+6,y-12),w=2)
        box("#91a64b",x,y-13,x,y-1)
    for x,y in [(68,111),(70,107),(81,107),(124,63),(241,111),(275,59),(280,57)]:
        poly("#a74a41",(x-6,y),(x-2,y-7),(x+3,y-7),(x+5,y))
        box("#ec7749",x-2,y-7,x+3,y-5)

    # Slight bends keep long diagonals legible at 2x integer scaling.
    path = [(0,92)]
    for x,y in stops:
        a,b=path[-1]
        path.extend([((x+a)//2+rand(-3,3),(y+b)//2+rand(-2,2)),(x,y)])
    path.append((321,81))
    for tone,w in [("#834645",7),("#b85f3c",5),("#ffe4a0",3)]:
        stroke(tone,*path,w=w)
    for x in range(106,116,2):
        stroke("#805138",(x-2,90-x+111),(x+3,95-x+111))
    box((0,0,0,0),0,120,319,159)


def badges():
    metals = [("#913c32","#db7443","#ffba69"),("#445d83","#8daac0","#def7fb"),
              ("#b4591c","#ffb521","#ffeb79")]
    for i, (dark,mid,light) in enumerate(metals):
        x=20+40*i
        for dx in (-1,1):
            for c,shift in [(ink,0),("#cf4742",1),("#ff9063",3)]:
                poly(c,(x+dx*2,133),(x+dx*(16-shift),133),(x+dx*(13-shift),159-shift),
                     (x+dx*8,155-shift),(x+dx*2,159-shift))
        for c,y,r in [(ink,136,15),(dark,136,14),(light,135,13),(mid,136,12),(dark,136,10),(mid,137,9)]:
            disk(c,x,y,r)
        for c,y in [(dark,137),(ivory,135)]:
            poly(c, *((x+round(sin(a*pi/5)*(8 if a%2==0 else 4)),
                        y-round(cos(a*pi/5)*(8 if a%2==0 else 4))) for a in range(10)))
    # The road markers use 18px cells, first for locked, then current and medals.
    for i,(ring,body) in enumerate([("#c39c80","#3c3a40"),(ivory,"#14615e")] + [(a[2],a[0]) for a in metals]):
        x=130+18*i
        disk(ink,x,130,8)
        disk(ring,x,130,7)
        disk(body,x,130,6)
    poly(ink,(220,121),(236,121),(228,130))
    poly("#ffca42",(222,122),(234,122),(228,128))
    box(ivory,222,122,234,123)
    stroke("#fceb65",(240,126),(248,126))
    stroke("#fceb65",(244,122),(244,130))
    disk(ivory,244,126,1)


if __name__ == "__main__":
    landscape()
    badges()
    art.save(ROOT / "src/art/road.png", optimize=True)
