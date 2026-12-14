"""Build the five original Season portraits. Only this offline tool needs Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 40
SHEET = Image.new("RGB", (SIZE * 5, SIZE))

# K is the outline, a-e are skin tones, h-l hair, p-t outerwear and
# 1-5 the accent fabric. Spaces reveal the sky behind each silhouette.
INK = {"K": "192330", "w": "fff5d3", "o": "ffcb58", "g": "8ad3c3", "m": "913c39"}
SKIES = {
    "snow": ("82c5cb", "ffe7a0", "fff3c1", "628c9a", "335966"),
    "prairie": ("eb8862", "ffdf87", "fff1b0", "d18152", "895149"),
    "canyon": ("74baba", "f9deb3", "fff5cf", "b36553", "703f44"),
    "desert": ("b081af", "ffc57f", "ffe3a0", "b9595c", "683957"),
}


def portrait(index, sky, skin, hair, coat, accent, rows):
    top, base, sun, far, near = ["#" + c for c in SKIES[sky]]
    gradient = list(zip(bytes.fromhex(top[1:]), bytes.fromhex(base[1:])))
    card = Image.new("RGB", (SIZE, SIZE))
    draw = ImageDraw.Draw(card)
    for y in range(28):
        mix = tuple(round(a + (b - a) * y / 27) for a, b in gradient)
        draw.line((0, y, 39, y), mix)
    x = 5 if index % 2 == 0 else 34
    draw.ellipse((x - 4, 10, x + 4, 18), fill=sun)
    draw.line((x - 6, 17, x + 6, 17), fill=base)
    draw.line((33 - x, 8, 41 - x, 8), fill=sun)
    draw.line((36 - x, 7, 39 - x, 7), fill=sun)
    draw.polygon([(0, 27), (6, 20), (12, 26), (24, 27), (37, 19), (45, 33), (0, 33)], fill=far)
    draw.polygon([(0, 26), (12, 31), (24, 28), (36, 25), (39, 23), (39, 39), (0, 39)], fill=near)
    tones = skin.split() + hair.split() + coat.split() + accent.split()
    colors = INK.copy()
    colors.update(zip("abcdehijklpqrst12345", tones))
    lines = rows.splitlines()[1:]
    assert len(lines) == SIZE, (index, len(lines))
    for y, row in enumerate(lines):
        assert len(row) <= SIZE, (index, y, row)
        for x, key in enumerate(row):
            if key != " ":
                draw.point((x, y), "#" + colors[key])
    SHEET.paste(card, (index * SIZE, 0))


# Maren Voss
portrait(0, "snow", "703b3c b55d48 e38b60 f9b778 ffd49a",
         "292537 4a3038 714039 9b5236 dc8839",
         "153449 225363 30847f 53b5a2 98dcc0",
         "732637 a33639 d55432 ff8539 ffb84c", """

               KKKKKKKKK
            KKKttttsssssKKK
           KtssrsrssrrrsssrK
         KKtssrsrsrrsrrsrrrqK
        KtssrssrsrsrrsrrrqrqqK
       KtssrssrssrsrrsrrqrrqqK
       KssrsrssrrrrrrrrrrqqqqqK
      KtssrrrssssssssssssrrrqqK
      KsrstttttttsssssssssrrqqqK
     KstssrssrsrrsrssrrssKooKqqK
     KtssrssrssrsrrrsrrrqKowKrqK
     KssrsrsrrsrrqqqqqqqqKKKKqqK
     KrrqqqqqqpphhiaabbbbbppppK
     KqqphihihjabcccddddcccbahK
      KphihijhjbdddeeeeddccbahK
      KhijhjKjcdddddeddddccbbhK
     KihijhiKhcKhhicddddcKhhbhK
     KihjhhihddiijKhhcddhihKbhK
     KhijbabKccKKKKKbdedbKKKbhK
    KihjcdcbKcdwwKgwcdeccKgwchK
    KhijcbdbKcdewKKdcdecdKKdbhK
    KhjhaacbKcddddddcdeeccdcbhK
   KihjhKaabKcdeeddcddedbcbbhK
   KihjhKwoKicddddddccbaadcbhK
  KhijhhKogKibbddddddddcccbhK
  KhijhiiKKhibcddcbbbaabbcbhK
 KhjijhhipqhhabcddccdddcbahihK
 KhijhhhpqrhKaabccddddcbahijhK
 KhijhKprrsKbaaabbccddcbKhijhK
