"""Makes the cube's pixel fonts, the simulator window's fonts and the picture as C arrays for LVGL.

Only needed when a letter, a size or the picture changes:
    python tools/make_assets.py [path to a new drawing.png]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "app" / "assets"
SIM = ROOT / "sim" / "assets"
LVGL = ROOT / "packages" / "lvgl" / "lvgl-9.6.1"
TEXT = LVGL / "tests/src/test_files/fonts/Montserrat-VariableFont.ttf"
ICON = LVGL / "scripts/generators/built_in_font/FontAwesome5-Solid+Brands+Regular.woff"

ASCII = [chr(c) for c in range(32, 127)] + ["°"]
ICONS = [chr(c) for c in (0xF00C, 0xF00D, 0xF011, 0xF021, 0xF04B, 0xF04C, 0xF053, 0xF071, 0xF0E7)]


def pack(pixels):
    """4 bits per pixel, no padding between rows."""
    v = [round(p / 17) for p in pixels]
    if len(v) % 2:
        v.append(0)
    return [(a << 4) | b for a, b in zip(v[::2], v[1::2])]


def font(name, size, weight, chars, icons=()):
    text = ImageFont.truetype(str(TEXT), size)
    text.set_variation_by_axes([weight])
    icon = ImageFont.truetype(str(ICON), size) if icons else None
    ascent, descent = text.getmetrics()
    digit = max(text.getlength(c) for c in "0123456789")
    data, glyphs = [], []
    for ch in sorted(set(chars) | set(icons)):
        f = icon if ch in icons else text
        l, t, r, b = f.getbbox(ch, anchor="ls")
        adv = f.getlength(ch)
        shift = 0
        if ch.isdigit():                      # equal widths, so the time doesn't jitter
            shift = (digit - adv) / 2
            adv = digit
        w, h = max(0, r - l), max(0, b - t)
        if w and h:
            im = Image.new("L", (w, h))
            ImageDraw.Draw(im).text((-l, -t), ch, font=f, fill=255, anchor="ls")
            bits = pack(im.tobytes())
        else:
            w = h = 0
            bits = []
        glyphs.append((ord(ch), len(data), round(adv * 16), w, h, round(l + shift) if w else 0, -b if h else 0))
        data += bits
    write(SIM / f"{name}.c", name, f"{size} px Montserrat, weight {weight}", data, glyphs, 4, ascent + descent, descent)


def write(path, name, about, data, glyphs, bpp, height, base):
    first = glyphs[0][0]
    with open(path, "w", newline="\n") as o:
        o.write(f"/* {about}. Made by tools/make_assets.py */\n#include \"lvgl.h\"\n\n")
        o.write("static const uint8_t bitmap[] = {\n")
        for i in range(0, len(data), 24):
            o.write("    " + ",".join(f"0x{b:02x}" for b in data[i:i + 24]) + ",\n")
        o.write("};\n\nstatic const lv_font_fmt_txt_glyph_dsc_t glyphs[] = {\n    {0},\n")
        for _, i, a, w, h, x, y in glyphs:
            o.write(f"    {{.bitmap_index = {i}, .adv_w = {a}, .box_w = {w}, .box_h = {h}, .ofs_x = {x}, .ofs_y = {y}}},\n")
        o.write("};\n\nstatic const uint16_t codes[] = {" + ",".join(str(g[0] - first) for g in glyphs) + "};\n")
        o.write(f"""
static const lv_font_fmt_txt_cmap_t cmap = {{
    .range_start = {first}, .range_length = {glyphs[-1][0] - first + 1}, .glyph_id_start = 1,
    .unicode_list = codes, .list_length = {len(glyphs)}, .type = LV_FONT_FMT_TXT_CMAP_SPARSE_TINY
}};

static const lv_font_fmt_txt_dsc_t dsc = {{
    .glyph_bitmap = bitmap, .glyph_dsc = glyphs, .cmaps = &cmap, .cmap_num = 1, .bpp = {bpp}
}};

