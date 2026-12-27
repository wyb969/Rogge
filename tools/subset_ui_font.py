"""Build the bilingual HUD font with fonttools 4.61.1.

Download the upstream ZIP below and pass its path as the only argument.
Run again when adding translated copy. The release's OFL notices are also
embedded in the font, since Web exports omit loose text files by default.
"""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import sys
from zipfile import ZipFile

from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

SOURCE = ("https://github.com/TakWolf/fusion-pixel-font/releases/download/"
          "2026.11.10/fusion-pixel-font-12px-proportional-ttf-v2026.11.10.zip")
SHA256 = "aa6b4da3f80d95af45f41d74b37db0fa3a832d7f428adeb7234b4758d50bbae9"
ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "assest/fonts"
# Symbols used in the debug pager and stat comparisons that the source lacks.
SYMBOLS = {
    "‹": ["..#", ".#.", "#..", ".#.", "..#"],
    "›": ["#..", ".#.", "..#", ".#.", "#.."],
    "−": ["#####"],
    "≥": ["#....", ".##..", "...##", ".##..", "#....", ".....", "#####"],
}


def add_symbol(font, char, rows):
    pen = TTGlyphPen(None)
    for y, row in enumerate(rows):
        for x, value in enumerate(row):
            if value != "#":
                continue
            left = (x + 1) * 100
            base = (len(rows) // 2 - y + 4) * 100
            pen.moveTo((left, base))
            pen.lineTo((left, base + 100))
            pen.lineTo((left + 100, base + 100))
            pen.lineTo((left + 100, base))
            pen.closePath()
    name = f"uni{ord(char):04X}"
    font["glyf"][name] = pen.glyph()
    font["hmtx"][name] = ((len(rows[0]) + 2) * 100, 100)
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[ord(char)] = name


def main(path):
    data = Path(path).read_bytes()
    if sha256(data).hexdigest() != SHA256:
        raise ValueError(f"Expected the original archive from {SOURCE}")
    with ZipFile(BytesIO(data)) as archive:
        font = TTFont(BytesIO(archive.read("fusion-pixel-12px-proportional-zh_hans.ttf")),
                      recalcTimestamp=False)
        notices = "\n\n".join(archive.read(name).decode("utf-8")
                             for name in archive.namelist() if name.endswith(".txt"))
    chars = set(range(32, 127))
    for path in [ROOT / "locale/messages.csv", *ROOT.glob("script/*.gd"), *ROOT.glob("inner_demon/*.gd"),
                 *ROOT.glob("scenes/*.gd"), *ROOT.glob("scenes/*.tscn")]:
        chars.update(ord(c) for c in path.read_text(encoding="utf-8") if ord(c) > 32)
    options = subset.Options()
    options.name_IDs = ["*"]
    options.drop_tables += ["vhea", "vmtx", "GSUB", "GPOS"]
    sub = subset.Subsetter(options=options)
    sub.populate(unicodes=chars)
    sub.subset(font)
    for char, rows in SYMBOLS.items():
        add_symbol(font, char, rows)
    missing = chars - font.getBestCmap().keys()
    if missing:
        raise ValueError("Missing UI glyphs: " + "".join(map(chr, sorted(missing))))
    # Reserve space above and below the 12-pixel Chinese body and Latin descenders.
    font["hhea"].ascent = font["OS/2"].sTypoAscender = font["OS/2"].usWinAscent = 1100
    font["hhea"].descent = font["OS/2"].sTypoDescender = -250
    font["OS/2"].usWinDescent = 250
    names = font["name"]
    for row in names.names:
        value = {1:"Rogge Pixel", 3:"RoggePixel-Regular;2026.11.10",
                 4:"Rogge Pixel Regular", 6:"RoggePixel-Regular",
                 10:"UI subset derived from Fusion Pixel 12px Prop zh-Hans."}.get(row.nameID)
        if value:
            names.setName(value, row.nameID, row.platformID, row.platEncID, row.langID)
    names.setName(notices, 13, 3, 1, 1033)
    text = "\n".join(line.rstrip() for line in notices.splitlines()) + "\n"
    (DEST / "RoggePixel-OFL.txt").write_text(text, encoding="utf-8")
    font.save(DEST / "RoggePixel.ttf")
    print(f"Covered {len(chars)} characters in both locales.")


if __name__ == "__main__":
    main(sys.argv[1])