KhjijhKrsrK1baaaaabbccaKqhiihK
KihjKprsstK3311111abb1KsrphhhK
KhjKtsrrrK554433222112KtsrphhK
KhKttssrK34455544333323KtsrKhhK
KKsttssqK23344444433222KrssqKKK
KtsrsrqppK1123344332233KqrsrrqKK
ssrsrrpqpK322111222334KpqqrsrrrqKK
srrsqpqrpqK4332223432KppqqqprrrssrKK
srrqqrsrpqK344333321KpqrrqprrqrsrrqqKK
rrqqrsqpqqpK2332211KpqrrqprrqqrssrrqqpK
""")

# Dutch Calloway
portrait(1, "prairie", "60302c 9c4936 ca6f43 e79758 ffc17a",
         "443042 705455 a17f6d d0b38a ffe0a6",
         "482936 803e32 b56438 e19447 ffc96d",
         "611f30 922835 b73b2c e85f2d fc923a", """


              KKKK     KKKK
           KKKttttKKKKKttssKK
          KtttsrrsttttssrrqrK
          KtsrrqqqrrrrrqqqrrqK
         KttsrqqpppqqqqqqrsrqK
         KtsrssrrrrrrrrrsrsrqqK
         KtsrssssssssrrrsrsrqpK
   KKK  KtsrsssssssrrrrrrrsrqqK   KKK
  KtssKKKtsrrrrrrrrrrrrrrrqpppKKKKttK
  KtstttKKK44443333222222211KttttssK
   KtssstttKKKKKKKKKKKKKKtttsssrrrK
    KrrsssstttttttsssssssrrrqqqqqK
     KpqqrrrrrrrrrrrrrrqqqqppppKK
      KKppppppppppppppppppphhKK
        KKbbcccabbbccccbaahilhK
        KheeddcbaacdddeedakljK
        KkKKKabbcahhhKKKbajklK
        KhKwKibcdaKKgwKccbjkkaK
        KcbcbbcddcbccbbccbjhcdK
        KhbbcbceddbddcccbbjcbjK
         KbccdeeeabccbddcbjcakK
         KbcbaabaabcceccabjjjK
        KhkllljkllllkccbabjjiK
       KhlllkkijjkkllljbabikjhK
       KkkjhhhaabhijklljbahkjjK
       KihabcbbbbbahjkkiiihijiK
       KhKbbccdcccbabhiihhhihK
      KqKahikkkjjjiihaabbbaahK
     KsqKhjkkkklkjjjihaaa1KKppK
     KsrqKjjjkkkjjiihhh11KpssrKK
    KtsqpKhijjjiihhhK122KptsrrqK
    KrrqpqKKhhhhhhKK2344KtsrrqqpqKK
   KsqpqqqK321111234444KtsrrrqppqqqKK
 KKtsttssrK22233344433KssrrrqppqqrrssKK
KtsrrqqqqrpK334443311KstttssssrrrssrrqqK
tsrrrrrrrsqpK2111221Krrrqqppppqrrsrrqqpp
srqqrsrrrqrrpK22211Krsrrqqpqrsrrqqqqpppp
rrqqrrqqrrrqpK1111Krsqrropqrsrrqqpppqqpp
""")

# Nell Hartigan
portrait(2, "canyon", "44202d 6e3135 904938 b86243 e18a53",
         "292134 41263d 653447 914447 ba5d43",
         "193347 1c5665 238585 52b9a1 99ddbe",
         "882d2e c34c29 e48521 ffbd35 ffe494", """
            KKKK  KKKK
         KKKkjjjKKkkjjKKKK
        KkhkjiiiiikjjijijiK
      KKkliiihjjihhiiijhhiKK
     KkhkjhihijkiihhhhhiijiiK
     KjlijihiihjhihijjjhiihiK
    KjkhhihhiijhkhihhihhhihhK
    KjijhihhihihhhKKKKKKKhiKK
     KhiihhihhKKKK5554443KKihK
    KKkihihKKK5555444433332KihK
    KjhhihK55554443333334443KhhK
     KihK55443333444555443222KhK
     KihK54334455443332211111KhK
     KihhK4454432211hhabbcccahKK
      KjihK4321hhcccdddeeeedcbhK
      KijhK21hkbdddeeeeeddeddcbK
       KjhhKijbdddeedddeeddccbbK
       KhhihihdddhhKKcdeedcKKhbK
       KhabhhKdhKKhiibceddbhcbbK
        KcdcbhchhhhhhbcdecahhhcK
        KcbdbKchwwKgwdcdeccwKwcK
        KdccbKcdeKKeddcddccKedbK
        KdboKbcddedddcdeedddccbK
        KaKKKbcdeeeedcdeecbeedbK
       KwoKoKbbeddccccbbabcccbK
       KoKaKKbbcddcKaaaaaahbcbK
       KoKKKobbcccKwwwwwwKccbK
       KooKoKabcddcmmmmmaccbK
        KooKabcbdccdeeddccbK
         KKabbcbbccddddccbK
        KqpabbbbaaabbccbaK
       KtrqKbbbbbaaaaaaaKqK
      KstrppKbbccbbbbabKrrtKK
      KtsrrqpKbccccccbKqrsrsK
    KKtssrrrqpKbddccbKqrsrrtK
  KKsttssrrrrqK3bccbKqrsrrtstK
 KtsrrttssrqpqK5432KqrrrttsssrKK