const lv_font_t {name} = {{
    .get_glyph_dsc = lv_font_get_glyph_dsc_fmt_txt, .get_glyph_bitmap = lv_font_get_bitmap_fmt_txt,
    .line_height = {height}, .base_line = {base}, .static_bitmap = 1, .dsc = &dsc
}};
""")
    print(name, len(data), "bytes")


# The cube's own letters. Each mark is one pixel of the drawing and becomes a square block on the screen.
SMALL = {
    "A": ".###. #...# #...# ##### #...# #...# #...#", "B": "####. #...# #...# ####. #...# #...# ####.",
    "C": ".###. #...# #.... #.... #.... #...# .###.", "D": "####. #...# #...# #...# #...# #...# ####.",
    "E": "##### #.... #.... ####. #.... #.... #####", "F": "##### #.... #.... ####. #.... #.... #....",
    "G": ".###. #...# #.... #.### #...# #...# .###.", "H": "#...# #...# #...# ##### #...# #...# #...#",
    "I": "### .#. .#. .#. .#. .#. ###", "J": "..### ....# ....# ....# #...# #...# .###.",
    "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#", "L": "#.... #.... #.... #.... #.... #.... #####",
    "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#", "N": "#...# ##..# ##..# #.#.# #..## #..## #...#",
    "O": ".###. #...# #...# #...# #...# #...# .###.", "P": "####. #...# #...# ####. #.... #.... #....",
    "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#", "R": "####. #...# #...# ####. #.#.. #..#. #...#",
    "S": ".#### #.... #.... .###. ....# ....# ####.", "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "U": "#...# #...# #...# #...# #...# #...# .###.", "V": "#...# #...# #...# #...# #...# .#.#. ..#..",
    "W": "#...# #...# #...# #.#.# #.#.# ##.## #...#", "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
    "Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..", "Z": "##### ....# ...#. ..#.. .#... #.... #####",
    "0": ".###. #...# #...# #...# #...# #...# .###.", "1": "..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.",
    "2": ".###. #...# ....# .###. #.... #.... #####", "3": ".###. #...# ....# ..##. ....# #...# .###.",
    "4": "#...# #...# #...# ##### ....# ....# ....#", "5": "##### #.... #.... ####. ....# ....# ####.",
    "6": ".###. #.... #.... ####. #...# #...# .###.", "7": "##### ....# ....# ...#. ..#.. ..#.. ..#..",
    "8": ".###. #...# #...# .###. #...# #...# .###.", "9": ".###. #...# #...# .#### ....# ....# .###.",
    " ": "... ... ... ... ... ... ...", "'": "# # . . . . .", ".": ". . . . . . #", "-": "... ... ... ### ... ... ...",
    "+": "..... ..#.. ..#.. ##### ..#.. ..#.. .....", ":": ". . # . # . .", "?": ".###. #...# ....# ..##. ..#.. ..... ..#..",
    "%": "##..# ##..# ...#. ..#.. .#... #..## #..##",
    "\uf00c": "....... ......# .....## #...##. ##.##.. .###... ..#....",      # check
    "\uf00d": "#...# ##.## .###. ..#.. .###. ##.## #...#",                    # cross
    "\uf0e7": "...## ..##. .##.. ##### ..##. .##.. ##...",                    # charging
    "\uf077": "....... ...#... ..###.. .#####. ####### ....... .......",      # up
    "\uf078": "....... ....... ####### .#####. ..###.. ...#... .......",      # down
    "\uf185": "...#... .#...#. ..###.. #.###.# ..###.. .#...#. ...#...",      # brightness
    "\uf028": "...#..... ..##...#. ####.#..# ####..#.# ####.#..# ..##...#. ...#.....",    # sound
    "\uf0f3": "..#...#.. #.#.#.#.# #.#.#.#.# #.#.#.#.# #.#.#.#.# #.#.#.#.# ..#...#..",  # vibration
}
# Only for the time and the battery percentage. The strokes meet at full corners, which are then stepped.
LARGE = {
    "0": "##### #...# #...# #...# #...# #...# #...# #####", "1": "###.. ..#.. ..#.. ..#.. ..#.. ..#.. ..#.. #####",
    "2": "##### ....# ....# ....# ##### #.... #.... #####", "3": "##### ....# ....# .#### ....# ....# ....# #####",
    "4": "#...# #...# #...# #...# ##### ....# ....# ....#", "5": "##### #.... #.... ##### ....# ....# ....# #####",
    "6": "##### #.... #.... ##### #...# #...# #...# #####", "7": "##### ....# ....# ....# ....# ....# ....# ....#",
    "8": "##### #...# #...# ##### #...# #...# #...# #####", "9": "##### #...# #...# #...# ##### ....# ....# #####",
    ":": ". . # . . # . .",
    "%": "#...# ....# ...#. ..#.. ..#.. .#... #.... #...#",
}


def notch(rows):
    """Doubles the drawing and takes a small step out of every outside corner, like the edges of the case."""
    h, w = len(rows), len(rows[0])
    on = lambda x, y: 0 <= x < w and 0 <= y < h and rows[y][x] == "#"
    out = []
    for y in range(h * 2):
        line = ""
        for x in range(w * 2):
            cx, cy, dx, dy = x // 2, y // 2, x % 2 * 2 - 1, y % 2 * 2 - 1
            outside = not on(cx + dx, cy) and not on(cx, cy + dy)
            joined = sum((on(cx - 1, cy), on(cx + 1, cy), on(cx, cy - 1), on(cx, cy + 1)))
            line += "#" if on(cx, cy) and not (outside and joined == 2) else "."
        out.append(line)
    return out


def pixels(name, drawing, block, fine=False):
    """block is the size on the screen of one pixel of the drawing."""
    data, glyphs = [], []
    height = len(drawing["0"].split())
    for ch in sorted(drawing):
        rows = drawing[ch].split()
        assert len(rows) == height and len({len(r) for r in rows}) == 1, ch
        w, h, k = len(rows[0]) * block, height * block, block
        if fine:
            rows, k = notch(rows), block // 2
        bits = "".join("".join(("1" if c == "#" else "0") * k for c in r) * k for r in rows)
        bits += "0" * (-len(bits) % 8)
        glyphs.append((ord(ch), len(data), (w + block) * 16, w, h, 0, 0))
        data += [int(bits[i:i + 8], 2) for i in range(0, len(bits), 8)]
    write(OUT / f"{name}.c", name, f"Pixel letters, {block} px blocks", data, glyphs, 1, height * block, 0)


def picture(source, size=400):
    im = Image.open(source).convert("L")
    lo, hi = im.getextrema()
    im = im.point(lambda p: 255 if p > (lo + hi) / 2 else 0)
    im = im.crop(im.getbbox())
    k = size / max(im.size)
    big = im.resize((round(im.width * k * 4), round(im.height * k * 4)), Image.LANCZOS)
    big = big.filter(ImageFilter.GaussianBlur(7)).point(lambda p: 255 if p > 118 else 0)
    im = big.resize((big.width // 4, big.height // 4), Image.LANCZOS)
    im = im.crop((0, 0, im.width // 2 * 2, im.height // 2 * 2))
    data = im.tobytes()          # one byte per pixel, so the STM32 can draw it straight from flash
    with open(OUT / "picture.c", "w", newline="\n") as o:
        o.write('/* The drawing on the back of the board. Made by tools/make_assets.py */\n#include "lvgl.h"\n\nstatic const uint8_t pixels[] = {\n')
        for i in range(0, len(data), 24):
            o.write("    " + ",".join(f"0x{b:02x}" for b in data[i:i + 24]) + ",\n")
        o.write(f"""}};

const lv_image_dsc_t picture = {{
    .header = {{.magic = LV_IMAGE_HEADER_MAGIC, .cf = LV_COLOR_FORMAT_A8, .w = {im.width}, .h = {im.height}, .stride = {im.width}}},
    .data_size = sizeof(pixels), .data = pixels
}};
""")
    print("picture", im.size, len(data), "bytes")


if __name__ == "__main__":
    pixels("font_small", SMALL, 4)
    pixels("font_medium", SMALL, 6)
    pixels("font_number", {c: LARGE[c] for c in "0123456789%"}, 10, fine=True)
    pixels("font_clock", {c: LARGE[c] for c in "0123456789:"}, 16, fine=True)
    font("font_text", 22, 500, ASCII, ICONS)      # these two are for the simulator's window
    font("font_title", 30, 600, ASCII, ICONS)
    if len(sys.argv) > 1:
        picture(sys.argv[1])
