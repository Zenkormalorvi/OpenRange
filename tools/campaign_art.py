"""Rebuild Open Range's 40 px Campaign pins. Only the art tool needs Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 40
INK = {
    ".": "#00000000", "k": "#101e2b", "n": "#203451", "b": "#2a5275", "u": "#427eaa",
    "B": "#64aecb", "U": "#94d9df", "W": "#fffdea", "w": "#fff0b1",
    "s": "#512036", "h": "#802f3a", "r": "#bb3a3a", "R": "#ec5940", "P": "#ff8c59",
    "1": "#9d4227", "2": "#cc642f", "3": "#f79e31", "4": "#ffca47", "5": "#ffe984",
    "a": "#134451", "g": "#156762", "m": "#269884", "M": "#53c898", "G": "#adf2b2",
}


def line(c, *points):
    pen.line(points, fill=INK[c])


def poly(c, *points):
    pen.polygon(points, fill=INK[c])


def box(c, x0, y0, x1, y1):
    pen.rectangle((x0, y0, x1, y1), fill=INK[c])


def dot(c, x, y):
    pen.point((x, y), fill=INK[c])


def disk(c, x, y, radius):
    pen.ellipse((x - radius, y - radius, x + radius, y + radius), fill=INK[c])


def pixels(x, y, *rows):
    for dy, row in enumerate(rows):
        for dx, c in enumerate(row):
            if c != ".":
                dot(c, x + dx, y + dy)


def spark(x, y):
    pixels(x - 2, y - 2, "..5..", "..W..", "5WWW5", "..W..", "..5..")


def sky(*bands):
    for y, c in bands:
        box(c, 0, y, 39, 39)


def rim():
    # Inset each edge of the shield by a pixel per layer. The bevel
    # stays continuous even where a sloping edge runs two pixels per row.
    edges = (20, 9, 8, 7, 6, 5, 4, 3, 2, 1) + (1,) * 17 + (
        2, 3, 4, 5, 7, 9, 11, 13, 15, 17, 18, 19, 20)
    assert len(edges) == SIZE
    for y, edge in enumerate(edges):
        previous = 0
        left, right = ".kw4k", ".k23k"
        if y < 8:
            right = ".k54k"
        elif y >= 26:
            left, right = ".k25k", ".k13k"
        for d, (light, dark) in enumerate(zip(left, right)):
            dx = d + (d // 2 if y < 10 or y >= 26 else 0)
            limit = min(20, max(edge + dx, edges[max(0, y - d)], edges[min(39, y + d)]))
            if limit > previous:
                box(light, previous, y, limit - 1, y)
                box(dark, SIZE - limit, y, 39 - previous, y)
                previous = limit
    line("5", (2, 15), (2, 25))
    dot("W", 3, 25)
    pixels(17, 34, "5kkkk3", "255533", ".2241.", "..21..")


def pine(x, y, c):
    poly(c, (x, y), (x + 2, y + 5), (x + 1, y + 5), (x + 3, y + 9),
         (x + 2, y + 9), (x + 4, y + 13), (x - 4, y + 13), (x - 2, y + 9),
         (x - 3, y + 9), (x - 1, y + 5), (x - 2, y + 5))
    line(c, (x, y + 12), (x, y + 16))


def prairie():
    sky((0, "n"), (9, "b"), (12, "u"), (15, "P"), (18, "4"), (23, "m"))
    pixels(21, 6, "...wwww..", "..ww.....", ".ww......", ".ww......",
           ".ww......", ".www.....", "..www...w", "...wwwww.")
    for x, y in [(10, 11), (17, 7), (27, 15), (31, 9)]:
        dot("W", x, y)
    spark(13, 8)
    line("P", (19, 15), (25, 15))
    line("P", (7, 14), (17, 14))
    poly("g", (2, 18), (18, 23), (36, 19), (36, 27), (2, 27))
    for x, y in [(5, 13), (8, 17), (28, 16), (32, 11), (35, 15)]:
        pine(x, y, "a")
    poly("M", (4, 26), (32, 23), (38, 26), (20, 36))
    poly("g", (2, 24), (14, 28), (29, 28), (37, 24), (37, 37), (3, 37))
    poly("a", (3, 26), (19, 32), (35, 27), (33, 36), (12, 36))
    # Firelit bunkhouse.
    pixels(7, 12,
           "..............kkk..", "......kkkkkkkk1sk..", ".....kPPRRRRRR1sk..",
           "....kPwPRPRRRRhhk..", "...kP4sPPRPRRRRRhk.", "..kP4s1sPPRPRRRRRk.",
           ".kP4s151sPPRPRRRRhk", "kP4s1www1sPPPPPPPPk", "kkk1115111kkkkkkkkk",
           "..k3ww1441h4ww14wk.", "..k2Ww1541h4WW14wk.", "..k31112w1s3ww13wk.",
           "..k2111241shhhhhhk.", "..k11112w1s111111k.", "..kkkkkkkkkkkkkkkk.")
    line("5", (15, 27), (13, 28), (11, 28))
    line("M", (10, 29), (15, 29))
    line("G", (17, 27), (20, 27))
    pixels(21, 21, ".....4...", "....3....", "....P....", "..R.4.R..", "..R34.R..",
           ".R34543R.", ".R45w54R.", "..45W53..", ".1123211.", "ss1...1ss")


def canyon():
    sky((0, "B"), (10, "U"), (15, "w"), (20, "4"), (23, "3"))
    disk("5", 21, 12, 5)
    disk("W", 21, 12, 4)
    line("w", (12, 9), (18, 9))
    line("w", (24, 15), (35, 15))
    poly("P", (7, 22), (17, 19), (18, 16), (21, 16), (22, 19),
         (27, 20), (36, 22), (35, 24), (7, 24))
    # Sunlit sandstone ledges, with cooler shadow faces.
    poly("h", (3, 11), (9, 11), (9, 7), (15, 7), (16, 18),
         (21, 23), (10, 25), (12, 27), (3, 28))
    poly("R", (10, 7), (15, 7), (15, 17), (19, 22), (13, 21))
    box("P", 9, 7, 15, 8)
    box("2", 13, 10, 15, 12)
    line("4", (15, 7), (15, 17), (19, 22))
    line("1", (8, 14), (13, 14))
    line("P", (12, 14), (15, 14))
    poly("s", (3, 14), (8, 14), (9, 20), (14, 23), (7, 24), (5, 26), (3, 26))
    poly("1", (38, 12), (30, 12), (29, 18), (26, 12), (24, 12),
         (24, 18), (19, 23), (26, 26), (36, 26))
    poly("s", (38, 14), (32, 14), (31, 21), (24, 24), (37, 27))
    poly("R", (25, 13), (27, 13), (27, 18), (28, 20), (20, 23), (25, 18))
    box("P", 30, 10, 34, 12)
    line("5", (29, 18), (30, 10), (34, 10))
    line("P", (24, 13), (24, 18), (20, 22))
    line("4", (24, 12), (27, 12))
    line("R", (31, 17), (36, 17))
    # A switchback catching the sun at the bottom of the pass.
    poly("2", (0, 26), (19, 22), (34, 26), (20, 35))
    poly("w", (22, 21), (16, 24), (26, 25), (28, 27), (21, 31), (22, 34),
         (14, 32), (16, 29), (24, 26), (14, 25), (13, 24))
    poly("h", (5, 25), (15, 27), (9, 30), (3, 28))
    poly("a", (34, 26), (24, 30), (28, 32), (36, 30))
    pixels(8, 22, ".m....", "mmM.M.", "gaaamg")
    pixels(26, 22, ".M.mM.", "Mmggaa", "gag...")


def alpine():
    sky((0, "u"), (9, "B"), (14, "U"), (20, "w"))
    disk("4", 16, 12, 6)
    disk("5", 16, 12, 5)
    line("W", (2, 12), (15, 12))
    line("U", (24, 9), (35, 9))
    line("W", (27, 14), (37, 14))
    # Sun and shade on the faces of three ridges.
    poly("u", (0, 21), (9, 12), (18, 22), (30, 11), (39, 22), (39, 35), (0, 35))
    poly("U", (3, 19), (9, 12), (9, 17), (15, 23), (29, 13), (29, 19),
         (34, 22), (24, 19), (10, 24))
    poly("W", (5, 16), (9, 12), (12, 15), (9, 14), (8, 16), (7, 15))
    poly("W", (25, 16), (30, 11), (34, 16), (30, 13), (31, 16), (29, 15))
    poly("n", (2, 29), (20, 6), (25, 16), (27, 15), (38, 29))
    poly("B", (2, 29), (20, 6), (18, 15), (16, 19), (20, 16), (14, 23), (18, 22), (12, 28))
    poly("b", (11, 25), (19, 13), (18, 19), (21, 17), (21, 21), (26, 28), (14, 28))
    poly("U", (18, 9), (20, 6), (25, 16), (23, 13), (24, 18), (20, 12), (19, 15))
    poly("W", (8, 22), (20, 6), (18, 14), (15, 17), (16, 14), (12, 21), (12, 18))
    line("B", (27, 15), (26, 19), (30, 23))
    line("b", (24, 20), (28, 26))
    line("U", (16, 20), (21, 16), (19, 19))
    poly("a", (3, 22), (19, 27), (35, 21), (34, 33), (3, 34))
    for x, y in [(5, 16), (9, 20), (31, 19), (34, 15)]:
        pine(x, y, "k")
    poly("m", (8, 27), (27, 27), (32, 30), (14, 35))
    line("G", (10, 27), (25, 27))
    line("U", (15, 29), (20, 29))
    line("B", (17, 31), (25, 31))
    poly("g", (25, 27), (35, 24), (36, 29), (18, 34))
    poly("a", (8, 28), (24, 34), (10, 34))


def desert():
    sky((0, "R"), (10, "P"), (15, "3"), (21, "4"), (26, "5"))
    disk("5", 27, 21, 5)
    line("w", (25, 19), (36, 19))
    line("5", (4, 13), (13, 13))
    poly("h", (2, 16), (7, 16), (10, 24), (18, 27), (1, 27))
    poly("R", (15, 26), (24, 23), (26, 20), (29, 20), (29, 23),
         (33, 23), (34, 18), (39, 18), (39, 29))
    poly("2", (0, 24), (26, 28), (35, 23), (39, 32), (0, 32))
    poly("5", (6, 27), (20, 23), (29, 26), (33, 26), (13, 31))
    poly("3", (3, 29), (24, 25), (36, 26), (30, 33), (15, 36))
    line("4", (14, 30), (24, 28), (31, 28))
    pixels(27, 21, "...ak...", "...mk...", "kg.mk...", "kg.mk.gk", "kgamk.ag",
           ".kgmkgg.", "...ak...", "...ak...")
    poly("1", (11, 32), (29, 28), (39, 27), (29, 36), (14, 36))
    # A rippling checkerboard with a sunlit edge.
    wave = (8, 8, 7, 7, 7, 7, 7, 7, 8, 8, 9, 9, 10, 10, 10, 10, 10, 9, 9)
    inks = "WWUWWUWWUUUUUWWUWW"
    for x, y in enumerate(wave):
        line("k", (x + 13, y), (x + 13, y + 13))
        for i in range(4):
            if x < 18 and (i + x // 3) % 2 == 0:
                box(inks[x], x + 13, y + 1 + i * 3, x + 13, y + 3 + i * 3)
    box("k", 10, 8, 12, 29)
    line("w", (11, 9), (11, 28))
    pixels(9, 6, ".kkk.", "k5W4k", "k432k", ".kkk.")
    line("1", (8, 29), (17, 29))


def medal():
    # Swallowtail ribbons in the two colors of the Campaign.
    for ink, points in [
        ("k", ((14, 18), (23, 23), (13, 38), (9, 33), (1, 35))),
        ("g", ((14, 20), (21, 23), (13, 37), (9, 31), (3, 33))),
        ("m", ((14, 20), (19, 23), (12, 35), (9, 31), (3, 33))),
        ("G", ((14, 20), (15, 20), (6, 32), (5, 32))),
        ("k", ((25, 18), (16, 23), (26, 38), (30, 33), (38, 35))),
        ("h", ((25, 20), (18, 23), (26, 37), (30, 31), (36, 33))),
        ("R", ((25, 20), (20, 23), (27, 35), (30, 31), (36, 33))),
        ("4", ((25, 20), (24, 20), (33, 32), (34, 32))),
    ]:
        poly(ink, *points)
    for radius, c in ((15, "k"), (14, "2"), (13, "5"), (12, "1"), (11, "u"), (10, "n")):
        disk(c, 20, 16, radius)
    # A faceted five-pointed star with a brass lip below it.
    star = [(20, 4), (23, 12), (32, 12), (25, 18), (28, 27),
            (20, 22), (12, 27), (15, 18), (8, 12), (17, 12)]
    poly("1", *((x, y + 1) for x, y in star))
    for a, b, c in zip(star, star[1:] + star[:1], "353232454W"):
        poly(c, a, b, (20, 16))
    line("5", *star, star[0])
    line("W", (10, 12), (17, 12), (20, 4))
    spark(7, 7)
    spark(34, 12)
    spark(30, 3)
    pixels(1, 16, ".4.", "4W4", ".4.")
    pixels(35, 22, ".3.", "353", ".3.")


if __name__ == "__main__":
    sprites = (prairie, canyon, alpine, desert, medal)
    sheet = Image.new("RGBA", (SIZE * len(sprites), SIZE))
    for i, sprite in enumerate(sprites):
        tile = Image.new("RGBA", (SIZE, SIZE))
        pen = ImageDraw.Draw(tile)
        sprite()
        if sprite is not medal:
            rim()
        sheet.paste(tile, (i * SIZE, 0))
    sheet.save(Path(__file__).resolve().parents[1] / "src" / "art" / "campaign.png", optimize=True)
