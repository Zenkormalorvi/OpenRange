"""Rebuild the original 2x menu artwork with Pillow. Never runs on the handheld."""
from math import sin, cos, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

W, H = 320, 72
sheet = Image.new("RGBA", (W, 4 * H + 24))


def sky(seed, top, horizon, sun, glint):
    global draw, card, rng
    rng = Random(seed)
    card = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(card)
    a, b = (bytes.fromhex(c) for c in (top, horizon))
    for y in range(H):
        t = min(1, y / 49)
        draw.line((0, y, W, y), fill=tuple(round(i*(1-t)+j*t) for i, j in zip(a, b)))
    x, y, r = sun
    for rad, ink in [(r+2, glint), (r, "#fff5c8")]:
        draw.ellipse((x-rad, y-rad, x+rad, y+rad), ink)


def clouds(ink, light):
    for x, y, w in [(164, 14, 25), (198, 25, 32), (273, 10, 51),
                    (298, 29, 25), (144, 32, 17), (222, 16, 10), (24, 5, 43)]:
        draw.line((x-4, y+1, x+w, y+1), ink)
        for _ in range(w // 3):
            a = rng.randint(x, x+w-2)
            h = rng.randint(0, min(5, (a-x)//3, (w+x-a)//3))
            draw.rectangle((a-1, y-h, a+rng.randint(1, 5), y), ink)
        draw.line((x+2, y+2, x+w-4, y+2), light)


def birds(x, y, ink):
    for u, v in [(0, 0), (9, -4), (14, 1)]:
        a, b = x+u, y+v
        draw.line([(a-2, b-1), (a, b), (a+2, b-1)], ink)


def hills(y, amp, phase, ink, rough=1):
    for x in range(W):
        h = y + amp * (sin(x/27 + phase) + .37*cos(x/11 - phase))
        draw.line((x, int(h)+rng.randint(0, rough), x, H), ink)


def grain(y, n, ink, width=4):
    for _ in range(n):
        x, v = rng.randrange(W), rng.randrange(y, H)
        draw.line((x, v, x+rng.randrange(width), v), ink)


def grasses(y, ink):
    for x in range(0, W, 3):
        b = rng.randint(y, H)
        for _ in range(rng.randrange(2, 7)):
            draw.line((x, b, x+rng.randint(-3, 3), b-rng.randint(1, 5)), ink)


def prairie():
    sky(34, "eb9168", "ffe8a1", (222, 33, 13), "#ffe497")
    clouds("#ffd48b", "#fff0aa")
    birds(180, 22, "#7e483f")
    hills(45, 3, 0, "#ce8160")
    hills(49, 3, 1, "#a65848")
    hills(51, 3, 3, "#f3ae4b")
    grain(55, 390, "#d4833a", 8)
    # A cart track winds from the distant farm across the grass.
    draw.polygon([(225, 51), (194, 53), (190, 55), (217, 58), (225, 60), (179, 69),
                  (119, 69), (212, 60), (183, 55), (188, 53)], "#ffdb7b")
    hills(59, 4, 3, "#976139")
    hills(65, 5, 1, "#505132")
    grain(65, 170, "#bd8439")
    ink = "#283633"
    for x, b, h in [(132, 59, 2), (142, 59, 4), (154, 59, 6)]:
        draw.rectangle((x, b-h, x+2*h, b), "#754537")
        draw.polygon([(x-1, b-h), (x+h, b-2*h), (x+2*h+1, b-h)], ink)
        draw.rectangle((x+1, b-h+2, x+3, b), "#ffc965")
    # Lattice tower, curved blades and tail vane.
    x, y = 267, 24
    for sign in (-1, 1):
        draw.line((x, y, x+sign*7, 63), ink, 2)
        for i in range(3):
            draw.line((x+sign*(i+2), y+13+i*8, x-sign*(i+4), y+21+i*8), ink)
    draw.line((x, y, x+23, y-1), ink)
    draw.polygon([(x+17,y-3),(x+26,y-6),(x+24,y+1),(x+17,y+1)], ink)
    for i in range(12):
        t = i*pi/6
        draw.polygon([(round(x+r*cos(a)), round(y+r*sin(a)))
                      for r, a in [(2,t), (13,t+.02), (13,t+.36), (6,t+.19)]], ink)
    draw.ellipse((x-2, y-2, x+2, y+2), "#f7c067", ink)
    draw.line((x-5, y+13, x+5, y+13), ink, 2)
    for direction in (-1, 1):
        for i in range(6):
            xx = (0 if direction == 1 else 319) + direction*int(35*i-1.85*i*i)
            yy = 51+i
            draw.line((xx, yy-6+i//2, xx, 70), ink, 2 if i < 4 else 1)
            if i:
                for k in [0, 3]:
                    draw.line((last, yy+k-4, xx, yy+k-3), ink)
            last = xx
    hills(69, 3, 4, ink)
    grasses(66, ink)
    grain(69, 80, "#716338", 2)


def canyon():
    sky(5, "ce8792", "ffd291", (212, 33, 15), "#ffce87")
    clouds("#f6b680", "#ffe4a8")
    hills(45, 4, 1, "#d87954")
    hills(47, 3, 6, "#b45245")
    for x, y, w, b in [(165, 31, 6, 50), (181, 35, 13, 49), (231, 25, 10, 49),
                        (253, 15, 14, 54), (267, 20, 6, 54), (283, 8, 24, 57), (302, 13, 19, 57)]:
        draw.polygon([(x-22,b), (x-5,b-12), (x,y), (x+w,y), (x+w+3,b-8), (x+w+16,b)], "#a94339")
        draw.polygon([(x-21,b-1),(x-4,b-13),(x,y),(x+w//2,y),(x+w//2-1,b-11)], "#f28248")
        draw.rectangle((x-1,y,x+w+1,y+2), "#ac4533")
        draw.line((x-1,y,x+w-2,y), "#ffd074")
        for _ in range(w//2):
            a = rng.randint(x+2,x+w)
            draw.line((a,y+2,a-1,rng.randint(y+4,b-7)), "#c95d39" if a < x+w/2 else "#7b3841")
        for i in range(2):
            v = y+4+i*5
            draw.line((x-1,v,x+w,v), "#d66538")
    birds(244, 10, "#71384a")
    hills(52, 3, 6, "#77343e")
    hills(54, 3, 1, "#e97e43")
    grain(56, 260, "#ac4334", 6)
    draw.polygon([(0,45),(55,50),(79,57),(150,66),(213,70),(320,48),(320,72),(0,72)], "#72323b")
    hills(67, 5, 2, "#48273a")
    ink = "#272735"
    for x,b,h in [(272,61,9),(290,62,19),(40,64,10),(12,60,15),(89,66,5)]:
        draw.line((x-3,b,x,b-h),ink,3)
        for f in range(11):
            a=x+rng.randint(-h//2,h//2)
            v=b-h+rng.randint(-3,5)
            draw.line((x-1,b-h//3,a,v),ink)
            draw.ellipse((a-3,v-2,a+3,v+1),ink)
    hills(68, 4, 2, ink)
    grasses(67, ink)


def desert():
    sky(42, "ac91c3", "ffb36c", (241, 37, 17), "#ffcb78")
    clouds("#f7a788", "#ffc688")
    for _ in range(60):
        draw.point((rng.randrange(W), rng.randrange(14)), "#ffdcbe")
    hills(44, 5, 2, "#ce686a")
    hills(48, 6, 4, "#9a4c64")
    hills(51, 3, 4, "#68395d")
    hills(54, 3, 3, "#ee8e56")
    grain(55, 280, "#c96751",8)
    hills(60, 4, 4, "#9b4754")
    hills(66, 4, 2, "#4c3049")
    ink = "#252335"
    # Branches and spiky crowns of Joshua trees.
    for x,b,size in [(203,60,.33),(176,65,.48),(310,63,.45),(284,64,1.1),(35,68,.52)]:
        def pos(u,v):
            return x+int(u*size), b-int(v*size)
        draw.polygon([pos(-4,0),pos(1,23),pos(-1,34),pos(2,34),pos(4,16),pos(1,0)],ink)
        for u,v in [(-13,28), (14,32), (-6,36), (3,43), (9,27), (-7,23)]:
            draw.line([pos(1,17),pos(u,v-6),pos(u,v)],ink,max(1,int(size*3)))
            for k in range(18):
                r = rng.randint(3,7)
                draw.line([pos(u,v),pos(u+r*cos(k), v+r*sin(k)+1)], ink)
            a,c=pos(u,v)
            draw.ellipse((a-2,c-2,a+2,c+2),ink)
    hills(69, 4, 5, ink)
    grasses(67, ink)
    grain(69, 140, "#63344b", 2)


def alpine():
    sky(10, "79bcca", "fff0c1", (199, 28, 10), "#f7eaba")
    clouds("#f5eed1", "#fffbe1")
    for n,(x,y,w) in enumerate([(168,33,44),(224,20,35),(295,15,46),(253,6,49)]):
        for d in range(-w,w+1):
            u = x+d
            h = y + int(abs(d)*(1.14 if d>0 else .94)+1.7*sin(d*.6)+rng.randint(0,2))
            if h>=H: continue
            shade = d>0 or (d<-7 and d%13<4)
            draw.line((u,h,u,H), "#486386" if shade else "#7f9eb3")
            snow = int(max(1, (w-abs(d))*.34 + 4*sin(u/4) + rng.randrange(6)))
            draw.line((u,h,u,h+snow), "#adc6d9" if shade else "#fff6d7")
        draw.polygon([(x,y+1),(x+7,y+17),(x+16,y+24),(x+4,y+18),(x+5,y+21),(x-3,y+12)],"#6586a1")
    hills(47,5,2,"#3b6575",2)
    hills(53,3,5,"#205365",2)
    draw.rectangle((0,56,W,69),"#70babc")
    grain(57,180,"#c4ddc7",6)
    for ink, base in [("#285254", 61), ("#142f39", 69)]:
        for x in range(0,W,3):
            if 129<x<235: continue
            b=base+rng.randint(0,4)
            h=int((rng.random()*.8+.3)*(9+24*(abs(x-160)/160)**4))
            draw.line((x,b-h,x,H),ink)
            for j in range(2,h,2):
                r = round(j/5)
                draw.polygon([(x,b-h+j-5),(x-r,b-h+j),(x+r,b-h+j)],ink)
        hills(base+2,3,1,ink)
    birds(181,14,"#33586c")


# Hand-lettered slab capitals. Two source pixels per grid unit.
letters = {
    "O": ["0111110","1100011","1100011","1100011","1100011","1100011","1100011","1100011","1100011","0111110"],
    "P": ["1111110","0110011","0110011","0110011","0110011","0111110","0110000","0110000","0110000","1111000"],
    "E": ["1111111","0110011","0110000","0110100","0111100","0110100","0110000","0110000","0110011","1111111"],
    "N": ["1110011","1110011","1110011","1111011","1101011","1101111","1100111","1100111","1100111","1100011"],
    "R": ["1111110","0110011","0110011","0110011","0111110","0111100","0110110","0110110","0110011","1110011"],
    "A": ["0011100","0110110","0110110","0110110","1100011","1100011","1111111","1100011","1100011","1100011"],
    "G": ["0111111","1100011","1100000","1100000","1101111","1100011","1100011","1100011","1100011","0111110"],
}
for i, scene in enumerate((prairie, canyon, desert, alpine)):
    scene()
    sheet.paste(card, (0, i*H))
draw = ImageDraw.Draw(sheet)
for ox, oy, ink in [(1,2,"#ffdf8d"),(0,0,"#162e2d")]:
    x = ox
    for char in "OPEN RANGE":
        if char == " ":
            x += 10
            continue
        for row, pixels in enumerate(letters[char]):
            for col,pixel in enumerate(pixels):
                if pixel == "1":
                    a,b=x+2*col,H*4+oy+2*row
                    draw.rectangle((a,b,a+1,b+1),ink)
        x+=16

sheet.save(Path(__file__).resolve().parents[1] / "src/art/venues.png", optimize=True)
