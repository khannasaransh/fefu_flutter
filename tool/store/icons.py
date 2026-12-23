"""Draws the app icon options and writes the files each store and phone needs.

    python tool/store/icons.py

Needs Chrome and Pillow. Every option is drawn here as SVG: a background, a
foreground and a one-colour version, in a 1024 box. The foreground stays inside
the circle Android promises to show.
"""
import sys
from html import escape
from math import cos, pi, sin
from pathlib import Path

from PIL import Image

from chrome import shoot

ROOT = Path(__file__).resolve().parents[2]
OUT, TMP = ROOT / "store/icons", ROOT / "build/store/icons"

INK = "#45212f"


# -- Shapes -----------------------------------------------------------------
def slice_at(t):
    """Middle and half width of a lobe, as Mochi in lib/ui/lung_styles.dart."""
    z = abs(2 * t - 1)
    r = 65 * max(0, 1 - z * z) ** 0.39 * (0.67 + 0.58 * t)
    return max(50 + 29 * t, r + 1), r


def smooth(points):
    """A closed curve through [points]."""
    n = len(points)
    d = f"M{points[0][0]:.1f},{points[0][1]:.1f}"
    for i in range(n):
        p0, p1, p2, p3 = (points[(i + k - 1) % n] for k in range(4))
        c1 = [p1[k] + (p2[k] - p0[k]) / 6 for k in (0, 1)]
        c2 = [p2[k] - (p3[k] - p1[k]) / 6 for k in (0, 1)]
        d += "C" + " ".join(f"{x:.1f},{y:.1f}" for x, y in (c1, c2, p2))
    return d + "Z"


def lobe(side, cx, cy, k, steps=22):
    """Mochi's lobe, with the middle of the face at [cx], [cy]."""
    left, right = [], []
    for i in range(steps + 1):
        t = 0.5 - 0.5 * cos(pi * i / steps)
        x, r = slice_at(t)
        y = cy + (59 + 189 * t - 159) * k
        left.append((cx + side * (x - r) * k, y))
        right.append((cx + side * (x + r) * k, y))
    return smooth(left[1:-1] + right[::-1])


def pipe(cx, top, width, rings, step, cream="#ffdcc1", shade="#e99583"):
    """A windpipe made of [rings] soft rings."""
    out = ""
    for i in reversed(range(rings)):
        y = top + i * step
        out += (
            f'<rect x="{cx - width / 2:.1f}" y="{y:.1f}" width="{width}" '
            f'height="{step * 1.32:.1f}" rx="{step * 0.5:.1f}" fill="url(#pipe)"/>'
            f'<path d="M{cx - width * .42:.1f},{y + step:.1f}Q{cx},{y + step * 1.3:.1f} '
            f'{cx + width * .42:.1f},{y + step:.1f}" fill="none" stroke="{shade}" '
            f'stroke-width="{step * .15:.1f}" stroke-linecap="round" opacity=".75"/>'
        )
    return out + (
        f'<ellipse cx="{cx}" cy="{top + step * .22:.1f}" rx="{width / 2}" '
        f'ry="{width * .18:.1f}" fill="{cream}"/>'
        f'<ellipse cx="{cx}" cy="{top + step * .22:.1f}" rx="{width * .34:.1f}" '
        f'ry="{width * .1:.1f}" fill="{shade}"/>'
    )


def eye(x, y, rx, ry):
    return (
        f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{INK}"/>'
        f'<ellipse cx="{x}" cy="{y + ry * .46:.1f}" rx="{rx * .62:.1f}" '
        f'ry="{ry * .32:.1f}" fill="#834255"/>'
        f'<ellipse cx="{x - rx * .28:.1f}" cy="{y - ry * .4:.1f}" rx="{rx * .36:.1f}" '
        f'ry="{ry * .3:.1f}" fill="#fff"/>'
        f'<circle cx="{x + rx * .38:.1f}" cy="{y + ry * .2:.1f}" r="{rx * .16:.1f}" '
        'fill="#ffe7db"/>'
    )


