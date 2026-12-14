"""Build the four original 40 px Daily sprites with Pillow, offline only."""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 40
SHEET = Image.new("RGBA", (4 * SIZE, SIZE))
COLORS = {
    # Edges and steel
    "K": "#101c27", "H": "#263444", "J": "#48627a", "V": "#92b7be", "W": "#fffbed",
    # Gold, mahogany and parchment
    "1": "#78352c", "2": "#b95724", "3": "#e58c27", "4": "#ffc64d", "5": "#ffe68a",
    "s": "#482437", "t": "#804037", "u": "#b4613a",
    "p": "#bc8757", "q": "#e3b777", "r": "#ffdf99", "w": "#fff1be",
    # Vermilion and sea glass
    "A": "#81293e", "B": "#b6353b", "C": "#e44a32", "D": "#ff784b", "E": "#ffb358",
    "g": "#7bc8c8", "a": "#174753", "b": "#17716a", "c": "#2ca47e", "d": "#6be1a2", "e": "#bcffd1",
}


def box(ink, x, y, right, bottom):
    draw.rectangle((x, y, right, bottom), fill=COLORS[ink])


def path(ink, *points):
    draw.line(points, fill=COLORS[ink])


def shape(ink, *points):
    draw.polygon(points, fill=COLORS[ink])


def blit(x, y, rows):
    for j, row in enumerate(rows):
        assert x + len(row) <= SIZE and y + j < SIZE
        for i, key in enumerate(row):
            if key != ".":
                box(key, x + i, y + j, x + i, y + j)


def glint(x, y):
    blit(x - 2, y - 2, ["..5..", "..W..", "5WWW5", "..W..", "..5.."])


def calendar():
    # A thick stack of paper with the top leaf folded back.
    shape("K", (4, 6), (32, 6), (34, 8), (34, 35), (32, 37), (4, 37), (2, 35), (2, 8))
    box("1", 3, 11, 33, 35)
    box("2", 4, 34, 32, 36)
    box("q", 4, 34, 31, 35)
    path("3", (5, 35), (27, 35))
    box("p", 3, 14, 33, 33)
    shape("w", (4, 14), (32, 14), (32, 27), (27, 32), (4, 32))
    path("W", (4, 15), (4, 31), (25, 31))
    shape("p", (25, 32), (27, 26), (32, 27), (27, 32))
    shape("W", (27, 31), (27, 27), (31, 27))
    for x in (7, 13, 19, 25):
        for y in (18, 23, 28):
            if y < 28 or x < 25:
                box("q", x, y, x + 3, y + 1)
                box("r", x, y + 2, x + 3, y + 2)
    box("A", 3, 8, 33, 15)
    box("B", 4, 7, 32, 14)
    box("C", 4, 7, 30, 13)
    box("D", 4, 7, 30, 8)
    box("E", 5, 7, 25, 7)
    box("3", 3, 14, 32, 14)
    box("5", 4, 14, 22, 14)
    box("q", 4, 16, 32, 16)
    for x in (7, 16, 25):
        blit(x, 2, [".KKK.", "KWVJK", "KWVJK", "KWVJK", "KWVJK",
                    "KWVJK", "KVJJK", ".KKK.", ".AAA."])
    # A dark edge keeps the mint tick readable over both paper and sky.
    shape("K", (8, 23), (12, 19), (17, 24), (32, 9), (37, 14), (18, 33))
    shape("a", (9, 23), (12, 20), (17, 25), (32, 10), (36, 14), (18, 32))
    shape("b", (10, 23), (12, 21), (17, 26), (32, 11), (35, 14), (18, 31))
    shape("d", (10, 23), (12, 21), (17, 26), (32, 11), (34, 13), (17, 30))
    path("e", (10, 23), (12, 21), (17, 26), (32, 11))
    glint(35, 6)


def trophy():
    # Two handle loops and red pennants behind a polished, fluted cup.
    for side in (-1, 1):
        def mirror(x):
            return x if side < 0 else 39 - x
        for y, row in enumerate([
            ".KKKKKKKKKK", "K5554444442", "K4W53333222", "K5431111111",
            "K432K......", "K432K......", ".K432K.....", ".K4321K....",
            "..K54321K..", "...K544321K", "....K443333", ".....KK1111", ".......KKKK",
        ]):
            for x, key in enumerate(row):
                if key != ".":
                    box(key, mirror(1 + x), 7 + y, mirror(1 + x), 7 + y)
        for ink, points in [
            ("K", ((9, 15), (16, 17), (8, 31), (7, 27), (1, 28))),
            ("A", ((9, 16), (15, 18), (8, 29), (7, 26), (3, 27))),
            ("C", ((9, 16), (13, 18), (7, 25), (4, 26))),
            ("D", ((9, 16), (10, 16), (5, 25))),
        ]:
            shape(ink, *((mirror(x), y) for x, y in points))
    blit(8, 3, [
        ".KKKKKKKKKKKKKKKKKKKKKK.",
        "K5555555555555555555544K",
        "K5WWWW55554444444444433K",
        "K3222222222222222222221K",
        ".K345W5544444444332234K.",
        ".K435W5544444444332234K.",
        ".K435W5544444444332234K.",
        ".K435W5544444444332234K.",
        ".K435W5543344333332234K.",
        ".K43555543333333332234K.",
        "..K435554433333332234K..",
        "..K435555444433332234K..",
        "..K434555444433332234K..",
        "...K4344554443333223K...",
        "...K3434455443332234K...",
        "....K34434444332234K....",
        ".....K344333322234K.....",
        "......K3454332234K......",
        ".......K34533223K.......",
        "........KK3332KK........",
        "........K555543K........",
        "........K432221K........",
        ".........K5423K.........",
        ".........K5423K.........",
        "........K354423K........",
        ".......K35544322K.......",
        ".....KK5555444332KK.....",
        "....K55555444443332K....",
        ".KKKKKKKKKKKKKKKKKKKKKK.",
        ".KuuuuuuuuuuuuuuuuuuutK.",
        ".KtttK555554444443KttsK.",
        "KstttK443333333323KttssK",
        "KttttK433333333322KttssK",
        "KssssK333333333322KssssK",
        "KKKKKKKKKKKKKKKKKKKKKKKK",
    ])
    blit(16, 9, ["...55...", "...55...", "..5555..", "555ww555", "..5555..", "...55...", "...55..."])
    glint(7, 4)


