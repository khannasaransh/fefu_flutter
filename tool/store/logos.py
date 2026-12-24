"""Draws the FeFu logo options: a symbol, the name beside it, and an overview.

    python tool/store/logos.py

Needs Chrome and Pillow. The letters are drawn here, so no font licence applies.
"""
import sys
from pathlib import Path

from chrome import shoot
from icons import lobe

ROOT = Path(__file__).resolve().parents[2]
OUT, TMP = ROOT / "store/logos", ROOT / "build/store/logos"


class Ink:
    """The colours of one version. [paper] is what shows through the holes."""

    def __init__(self, text, main, second, paper, extra=None):
        self.text, self.main, self.second, self.paper = text, main, second, paper
        self.extra = extra or second


def stroke(d, w, c, extra=""):
    return (
        f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" '
        f'stroke-linecap="round" stroke-linejoin="round" {extra}/>'
    )


def at(x, y, body, k=1):
    return f'<g transform="translate({x} {y}) scale({k})">{body}</g>'


def dot(x, y, r, c, ry=None):
    return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{ry or r}" fill="{c}"/>'


# -- Letters, standing on y = 0 ---------------------------------------------
def big_f(x, cap, arm, w, c, r=40):
    return stroke(
        f"M{x + arm},{-cap}H{x + r}Q{x},{-cap} {x},{-cap + r}V{-w / 2}"
        f"M{x},{-cap * .52:.0f}H{x + arm * .84:.0f}", w, c)


def small_e(x, r, w, c):
    cx, cy = x + r, -r - w / 2
    return stroke(f"M{cx - r},{cy}H{cx + r}", w * .74, c) + stroke(
        f"M{cx + r},{cy}A{r},{r} 0 1 0 {cx + r * .53:.1f},{cy + r * .85:.1f}", w, c)


def small_u(x, r, tall, w, c):
    y = -r - w / 2
    return stroke(f"M{x},{-tall}V{y}A{r},{r} 0 0 0 {x + 2 * r},{y}V{-tall}", w, c)


def name(c, w=54, last=None):
    """FeFu in even round strokes, 300 tall. Returns the drawing and its width."""
    body = (
        big_f(27, 273, 128, w, c) + small_e(216, 84, w, c)
        + big_f(474, 273, 128, w, c) + small_u(664, 74, 190, w, last or c)
    )
    return body, 839


# -- 1. Two halves: a syllable in each lung ---------------------------------
def halves(p):
    k = 3.1
    lungs = "".join(f'<path d="{lobe(s, 512, 560, k)}" fill="{c}"/>'
                    for s, c in ((-1, p.main), (1, p.second)))
    pipe = stroke("M512,178V310", 66, p.main) + stroke("M512,310Q512,366 420,410M512,310Q512,366 604,410", 46, p.main)
    left = big_f(0, 196, 92, 44, p.paper, 28) + small_e(134, 58, 42, p.paper)
    right = big_f(0, 196, 92, 44, p.paper, 28) + small_u(136, 52, 136, 44, p.paper)
    return pipe + lungs + at(200, 736, left) + at(588, 736, right)


def halves_name(p):
    return at(-79, -425, halves(p), .55), 406


# -- 2. Little u: the last letter is the lung -------------------------------
def pet_u(p, face=None):
    """A u with a face, 460 wide, standing on y = 0."""
    face = face or p.paper
    body = (
        f'<path d="M104,-392C168,-392 196,-346 198,-280V-236C198,-192 262,-192 262,-236V-280'
        f'C264,-346 292,-392 356,-392C430,-392 460,-290 460,-184C460,-60 372,0 230,0'
        f'C88,0 0,-60 0,-184C0,-290 30,-392 104,-392Z" fill="{p.main}"/>'
        + stroke("M230,-440V-262", 34, p.second)
    )
    eyes = "".join(dot(x, -214, 25, face, 32) for x in (118, 342))
    cheeks = "".join(dot(x, -142, 30, p.extra, 17) for x in (70, 390))
    return body + cheeks + eyes + stroke("M188,-126Q230,-78 272,-126", 20, face)


def little_u(p):
    return at(512 - 230 * 1.62, 868, pet_u(p), 1.62)


def little_u_name(p):
    w = 66
    body = big_f(33, 284, 136, w, p.text) + small_e(240, 88, w, p.text) + big_f(518, 284, 136, w, p.text)
    return body + at(706, 0, pet_u(p), .8), 1074