def smile(x, y, w, h, tongue="#ff7185"):
    d = (
        f"M{x - w},{y}Q{x},{y + h * .16:.1f} {x + w},{y}"
        f"C{x + w * .95:.1f},{y + h * 1.33:.1f} {x - w * .95:.1f},{y + h * 1.33:.1f} "
        f"{x - w},{y}Z"
    )
    return (
        f'<clipPath id="mouth"><path d="{d}"/></clipPath><path d="{d}" fill="{INK}" '
        f'stroke="{INK}" stroke-width="{w * .12:.1f}" stroke-linejoin="round"/>'
        f'<ellipse cx="{x}" cy="{y + h * .98:.1f}" rx="{w * .72:.1f}" '
        f'ry="{h * .44:.1f}" fill="{tongue}" clip-path="url(#mouth)"/>'
    )


def line(d, width, colour=INK, extra=""):
    return (
        f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{width}" '
        f'stroke-linecap="round" stroke-linejoin="round" {extra}/>'
    )


def linear(name, stops, x2=0, y2=1):
    marks = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    return f'<linearGradient id="{name}" x1="0" y1="0" x2="{x2}" y2="{y2}">{marks}</linearGradient>'


BLEED = 'x="-256" y="-256" width="1536" height="1536"'
PIPE = linear(
    "pipe",
    [(0, "#e99583"), (.32, "#ffdcc1"), (.64, "#f8c2a6"), (1, "#e99583")],
    1, 0,
)


def plump(name, d, k, box):
    """A lobe with soft light from the upper left. [box] is its x, y, w, h."""
    x, y, w, h = box
    return (
        f'<clipPath id="{name}"><path d="{d}"/></clipPath>'
        f'<g clip-path="url(#{name})"><path d="{d}" fill="url(#skin)"/>'
        f'<path d="{d}" fill="none" stroke="#c23a68" stroke-width="{26 * k:.0f}" '
        f'opacity=".5" filter="url(#soft)" transform="translate({3 * k:.0f},{5 * k:.0f})"/>'
        f'<ellipse cx="{x + w * .4:.0f}" cy="{y + h * .27:.0f}" rx="{w * .4:.0f}" '
        f'ry="{h * .34:.0f}" fill="url(#glow)"/></g>'
    )


def soft(size):
    return (
        '<filter id="soft" x="-50%" y="-50%" width="200%" height="200%">'
        f'<feGaussianBlur stdDeviation="{size}"/></filter>'
    )


SKIN = linear("skin", [(0, "#ffb9b6"), (.5, "#ff8a9b"), (1, "#ea4f7a")]) + (
    '<radialGradient id="glow"><stop offset="0" stop-color="#ffe9df" stop-opacity=".85"/>'
    '<stop offset=".45" stop-color="#ffe0d8" stop-opacity=".45"/>'
    '<stop offset="1" stop-color="#ffd4cb" stop-opacity="0"/></radialGradient>'
)
SKY = linear("sky", [(0, "#36a9e3"), (.6, "#8fd3f4"), (1, "#c5eafb")])


def white_lungs(d_left, d_right, top, extra_holes=""):
    """The one-colour version: lobes with holes for the face."""
    return (
        f'<path fill-rule="evenodd" fill="#fff" d="{d_left}{d_right}{extra_holes}"/>{top}'
    )


def hole(x, y, rx, ry):
    return f"M{x - rx},{y}a{rx},{ry} 0 1 0 {2 * rx},0a{rx},{ry} 0 1 0 {-2 * rx},0Z"