def handhelds():
    # A pair of handhelds showing the mountains and sunset.
    blit(0, 1, [
        ".............KKKKK",
        ".........KKKKeeddcK",
        ".....KKKKeeeeddddcK",
        "..KKKeeeeddddKKKdcK",
        ".KeeeddddKKKKggKdcK....KKK",
        "KeWWeKKKKggggggKdccKKKK555KKKK",
        "KedKKgggggggwgggKdcKK5WW545555KKKK",
        "KeedKggggggwwwggKdcKK54KKK44445555KKK",
        ".KedKgggwwgVwwVgKdcKK54KCCKKKK4444554K",
        ".KedKggwwwVJwwVVKdcK554KDDCCCDKKKK4443K",
        ".KedKgwJwVJJJJJwVKdK54KDDwDDDDDDDDKK43K",
        ".KeedKwJJVJJJJJJJKdK54KEwwwDDDDDDDK433K",
        "..KedKJJJVJJaJJaaKdK54K4wwwwEEDDDDK43K",
        "..KedKVVJJJaaaKKKKK554K55www4EEEE1K43K",
        "..KedKaaaaKKKKeeeeK54K2rr555544411K43K",
        "..KeedKKKKeeeeddddK54K112r2215111K433K",
        "...KedeeeedddddddKK54Kss122111111K43K",
        "...KeddddddddddddK554KKKK11ss111sK43K",
        "...KeddKKddddddKKK5445555KKKKssssK43K",
        "...KeedHJddddddK4K54444445555KKKK433K",
        "....KedHHdKKdddbbK544KK444444555543K",
        "....KeKKHHHHddddK5544JH444444444443K",
        "....KeJHHHHbddddK54KKHH44444444KK43K",
        "....KeebHHbdddddK54JHHHHK444444HC33K",
        ".....KeddHHddHHHK5422HHHJ44KK442243K",
        ".....KeddbbddccK55444HH2244HC44443K",
        ".....KeddddHHddK5444JH444442244443K",
        ".....KeedddccddK544422444444444433K",
        "......KeddddcccK54444HH4444444443K",
        "......KeccccbbK55444433HH44443333K",
        "......KdbbbbKKK433344443344433332K",
        ".........KKK...K222333344333J3322K",
        "................KKK22223333J3J32K",
        "...................KKKK222233322K",
        ".......................KKKK22222K",
        "...........................KKKKK",
    ])
    glint(30, 3)
    glint(7, 34)


def medal():
    # Two folded lengths of ribbon meet at a brass loop.
    shape("K", (3, 1), (15, 1), (24, 15), (16, 18))
    shape("b", (5, 2), (14, 2), (23, 14), (16, 16))
    shape("d", (6, 2), (8, 2), (18, 15), (16, 15))
    shape("a", (11, 2), (13, 2), (23, 15), (21, 15))
    shape("K", (13, 16), (24, 1), (36, 1), (23, 17))
    shape("B", (15, 15), (25, 2), (34, 2), (22, 16))
    shape("C", (15, 15), (25, 2), (31, 2), (20, 16))
    shape("4", (17, 15), (27, 2), (28, 2), (18, 16))
    blit(15, 7, ["KKKKKKKKKK", "K55555443K", "K33222221K", ".KKKKKKKK."])
    # The sides of the medal are individually shaded so it reads at 1×.
    shape("K", (19, 8), (25, 18), (37, 19), (28, 27), (30, 37),
          (19, 33), (8, 37), (10, 27), (1, 19), (14, 18))
    shape("1", (19, 10), (24, 19), (35, 20), (27, 27), (29, 36),
          (19, 32), (10, 36), (11, 27), (3, 20), (15, 19))
    shape("4", (19, 10), (24, 19), (35, 20), (27, 26), (29, 35),
          (19, 31), (10, 35), (11, 26), (3, 20), (15, 19))
    for ink, p, q in [
        ("5", (3, 20), (15, 19)), ("W", (15, 19), (19, 10)),
        ("3", (19, 10), (24, 19)), ("5", (24, 19), (35, 20)),
        ("2", (35, 20), (27, 26)), ("3", (27, 26), (29, 35)),
        ("2", (29, 35), (19, 31)), ("3", (19, 31), (10, 35)),
        ("5", (10, 35), (11, 26)), ("3", (11, 26), (3, 20)),
    ]:
        shape(ink, (19, 24), p, q)
    path("5", (10, 35), (12, 26), (4, 20), (15, 19), (19, 10), (24, 19), (35, 20))
    path("4", (33, 20), (26, 26), (28, 34), (19, 30), (10, 35))
    glint(11, 18)
    glint(31, 14)


if __name__ == "__main__":
    for i, sprite in enumerate((calendar, trophy, handhelds, medal)):
        tile = Image.new("RGBA", (SIZE, SIZE))
        draw = ImageDraw.Draw(tile)
        sprite()
        SHEET.paste(tile, (i * SIZE, 0))
    SHEET.save(Path(__file__).resolve().parents[1] / "src" / "art" / "daily.png", optimize=True)
