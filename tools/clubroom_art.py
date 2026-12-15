"""Rebuild the tiny layered trophy room. Requires Pillow. No runtime image generation."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

rng = Random(8)
im = Image.new("RGBA", (320, 256))
d = ImageDraw.Draw(im)
ink = "281b29"
wood, trim, gold = "80402f", "d37d48", "ffca73"


def rect(x, y, w, h, color):
    d.rectangle((x, y, x+w-1, y+h-1), "#" + color)


def poly(points, color):
    d.polygon(points, "#" + color)


def glow(cx, cy, rx, ry, color, alpha):
    # Add light to the wall and floor, leaving the foreground props unlit.
    lamp = tuple(bytes.fromhex(color))
    for y in range(max(0,cy-ry), min(96,cy+ry)):
        for x in range(max(0,cx-rx), min(320,cx+rx)):
            k = alpha * max(0, 1 - ((x-cx)/rx)**2 - ((y-cy)/ry)**2)**2
            base = im.getpixel((x,y))
            im.putpixel((x,y), tuple(round(a + k*(b-a)) for a,b in zip(base,lamp)))


def panel(x, y, w, h, c, light, shadow=ink):
    rect(x,y,w,h,shadow)
    rect(x+1,y+1,w-2,h-2,c)
    rect(x+1,y+1,w-2,1,light)
    rect(x+1,y+1,1,h-2,light)


# Heartwood wall, beams, floorboards.
rect(0,0,320,96,ink)
for y in range(0,96,8):
    for x in range(-rng.randint(0,62),320,66):
        rect(x,y,65,7,rng.choice(["5f3133","733a35","643437","6b3535"]))
        rect(x,y,64,1,"8d4734")
        for i in range(5):
            rect(x+rng.randrange(46),y+rng.randrange(1,7),rng.randrange(3,15),1,
                 rng.choice(["593133","7d4135"]))
for x in (0,110,135,241,307):
    panel(x,0,13,76,"4a2831","8e4839")
    rect(x+6,0,4,75,"5d302f")
rect(0,0,320,7,"39222b")
rect(0,6,320,1,"8d4838")
rect(0,70,320,4,ink)
glow(57,36,100,73,"fa8342",.62)
glow(183,77,87,21,"ff8b34",.64)

# Window onto a sunset in the pine country.
panel(19,8,90,51,wood,trim)
panel(22,10,84,46,"ed7651","733833")
for y,c in enumerate(["cf6666","e07062","ed805b","fc9260","ffa75a","ffbb5c","ffd672"]):
    rect(24,12+y*4,80,4,c)
for _ in range(22):
    rect(rng.randrange(25,86),rng.randrange(14,32),rng.randrange(4,17),1,"ffc074")
d.ellipse((62,22,74,34),"#ffef9d")
poly([(24,34),(36,26),(38,28),(42,25),(56,33),(63,29),(73,33),(89,22),
      (102,33),(102,53),(24,53)],"bc5254")
poly([(43,37),(58,32),(70,35),(83,30),(86,32),(103,25),(103,44),(70,42)],"803c54")
poly([(24,31),(57,40),(103,30),(103,54),(24,54)],"74374b")
rect(24,39,79,11,"da7653")
for y in range(40,50):
    rect(67-rng.randrange(2,9),y,rng.randrange(7,15),1,rng.choice(["ffd473","fe995e"]))
poly([(24,35),(66,51),(103,36),(103,54),(24,54)],"422d44")
for x in (27,33,34,43,49,86,89,99,103):
    y = rng.randrange(15,37)
    for h in range(1,51-y):
        w = min(6,h//3) - (h%6==1)
        if w>=0:
            rect(max(x-w,24),y+h,min(104,x+w+1)-max(x-w,24),1,"342039")
for x in (23,48,78,102):
    rect(x,10,3,45,"5a2933")
    rect(x,10,1,45,"b7573b")
rect(23,24,81,2,"5c2b33")
rect(23,24,81,1,"a54a33")
panel(15,55,96,5,"8e4336","f5a445")
for x in (16,95):
    poly([(x-3,7),(x+16,7),(x+7,39),(x+11,56),(x-2,56),(x+1,37)],"702334")
    poly([(x+3,7),(x+11,7),(x+6,37),(x+9,53),(x+5,53)],"bb4533")
    rect(x,36,10,3,trim)
    rect(x+1,36,6,1,gold)

# Stone hearth and mantel with five mounts.
rect(143,0,102,78,"342530")
for y in range(0,77,7):
    for x in range(145+(y%2)*-9,244,18):
        left = max(144,x)
        w = min(244,x+17)-left
        if w<1: continue
        rect(left,y,w,6,rng.choice(["6d4444","724045","633f42","84504c"]))
        rect(left,y,w,1,"915443")
        rect(left,y+2,1,3,"82504e")
        rect(left,y+5,w,1,"543338")
glow(192,70,76,62,"f7702b",.54)
panel(159,42,68,36,"632b27","e99442")
panel(162,45,62,33,"2c1923","3c2026")
glow(192,70,36,32,"ff4d0e",.80)
panel(134,31,118,7,"904233","ee9748")
rect(135,37,116,2,"45252d")
for i in range(5):
    x = 140 + 22*i
    rect(x,30,17,1,"683236")
    panel(x+3,32,12,5,"b76e40","eda451")
    rect(x+6,34,6,1,"643027")
panel(139,76,109,6,"653539","e78737")
rect(145,81,96,2,"43232c")
for x in (148,232):
    panel(x,40,7,35,"905039","b87146")
    panel(x-2,40,11,5,"905039","b87146")
    panel(x-2,70,11,6,"905039","b87146")

# Low cupboards and books.
for x,w in [(3,55),(255,62)]:
    panel(x+3,58,w-6,24,"54272a","854039")
    for y in (62,71):
        panel(x+6,y,w-12,9,"804237","b76339")
        rect(x+w//2-3,y+3,6,3,ink)
        rect(x+w//2-3,y+3,6,2,gold)
    panel(x,57,w,5,"a95738","ed9c51")
    for i in (x+5,x+w-10): rect(i,81,5,3,ink)
for x in range(293,310,4):
    h=rng.randrange(10,17)
    panel(x,57-h,5,h,rng.choice(["a94b3b","295759","52735c"]),trim)
    rect(x+1,59-h,3,1,gold)
    rect(x+1,54,3,1,gold)
# Coffee and steam.
panel(40,50,9,7,"dba359","fff39d")
panel(48,51,4,5,"67313a","fff39d","dfa268")
for i in range(4): rect(43+i%2,48-i*2,2,2,"ffc98b")

# Upholstered chair and piping.
for x in (67,115): panel(x,80,9,9,wood,trim)
panel(66,40,57,34,"24454a","58877a")
panel(69,38,51,31,"35706b","82ae80")
panel(73,43,43,22,"467e72","659b75","264c52")
for x in (78,88,98,108):
    for y in (48,56):
        rect(x,y,2,2,"284850")
        rect(x,y+2,2,1,"79a46e")
panel(65,65,58,21,"24484c","568770")
panel(70,64,49,12,"44796a","97bb76")
panel(71,76,48,6,"274f4e","406b5c")
for x in (59,116):
    panel(x,58,14,26,"245052","457d6e")
    panel(x-1,57,16,8,"528577","a1bd74")
    rect(x+3,66,4,16,"326362")

# Decor and sponsor gifts. Each origin is the top left of a sprite slot.
# Fern (0,96), radio (80,96), lantern (160,96), quilt (240,96).
for i in range(20):
    rect(17-i//3,96+i,1,1,trim)
    rect(17+i//3,96+i,1,1,trim)
panel(8,115,19,9,"986641","e8a34a")
panel(10,123,15,4,"a85736","cb7444")
for _ in range(37):
    x,y=rng.randint(2,29),rng.randint(107,119)
    d.line((17,118,x,y),fill="#486541")
    rect(x,y,3,2,rng.choice(["91b549","598354","445337","b5bd48"]))
for x in (4,8,25,28):
    for i in range(rng.randrange(6,14)):
        rect(x+i%2,116+2*i,2,2,"384b31")
        rect(x+i%2+1,116+2*i,2,1,"72a142")
panel(80,97,24,14,"b45d34","f9a342")
panel(82,99,15,10,"5c3030","623027")
for i in range(4): rect(83,100+2*i,13,1,trim)
panel(98,99,5,4,gold,"fffc92")
rect(99,105,3,3,gold)
rect(84,96,15,1,ink)
panel(165,96,10,9,"5b2e31","d5842f")
panel(161,103,18,15,"e99136","f08421")
panel(164,104,12,13,"ffef8a","ffbb38","843025")
rect(168,108,4,8,"fff8b8")
panel(160,101,20,5,"6b3440",gold)
panel(160,117,20,5,"7c3837",gold)
panel(240,96,21,22,"b3422f","feaa4c")
for x in range(242,260,5):
    rect(x,97,2,19,"ec713b")
    rect(x,117,2,3,gold)
for y in range(98,116,6):
    rect(241,y,19,2,"77303a")
    for x in range(242,260,5): rect(x,y,2,2,gold)

# Pennant (0,144), clock (80,144), cat and footstool (160,144).
poly([(2,145),(20,145),(20,174),(11,168),(2,174)],ink)
poly([(3,146),(19,146),(19,172),(11,166),(3,172)],"bc4938")
rect(0,144,23,2,gold)
poly([(4,160),(10,151),(14,157),(16,155),(18,160)],"ffe18f")
rect(6,162,11,1,gold)
d.ellipse((80,144,99,163),fill="#8b4730",outline="#2b1822")
d.ellipse((82,146,97,161),fill="#ffcf78",outline="#4e2b2a")
for x,y in [(89,147),(89,159),(83,153),(95,153)]: rect(x,y,2,2,"522330")
d.line((89,149,89,153,93,156),fill="#492135")
for x in (166,202): rect(x,164,4,5,ink)
panel(161,158,49,8,"994740","ef8651")
panel(160,155,51,7,"c35b47","fa9942")
d.ellipse((176,146,205,156),fill="#db692d",outline="#5c3027")
for x in (183,188,193): rect(x,147,2,4,"ac482a")
poly([(168,153),(169,144),(174,148),(179,145),(181,154),(178,156),(171,156)],"f58d3a")
rect(170,152,9,3,"ffd275")
rect(170,151,3,1,"4c242a")
rect(176,151,3,1,"4c242a")
rect(174,153,1,1,ink)
rect(180,154,18,2,"f99242")
rect(179,154,5,2,"ffd88d")

# Flat woven rug and trophy variations.
rect(0,192,132,12,"883335")
rect(0,193,132,1,"e4763a")
rect(0,202,132,1,"e4763a")
for x in range(6,132,12):
    poly([(x-5,198),(x,194),(x+5,198),(x,201)],gold)
    rect(x-2,197,5,2,"326464")
    rect(x,197,1,2,"ce4234")
for i,(c,h) in enumerate([("da7345","ffc169"),("68bd9d","beffa4"),("91add1","d5fcff"),
                          ("ffbd36","fff68b"),("f69048","fffca3")]):
    x,y=160+24*i,192
    panel(x+3,y+4,18,9,"693b3c",h,c)
    rect(x+1,y+1,22,3,h)
    poly([(x+5,y+3),(x+19,y+3),(x+17,y+12),(x+12,y+16),(x+7,y+12)],c)
    rect(x+7,y+4,2,7,h)
    rect(x+10,y+14,5,5,c)
    rect(x+11,y+15,1,4,h)
    panel(x+5,y+18,15,6,c,h)
    rect(x+10,y+20,5,2,"874635")
    if i==4: rect(x+11,y+5,4,6,"fffeca")

# Four frames of fire with coals, logs and floating sparks.
for n in range(4):
    start = 56*n
    for i in range(40):
        x = start+rng.randrange(2,48)
        y = rng.randrange(248,254)
        rect(x,y,5,2,rng.choice(["b0271a","7d1f1a","ff712a","f84a1e"]))
    for x in (start+4,start+21):
        panel(x,246,27,7,"6d281e","f96024")
        rect(x+1,248,6,3,"b84b26")
    for i,h in enumerate((11,18,12,23,16,12)):
        x = start+9+i*7
        y = 247-h+rng.randrange(-3,4)
        poly([(x,247),(x-4,239),(x-1,y+6),(x-2,y),(x+4,y+8),(x+6,247)],"ff681e")
        poly([(x-2,247),(x,242),(x+1,y+6),(x+5,247)],"ffb42e")
        rect(x+1,243,2,5,"fffa91")
        rect(x+rng.randrange(-2,3),y-3,1,2,gold)

im.save(Path(__file__).resolve().parents[1] / "src/art/clubroom.png", optimize=True)