# -- Options ----------------------------------------------------------------
def open_air():
    k, cx, cy = 2.95, 512, 560
    lobes = [lobe(s, cx, cy, k) for s in (-1, 1)]
    boxes = [(82, 265, 420, 555), (524, 265, 420, 555)]
    face = "".join(eye(cx + s * 128, 580, 50, 62) for s in (-1, 1))
    cheeks = "".join(
        f'<ellipse cx="{cx + s * 232}" cy="664" rx="56" ry="31" fill="#f33b68" opacity=".62"/>'
        for s in (-1, 1)
    )
    shine = "".join(
        f'<ellipse cx="{x}" cy="392" rx="19" ry="44" fill="#fff" opacity=".78" '
        f'transform="rotate({a} {x} 392)"/>'
        for x, a in ((322, 31), (632, 13))
    )
    branch = line("M512,330Q512,376 400,420M512,330Q512,376 624,420", 50, "#eba58f")
    clouds = "".join(
        f'<circle cx="{x}" cy="{y}" r="{r}"/>'
        for x, y, r in (
            (-120, 1000, 200), (90, 960, 130), (270, 1010, 150), (470, 1040, 170),
            (690, 1010, 160), (880, 950, 140), (1080, 990, 200), (512, 1230, 420),
            (0, 1230, 300), (1024, 1230, 300),
        )
    )
    cloud = (
        '<linearGradient id="cloud" gradientUnits="userSpaceOnUse" x1="0" y1="800" x2="0" '
        'y2="1100"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#a9dcf6"/>'
        "</linearGradient>"
    )
    back = (
        f'<defs>{SKY}{cloud}</defs><rect {BLEED} fill="url(#sky)"/>'
        f'<g fill="#d3eefc" transform="translate(70 -52)">{clouds}</g>'
        f'<g fill="url(#cloud)">{clouds}</g>'
    )
    front = (
        f"<defs>{SKIN}{PIPE}{soft(26)}</defs>{branch}{pipe(cx, 142, 104, 4, 44)}"
        + "".join(plump(f"l{i}", d, k, boxes[i]) for i, d in enumerate(lobes))
        + shine + cheeks + face + smile(cx, 640, 42, 50)
    )
    mono = white_lungs(
        *lobes,
        '<rect x="466" y="170" width="92" height="190" rx="34" fill="#fff"/>',
        "".join(hole(cx + s * 128, 580, 50, 62) for s in (-1, 1)),
    )
    return back, front, mono


def close_up():
    k, cx, cy = 5.7, 512, 610
    lobes = [lobe(s, cx, cy, k) for s in (-1, 1)]
    boxes = [(-330, 40, 820, 1070), (534, 40, 820, 1070)]
    face = "".join(eye(cx + s * 212, 566, 88, 110) for s in (-1, 1))
    cheeks = "".join(
        f'<ellipse cx="{cx + s * 372}" cy="722" rx="86" ry="50" fill="#f33b68" opacity=".6"/>'
        for s in (-1, 1)
    )
    shine = "".join(
        f'<ellipse cx="{x}" cy="{y}" rx="30" ry="72" fill="#fff" opacity=".8" '
        f'transform="rotate({a} {x} {y})"/>'
        for x, y, a in ((152, 292, 34), (700, 252, 14))
    )
    back = f'<defs>{linear("teal", [(0, "#0f5a50"), (1, "#0a3f39")])}</defs><rect {BLEED} fill="url(#teal)"/>'
    branch = line("M512,90Q512,190 300,260M512,90Q512,190 724,260", 100, "#eba58f")
    front = (
        f"<defs>{SKIN}{PIPE}{soft(50)}</defs>{branch}{pipe(cx, -190, 176, 5, 74)}"
        + "".join(plump(f"l{i}", d, k, boxes[i]) for i, d in enumerate(lobes))
        + shine + cheeks + face + smile(cx, 680, 78, 92)
    )
    small = [lobe(s, cx, 590, 2.9) for s in (-1, 1)]
    mono = white_lungs(
        *small,
        '<rect x="462" y="180" width="100" height="190" rx="36" fill="#fff"/>',
        "".join(hole(cx + s * 128, 580, 56, 70) for s in (-1, 1)),
    )
    return back, front, mono