# -- 3. Twin F: two Fs back to back are the airways -------------------------
def twin_f(p):
    half = (
        f'<path d="{lobe(1, 512, 560, 3.1)}" fill="{p.main}"/>'
        + stroke("M604,730V452Q604,412 640,418L738,436M604,566L772,594", 48, p.paper)
    )
    pipe = stroke("M512,178V330", 60, p.second) + stroke("M512,320Q512,370 440,404M512,320Q512,370 584,404", 44, p.second)
    return pipe + half + f'<g transform="translate(1024 0) scale(-1 1)">{half}</g>'


# -- 4. Long breath: the name in one line -----------------------------------
F_LOOP = (
    "c62,-14 128,-150 128,-236c0,-62 -62,-62 -66,14V84c0,76 70,72 66,6"
    "c-4,-54 -34,-84 -62,-90"
)
SCRIPT = (
    "M0,0" + F_LOOP + "c70,6 166,-32 166,-94c0,-54 -92,-50 -92,28c0,82 88,88 150,60"
    "c20,-9 24,-2 26,6" + F_LOOP
    + "c60,6 104,-60 112,-122c-10,70 -8,122 40,122c50,0 78,-54 84,-122c-8,74 -4,122 44,122"
)


def long_breath(p):
    d = (
        "M150,610c150,-20 330,-230 330,-390c0,-110 -120,-104 -124,30V760"
        "c0,130 134,120 124,8c-8,-92 -60,-150 -110,-158"
        "c150,14 300,-10 420,-120c60,-60 20,-150 -56,-138c-62,12 -70,92 -14,104"
    )
    return stroke(d, 62, p.main)


def long_breath_name(p):
    curl = "c60,0 120,-40 176,-104c42,-52 4,-116 -52,-100c-44,14 -44,72 0,76"
    return at(24, -120, stroke(SCRIPT + curl, 34, p.main)), 1010


# -- 5. Pha: the Hindi letter of phephda ------------------------------------
def pha(p):
    return (
        stroke("M270,230V440C270,580 390,624 512,566", 82, p.main)
        + stroke("M512,486C550,396 680,366 752,430C826,500 800,626 716,676", 82, p.main)
        + stroke("M176,230H848M512,230V820", 82, p.second)
    )


# -- 6. Clear air: soot on one side, none on the other ----------------------
SPECKS = (
    (28, -262, 13), (74, -284, 9), (12, -190, 10), (46, -120, 12), (24, -58, 9),
    (30, -18, 10), (112, -258, 9), (150, -282, 11), (106, -150, 9), (-34, -236, 12),
    (-52, -150, 8), (-30, -84, 11), (-70, -60, 7), (-74, -262, 7), (-104, -190, 9),
)


def clear_air_name(p):
    soot = "".join(dot(x, y, r, p.paper if x > 0 else p.text) for x, y, r in SPECKS)
    return at(116, 0, name(p.text, 60, p.main)[0] + soot), 960


def clear_air(p):
    f = big_f(0, 560, 330, 150, p.main, 90)
    holes = "".join(
        dot(x, y, r, p.paper) for x, y, r in (
            (-36, -470, 22), (20, -540, 26), (-20, -390, 15), (30, -330, 26), (-30, -250, 20),
            (22, -180, 17), (-22, -90, 24), (34, -66, 12), (110, -590, 16), (96, -276, 15),
        )
    ) + "".join(
        dot(x, y, r, p.main) for x, y, r in (
            (-122, -500, 24), (-116, -360, 18), (-132, -210, 26), (-120, -90, 16),
            (-190, -430, 15), (-204, -290, 20), (-196, -130, 13), (-262, -370, 11), (-270, -210, 14),
        )
    )
    return at(440, 792, f + holes)


def beside(draw, box, last="main"):
    """The symbol to the left of the plain name. [box] is the symbol's x, y, w, h."""
    x, y, w, h = box

    def lockup(p):
        k = 380 / h
        word, wide = name(p.text)
        return at(-x * k, 40 - (y + h) * k, draw(p), k) + at(w * k + 70, 0, word), w * k + 70 + wide

    return lockup