KssrrrrtssrrrqK544KqrtsssrrrqqssKK
strrrqrrrssrrqK54KprssrrrqqqrrrsstKK
srrqqrsrrrpsrqK4KpssrrqqqrrrqqqrrrsrK
""")

# Tomas Reyes
portrait(3, "desert", "693036 a94c3b d57348 f09958 ffc574",
         "252335 413047 683d45 974c41 d26e45",
         "172f47 2e485f 486f84 72989a b1c9ac",
         "611b33 96243a ce3435 f75831 ff9258", """

                     KKKK
               KKKKKKkjhiK
         KKKKKKkllljjjhhihK
        KklkkkkkjjjijhiihhjKK
       KljikkkkjihiihhijjihikK
      KkhiihihiijkkjjihhhijjiKK
      KjijjKhhhijjjijjhiihiihhjK
       KijKhhiihhhhihhhhhhihhjhK
        KKhKhhhihihhhiiihhihhihK
         KKhKhbbccbbbijhhiihihhK
         KhhKcdeeeedccbbihhhhhiK
         KhiKddeeeeeeddccbbhiiiK
         KhhKdeedeeeddddccbhijhK
          KhidddddddeeeedccbhihK
          KhhKhhcddedcKhKKcbhihK
          KbhKKKbbccKKhijjjbKhhK
          KcdicdbdcbbcccccbbKaabK
          KcKKKKbdchKKKKKccbKbcdK
          KcwKwhcdcwKgwwwddbKbcaK
          KcdKdcddddKKddcdebKbaaK
          KbcdbdeecddddddccccaabK
          KabccdeedbcdeeeccabaK
         KhabbbaaaabccddccbbaK
         KhccbbabbbbacccccbaahK
         KhbcchhhhhhhbbhbaaahhK
         KhabchwwwwwKhhbhhaahhK
         KhiabccbaaabbaaahhhKbaK
         KhiibbbaaabbabhhhhKdcbaK
         KhhhihhhihhhihhhKddccbaK
         KhihjijjiihhhhKKcccccbbaK
          KhhhjihhhhKKbbcccccbaa21K
         K22KKKKKKabbcccccbaa1234KpqK
        K4432111bbbbbaa111234454KptsqK
       K5544333221112233445544KpqrssrrKK
     KKqK34455444445555443332Kpqrsrqprrs
   KKtsqK122334444433332111Kprsssrppqrrr
 KKtsrqprK322111111122334Kpsssrqqppqrrqq
KtrrrrppqK3332223334442Kpqrssrqppqrrqqqq
ssrrqprqqK234433333322Kqrrssropqrrrqrrrq
""")

# Ike Sandoval
portrait(4, "snow", "532534 8f3b32 b85b3a dc8046 ffad5d",
         "202031 2e2940 484053 75605a a97657",
         "172c48 234373 345f8d 528aaa 8bc5c6",
         "693128 a7542a dc8026 f9ab35 ffdf6a", """

              KKKKKKK
            KKttrrrqtKKKK
          KKtsttrqpKwwwwwKK
         KttrrssqpKwwwwwollK
        KssrrrsrqKwwwwwopollK
       KtsrrrsrqpKwwwwwpppolK
       KsrrrsrrqpKwwwoppspp2lK
      KtsrrrsrqqKwwoppsssssppK
      KsrrqsrqqqKwoooooooooooK
     KsrqqqrqqqpKssstttttttttKKK
     KrqqqrqqppKttttsssssrrrrsssKKK
     KqpprrppKKrssrrqqppppppqqrrrrsKK
     KpppppKKhhpppppphhhhiKKKKqqqrrsK
     KKKKhhihhihabbbccccccbbahKKKKKKK
      KhhjhhihKbbbcccdddddccbahK
      KhihhihhKdddcdddeeddddcbK
       KhhhihKhddeddccdeddccdcbK
       KhihhhKcKhhhihhcdedihhKbK
       KhhbcKKddiijjhhbdebjiicbK
       KhcddbKcdhKKKKcddedbKKKcK
       KhcbabKccdwgKwcdedcdgKwcK
       KhdbacKcddwKKdddeeddKKccK
        KbddbKcdeddedddeedddccbK
         KhbbKcbdbddbddeedcccbK
         KhhKbcdddddddcbabdcdbK
         KhhKbcdeedddddddcccbbK
         KhKabccbKchhhhhhcacbK
         KhKabbcddcwwwwwhccbbK
         KbaabbcddccdddcbbabK
        K3KbaabbcdddeeedcbbK
       K453KaabbbccddddccbK
      K4543KbaaabbbbbbbbaK
    KK54444KccbaaaaaaK21K
  KK54334443KccccbbbK43KpKK
 K5343333444KcccbbbK54KppoqKK
K543333334443KbbbaK454KqrrrssKK
44333443333432KaaK443KqrqqrsrqpKK
433433443333432KK433KqrqpqrqqrpqqKK
334333343233343K443KqqpqqqqrpqrrrqqKK
""")

if __name__ == "__main__":
    SHEET.save(Path(__file__).resolve().parents[1] / "src" / "art" / "rivals.png", optimize=True)