def two_airs():
    k, cx, cy = 2.86, 512, 556
    left, right = (lobe(s, cx, cy, k) for s in (-1, 1))
    # The same cloud and the same ground, on a good day and a bad one.
    def cloud(x, colour):
        return (
            f'<g fill="{colour}"><circle cx="{x}" cy="188" r="50"/>'
            f'<circle cx="{x + 66}" cy="158" r="66"/><circle cx="{x + 136}" cy="190" r="48"/>'
            f'<rect x="{x - 50}" y="184" width="234" height="54" rx="27"/></g>'
        )

    towers = "".join(
        f'<rect x="{x}" y="{y}" width="{w}" height="{1300 - y}"/>'
        for x, y, w in (
            (512, 760, 60), (590, 820, 90), (700, 780, 80), (800, 690, 70), (886, 560, 40),
            (944, 500, 40), (870, 740, 190), (1080, 640, 90), (1180, 720, 120),
        )
    )
    specks = "".join(
        f'<circle cx="{x}" cy="{y}" r="{r}"/>'
        for x, y, r in ((650, 116, 10), (930, 330, 13), (600, 250, 8), (985, 420, 8))
    )
    back = (
        f'<rect {BLEED} fill="#8fd8f7"/>'
        '<path d="M-256,850C-60,760 200,770 512,880V1280H-256Z" fill="#7fd08c"/>'
        '<path d="M512,-256H1280V1280H512Z" fill="#cfae78"/>'
        f'<g fill="#a88558">{towers}</g>'
        f'<path d="M512,900H1280V1280H512Z" fill="#8c6c45"/><g fill="#8c6c45">{specks}</g>'
        + cloud(124, "#fff") + cloud(766, "#8c6c45")
    )
    soot = "".join(
        f'<circle cx="{x}" cy="{y}" r="{r}"/>'
        for x, y, r in (
            (640, 380, 32), (688, 408, 20), (730, 356, 15), (806, 740, 40), (746, 772, 22),
            (852, 690, 18), (640, 752, 16), (760, 470, 13),
        )
    )
    front = (
        line("M512,330Q512,376 400,420", 52, "#f3b79c")
        + line("M512,330Q512,376 624,420", 52, "#a98677")
        + '<path d="M512,160H486a26,26 0 0 0 -26,26V352H512Z" fill="#ffe3cf"/>'
        + '<path d="M512,160H538a26,26 0 0 1 26,26V352H512Z" fill="#c9a593"/>'
        + "".join(
            f'<rect x="460" y="{y}" width="52" height="16" fill="#f3b79c"/>'
            f'<rect x="512" y="{y}" width="52" height="16" fill="#a98677"/>'
            for y in (212, 266, 320)
        )
        + f'<path d="{left}" fill="#ff8398"/>'
        + f'<clipPath id="r"><path d="{right}"/></clipPath><path d="{right}" fill="#a08e96"/>'
        + f'<g clip-path="url(#r)" fill="#54434d">{soot}</g>'
        + '<ellipse cx="318" cy="394" rx="20" ry="48" fill="#fff" opacity=".7" transform="rotate(31 318 394)"/>'
        + '<ellipse cx="272" cy="672" rx="58" ry="32" fill="#ef3f6b" opacity=".75"/>'
        + f'<ellipse cx="380" cy="580" rx="54" ry="67" fill="{INK}"/><circle cx="364" cy="554" r="20" fill="#fff"/>'
        + f'<ellipse cx="644" cy="590" rx="54" ry="60" fill="{INK}"/><circle cx="628" cy="568" r="17" fill="#fff"/>'
        + line("M584,494Q640,462 704,512", 22)
        + line("M446,650Q478,712 512,684Q548,652 582,684", 24)
    )
    mono = white_lungs(
        left, right,
        '<rect x="462" y="160" width="100" height="192" rx="30" fill="#fff"/>',
        hole(380, 580, 54, 67) + hole(644, 590, 54, 60)
        + "".join(hole(x, y, r, r) for x, y, r in ((806, 740, 40), (680, 390, 26), (744, 772, 18))),
    )
    return back, front, mono