# key: title, symbol, name, tile colour, symbol on tile, on light, on dark
NIGHT, DAY = "#10231f", "#ffffff"
OPTIONS = {
    "1-two-halves": (
        "Two halves", halves, halves_name, "#0f5a50",
        Ink("", "#ff8f9c", "#ffc2b0", "#0f3d37"),
        Ink("#123f39", "#f4718a", "#ff9f94", "#ffffff"),
        Ink("#fff3ea", "#ff8f9c", "#ffc2b0", NIGHT)),
    "2-little-u": (
        "Little u", little_u, little_u_name, "#8fd8f7",
        Ink("", "#ff7f95", "#f5b79c", "#45212f", "#f0476f"),
        Ink("#1b6f63", "#ff7f95", "#f0a78c", "#45212f", "#f0476f"),
        Ink("#d8f5e6", "#ff8d9f", "#f5b79c", "#3a1a27", "#f0476f")),
    "3-twin-f": (
        "Twin F", twin_f, beside(twin_f, (143, 148, 738, 680)), "#f25f7d",
        Ink("", "#fff4ea", "#ffd2c4", "#f25f7d"),
        Ink("#45212f", "#f25f7d", "#f9a08f", "#ffffff"),
        Ink("#fff3ea", "#ff8296", "#ffc2b0", NIGHT)),
    "4-long-breath": (
        "Long breath", long_breath, long_breath_name, "#1f7a6d",
        Ink("", "#eafff3", "", ""),
        Ink("", "#1f7a6d", "", ""),
        Ink("", "#8fe6c4", "", "")),
    "5-pha": (
        "Pha", pha, beside(pha, (135, 189, 754, 672)), "#ffd66b",
        Ink("", "#ef4f73", "#45212f", "#ffd66b"),
        Ink("#45212f", "#ef4f73", "#45212f", "#ffffff"),
        Ink("#fff3ea", "#ff7f95", "#ffd66b", NIGHT)),
    "6-clear-air": (
        "Clear air", clear_air, clear_air_name, "#2b6cb0",
        Ink("", "#ffffff", "", "#2b6cb0"),
        Ink("#25405c", "#2fa7dd", "", "#ffffff"),
        Ink("#e8f2fb", "#5cc4f2", "", NIGHT)),
}


# -- Second round: clean and modern. Flat, one main colour, real holes. ------
def cut(key, body, holes):
    """[body] with [holes] cut out of it, so any background shows through."""
    return (
        f'<mask id="{key}" maskUnits="userSpaceOnUse" x="-200" y="-500" width="1500" height="1600">'
        f'<rect x="-200" y="-500" width="1500" height="1600" fill="#fff"/>{holes}</mask>'
        f'<g mask="url(#{key})">{body}</g>'
    )


def flat(d, w, c):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="miter"/>'


def clean_name(c, w=46, last=True):
    """FeFu with flat ends, 300 tall. Without its u if not [last]."""
    h, r = w / 2, 88

    def f(x):
        return flat(f"M{x + 158},{h - 300}H{x + h}V0M{x + h},-146H{x + 138}", w, c)

    cx, cy = 200 + h + r, -r - h
    e = flat(f"M{cx - r},{cy}H{cx + r}", 38, c) + flat(
        f"M{cx + r},{cy + 19}V{cy}A{r},{r} 0 1 0 {cx + r * .62:.1f},{cy + r * .785:.1f}", w, c)
    x = 676 + h
    u = flat(f"M{x},{-2 * r - w}V{cy}A{r},{r} 0 0 0 {x + 2 * r},{cy}V{-2 * r - w}", w, c)
    return f(0) + e + f(466) + (u if last else ""), 676 + 2 * r + w


SIDE = "V690A112,112 0 0 1 364,802H322A112,112 0 0 1 210,690C210,500 286,300 398,300C446,300 476,346 476,420Z"


def pair(p, holes="", key="pair"):
    left = f'<path d="M476,420{SIDE}" fill="%s"/>'
    flip = '<g transform="translate(1024 0) scale(-1 1)">%s</g>'
    body = left % p.main + flip % (left % p.second)
    if holes:
        body = cut(key, body, holes + flip % holes)
    return body + stroke("M512,212V404", 40, p.text)


def clean_u(p):
    body = stroke("M350,332V530A162,162 0 0 0 674,530V332", 200, p.main)
    return cut("u", body, dot(350, 420, 36, "#000") + dot(674, 420, 36, "#000"))


def clean_u_name(p):
    k = 222 / 560
    return clean_name(p.text, last=False)[0] + at(672 - 250 * k, -792 * k, clean_u(p), k), 672 + 524 * k


def clean_f(p):
    return pair(p, flat("M318,502H428V716M344,602H428", 36, "#000"), "f")


def clean_eyes(p):
    smile = f'<path d="M464,588Q512,640 560,588" fill="none" stroke="{p.main}" stroke-width="26"/>'
    return pair(p, dot(392, 540, 36, "#000"), "eyes") + smile


def clean_beside(draw):
    def lockup(p):
        word, wide = clean_name(p.text)
        k = 372 / 612
        return at(-210 * k, 36 - 802 * k, draw(p), k) + at(604 * k + 74, 0, word), 604 * k + 74 + wide

    return lockup