def new_leaf():
    # Each lung is a leaf, and its veins are the airways.
    blade = "M488,440C470,326 398,264 330,300C200,372 116,560 98,790Q96,816 122,818C190,834 252,836 326,822C432,800 494,716 494,600Z"
    veins = (
        "M512,392C478,470 392,570 190,752"
        "M430,520C428,602 414,664 380,724"
        "M392,560C340,556 292,560 246,584"
        "M318,646C318,690 308,728 288,764"
        "M440,506C426,452 398,408 362,378"
    )
    back = f'<defs>{linear("moss", [(0, "#17776a"), (1, "#0b4a42")])}</defs><rect {BLEED} fill="url(#moss)"/>'

    def both(draw):
        return draw + f'<g transform="translate(1024 0) scale(-1 1)">{draw}</g>'

    front = (
        f'<defs>{linear("leaf", [(0, "#d9f7b4"), (1, "#5fd39a")])}</defs>'
        + both(f'<path d="{blade}" fill="url(#leaf)"/>' + line(veins, 22, "#0f5a50"))
        + line("M512,400V196", 62, "#d9f7b4")
    )
    mono = (
        '<mask id="cut"><rect x="-256" y="-256" width="1536" height="1536" fill="#fff"/>'
        + both(line(veins, 26, "#000")) + "</mask>"
        + '<g mask="url(#cut)">' + both(f'<path d="{blade}" fill="#fff"/>') + "</g>"
        + line("M512,360V196", 62, "#fff")
    )
    return back, front, mono


def one_breath():
    # Two breaths of wind that curl up into lungs.
    curl = (
        "M470,172V404C470,446 440,452 414,424C378,384 330,376 288,424"
        "C204,522 142,640 152,742C162,828 262,842 350,812"
        "C440,780 482,700 450,628C420,566 332,570 308,630C292,676 322,712 362,702"
    )
    back = f'<defs>{linear("dawn", [(0, "#ff9a7b"), (1, "#ee4476")], .5)}</defs><rect {BLEED} fill="url(#dawn)"/>'

    def both(colour):
        d = line(curl, 54, colour)
        return d + f'<g transform="translate(1024 0) scale(-1 1)">{d}</g>'

    return back, both("#fff6ec"), both("#fff")


PIXELS = """
........KKK........
.......KCCCK.......
.......KSSSK.......
.......KCCCK.......
...KKK.KSSSK.KKK...
..KLLPKKCCCKKLLPK..
.KLHLPPKKKKKHLPPPK.
.KLHPPPPK.KLHPPPPK.
KLLPPPPPK.KLPPPPPDK
KLPPPWEPK.KPWEPPPDK
KLPPPEEPK.KPEEPPPDK
KPBBPEEPKKKPEEPBBDK
KPPPPPPPKTKPPPPPPDK
KPPPPPPPKKKPPPPPDDK
KDPPPPPDK.KPPPPPDDK
.KDDPPDDK.KDDPPDDK.
..KKKKKK...KKKKKK..
""".split()
COLOURS = {
    "K": "#2c2f45", "L": "#ffc3bc", "P": "#ff8597", "D": "#d9527c", "W": "#ffffff", "H": "#ffffff",
    "C": "#ffe9d2", "S": "#eba58f", "E": "#2c2f45", "B": "#f0447a", "T": "#ff5a75",
}


def pixel_pet():
    cell = 42
    x0, y0 = 512 - 19 * cell / 2, 512 - 17 * cell / 2 - 6

    def dots(pick, dx=0, dy=0):
        out = ""
        for y, row in enumerate(PIXELS):
            x = 0
            while x < len(row):
                colour, run = pick(row[x]), 1
                while colour and x + run < len(row) and pick(row[x + run]) == colour:
                    run += 1
                if colour:
                    # A hair of overlap, so no seams show between pixels.
                    out += (
                        f'<rect x="{x0 + (x + dx) * cell}" y="{y0 + (y + dy) * cell}" '
                        f'width="{run * cell + .6}" height="{cell + .6}" fill="{colour}"/>'
                    )
                x += run
        return f'<g shape-rendering="crispEdges">{out}</g>'

    grid = "".join(
        f"M{v},-256V1280M-256,{v}H1280" for v in range(512 - 21 * 42, 1290, 42)
    )
    back = (
        f'<rect {BLEED} fill="#bfe3c4"/>'
        f'<path d="{grid}" stroke="#a9d3b2" stroke-width="4" fill="none"/>'
    )
    shadow = dots(lambda c: None if c == "." else "#8fc3a0", 1, 1)
    front = shadow + dots(COLOURS.get)
    mono = dots(lambda c: None if c in ".EWT" else "#fff")
    return back, front, mono


OPTIONS = {
    "1-open-air": ("Open Air", open_air),
    "2-close-up": ("Close-up", close_up),
    "3-two-airs": ("Two Airs", two_airs),
    "4-new-leaf": ("New Leaf", new_leaf),
    "5-one-breath": ("One Breath", one_breath),
    "6-pixel-pet": ("Pixel Pet", pixel_pet),
}


def svg(body, box="0 0 1024 1024"):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}" width="1024" height="1024">{body}</svg>'


FRAME = "<!doctype html><style>*{margin:0}svg{display:block;width:100vw;height:100vh}</style>"
PLACES = {
    "full": (0, 0, 1536),
    "background": (0, 1536, 864),
    "foreground": (864, 1536, 864),
    "monochrome": (1728, 1536, 864),
}


def main(only):
    TMP.mkdir(parents=True, exist_ok=True)
    wide = "-256 -256 1536 1536"  # 108 dp around the 72 dp that shows
    jobs, todo = [], [k for k in OPTIONS if not only or k in only]
    for key in todo:
        back, front, mono = OPTIONS[key][1]()
        folder = OUT / key
        folder.mkdir(parents=True, exist_ok=True)
        full = svg(back + front)
        (folder / "icon.svg").write_text(full, encoding="utf-8")
        (folder / "monochrome.svg").write_text(svg(mono, wide), encoding="utf-8")
        # Frames keep the drawings' ids apart.
        frames = "".join(
            f'<iframe srcdoc="{escape(FRAME + drawing)}" style="left:{x}px;top:{y}px;'
            f'width:{size}px;height:{size}px"></iframe>'
            for drawing, (x, y, size) in zip(
                (full, svg(back, wide), svg(front, wide), svg(mono, wide)), PLACES.values()
            )
        )
        page = TMP / f"{key}.html"
        page.write_text(
            "<!doctype html><style>body{margin:0}iframe{position:absolute;border:0}</style>"
            + frames,
            encoding="utf-8",
        )
        jobs.append((page, TMP / f"{key}.png", 2592, 2400))
    shoot(jobs)

    for key in todo:
        folder = OUT / key
        shot = Image.open(TMP / f"{key}.png").convert("RGBA")
        cut = {
            part: shot.crop((x, y, x + size, y + size))
            for part, (x, y, size) in PLACES.items()
        }
        full = cut["full"]
        assert full.getchannel("A").getextrema() == (255, 255), f"{key} has holes"
        # Apple refuses transparency. Google asks for 32-bit, and rounds the
        # corners itself.
        full.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(
            folder / "app-store-1024.png", optimize=True
        )
        full.convert("RGBA").resize((512, 512), Image.LANCZOS).save(
            folder / "google-play-512.png", optimize=True
        )
        for part in ("background", "foreground", "monochrome"):
            cut[part].resize((432, 432), Image.LANCZOS).save(
                folder / f"android-{part}-432.png", optimize=True)


if __name__ == "__main__":
    main(sys.argv[1:])