CORAL, TEAL, DARK = "#ff6b7f", "#1f7a6d", "#14302b"
CLEAN = {
    "7-clean-u": (
        "Clean u", clean_u, clean_u_name, CORAL,
        Ink("", "#fff", "#fff", ""), Ink(DARK, CORAL, CORAL, ""), Ink("#fff", CORAL, CORAL, "")),
    "8-clean-pair": (
        "Clean pair", pair, clean_beside(pair), "#eef6f3",
        Ink(DARK, CORAL, TEAL, ""), Ink(DARK, CORAL, TEAL, ""), Ink("#fff", CORAL, "#5fcbb4", "")),
    "9-clean-f": (
        "Clean F", clean_f, clean_beside(clean_f), "#0f5a50",
        Ink("#fff", "#fff", "#fff", ""), Ink(TEAL, TEAL, TEAL, ""), Ink("#8fe6c4", "#8fe6c4", "#8fe6c4", "")),
    "10-clean-eyes": (
        "Clean eyes", clean_eyes, clean_beside(clean_eyes), "#c4e9fc",
        Ink(DARK, CORAL, CORAL, ""), Ink(DARK, CORAL, CORAL, ""), Ink("#fff", CORAL, CORAL, "")),
}
FIRST = dict(OPTIONS)
OPTIONS.update(CLEAN)


def tile(key, size=None):
    _, mark, _, colour, ink, _, _ = OPTIONS[key]
    size = f' width="{size}" height="{size}"' if size else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"{size}>'
        f'<rect width="1024" height="1024" fill="{colour}"/>{mark(ink)}</svg>'
    )


def lockup(key, ink):
    body, w = OPTIONS[key][2](ink)
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-30 -390 {w + 60:.0f} 450">{body}</svg>'
    )


CSS = """*{box-sizing:border-box;margin:0}body{background:#eceff0;font:600 26px 'Segoe UI',sans-serif;
color:#2a3a38;padding:36px;width:1800px}.r{display:flex;gap:20px;margin-bottom:24px;height:270px}
.t{width:270px}.t svg{width:270px;height:270px;border-radius:60px;display:block}.c{flex:1;border-radius:24px;
display:flex;align-items:center;justify-content:center}.c svg{width:88%;height:72%}
.s{width:150px;display:flex;flex-direction:column;gap:14px;align-items:center;justify-content:center}
.s svg{border-radius:22%}.n{width:46px;writing-mode:vertical-rl;transform:rotate(180deg);text-align:center}"""


def main(only):
    TMP.mkdir(parents=True, exist_ok=True)
    jobs, rows = [], {}
    for key, (title, _, _, _, _, light, dark) in OPTIONS.items():
        black = Ink("#000", "#000", "#000", "#fff", "#fff")
        page = "overview" if key in FIRST else "overview-clean"
        rows[page] = rows.get(page, "") + (
            f'<div class="r"><div class="n">{key.split("-")[0]}. {title}</div><div class="t">{tile(key)}</div>'
            f'<div class="c" style="background:{DAY}">{lockup(key, light)}</div>'
            f'<div class="c" style="background:{NIGHT}">{lockup(key, dark)}</div>'
            f'<div class="c" style="background:#fff">{lockup(key, black)}</div>'
            f'<div class="s">{tile(key, 96)}{tile(key, 48)}{tile(key, 28)}</div></div>'
        )
        if only and key not in only:
            continue
        folder = OUT / key
        folder.mkdir(parents=True, exist_ok=True)
        for part, drawing, w, h in (
            ("symbol", tile(key), 1024, 1024),
            ("name-on-light", lockup(key, light), 1600, 600),
            ("name-on-dark", lockup(key, dark), 1600, 600),
        ):
            (folder / f"{part}.svg").write_text(drawing, encoding="utf-8")
            page = TMP / f"{key}-{part}.html"
            page.write_text(
                "<!doctype html><style>*{margin:0}svg{display:block;width:100vw;height:100vh}"
                f"body{{background:{NIGHT if part.endswith('dark') else DAY}}}</style>{drawing}",
                encoding="utf-8")
            jobs.append((page, folder / f"{part}.png", w, h))
    for name_, body in rows.items():
        page = TMP / f"{name_}.html"
        page.write_text(f'<!doctype html><meta charset="utf-8"><style>{CSS}</style>{body}', encoding="utf-8")
        jobs.append((page, OUT / f"{name_}.png", 1800, 48 + 294 * body.count('class="r"')))
    shoot(jobs)


if __name__ == "__main__":
    main(sys.argv[1:])
