"""Frames the app's screens for Google Play and the App Store.

    flutter test tool/store/capture.dart
    python tool/store/build.py [play-phone | iphone | ipad | tablet-7 | tablet-10 | feature]

Needs Chrome and Pillow. The headlines are in Cooper Black, which comes with
Microsoft Office; without it they fall back to another font.
"""
import os
import random
import shutil
import sys
from pathlib import Path

from PIL import Image

from chrome import shoot

ROOT = Path(__file__).resolve().parents[2]
RAW, TMP, OUT = ROOT / "build/store/raw", ROOT / "build/store/pages", ROOT / "store"
FLUTTER = Path(os.environ.get("FLUTTER_ROOT") or Path(shutil.which("flutter")).parents[1])
FONTS = FLUTTER / "bin/cache/artifacts/material_fonts"

# name, headline, line below it, sky from top to bottom, ink
SHOTS = [
    ("healing", "Raise a lung that breathes your air",
     "It lives on the same air, and the same habits, as you.",
     ("#45b3ea", "#cdeefc"), "#0c2f40"),
    ("smog", "Air as bad as 6 cigarettes",
     "Fine-particle pollution as a rough cigarette count.",
     ("#c39d62", "#eedfc2"), "#38260c"),
    ("craving", "Get through a craving together",
     "One small thing to do, until it passes.",
     ("#ffc4b8", "#fff0ea"), "#4a1826"),
    ("week", "One small step a week",
     "Made for your habits, and easy to change.",
     ("#9fdcc4", "#e3f6ec"), "#0c3b34"),
    ("trends", "Cut down, and watch it heal",
     "Ten days pass for your lung every real day.",
     ("#ff9d86", "#ffe0cf"), "#4a1826"),
    ("city", "What if you lived elsewhere?",
     "Your own days, in the air of another city.",
     ("#b9c4f2", "#eceffd"), "#1d2550"),
    ("looks", "Six lungs to choose from",
     "And six places for them to live in.",
     ("#ffd66b", "#fff4cf"), "#3d2c05"),
    ("inside", "Look inside, in 3D",
     "Turn it, zoom in, and tap a part to see what it does.",
     ("#0a3a34", "#1c8071"), "#eafff6"),
]

# folder, canvas, capture, and its size in the app's own units
FORMATS = {
    "play-phone": ("google-play/phone", (1080, 1920), "phone", (390, 844)),
    "iphone": ("app-store/iphone-6.9", (1320, 2868), "iphone", (390, 844)),
    "ipad": ("app-store/ipad-13", (2064, 2752), "ipad", (1032, 1376)),
    "tablet-7": ("google-play/tablet-7", (1920, 1080), "tablet7", (960, 600)),
    "tablet-10": ("google-play/tablet-10", (2560, 1440), "tablet10", (1280, 800)),
}

# Apple wants store pictures that suit a four-year-old (guideline 2.3.8).
NOT_FOR_APPLE = {"craving"}

CSS = f"""
@font-face {{ font-family: R; font-weight: 500; src: url({(FONTS / 'roboto-medium.ttf').as_uri()}) }}
@font-face {{ font-family: R; font-weight: 700; src: url({(FONTS / 'roboto-bold.ttf').as_uri()}) }}
* {{ margin: 0; box-sizing: border-box }}
body {{ position: relative; overflow: hidden; font-family: R; font-weight: 500 }}
h1 {{ font: 400 1em/1.04 'Cooper Black', 'Arial Rounded MT Bold', Georgia, serif;
      letter-spacing: -.012em; text-wrap: balance }}
p {{ line-height: 1.32; text-wrap: balance }}
.a {{ position: absolute }}
.device {{ background: #10201d; box-shadow: 0 .02em 0 #ffffff55 inset }}
.screen {{ position: absolute; overflow: hidden }}
.screen img {{ display: block; width: 100% }}
.bar {{ position: absolute; display: flex; justify-content: space-between; align-items: center;
        font-weight: 700; color: #16211f }}
.bar svg {{ height: 1em; display: block }}
"""

STATUS = (
    '<svg viewBox="0 0 74 20" fill="#16211f"><rect x="0" y="12" width="4" height="7" rx="1"/>'
    '<rect x="6" y="9" width="4" height="10" rx="1"/><rect x="12" y="5" width="4" height="14" rx="1"/>'
    '<rect x="18" y="1" width="4" height="18" rx="1"/>'
    '<rect x="33" y="3" width="34" height="15" rx="4.5" fill="none" stroke="#16211f" stroke-width="2"/>'
    '<rect x="36" y="6" width="24" height="9" rx="2"/><rect x="69" y="8" width="3" height="5" rx="1.5"/></svg>'
)


def clouds(w, h, top, seed=4, opacity=1):
    """A bank of cloud along the bottom, [top] down the picture."""
    rng, dots = random.Random(seed), ""
    x = -0.05 * w
    while x < 1.05 * w:
        r = rng.uniform(.07, .13) * min(w, h) * 1.15
        dots += f'<circle cx="{x:.0f}" cy="{top * h + rng.uniform(.3, 1.1) * r:.0f}" r="{r:.0f}"/>'
        x += r * rng.uniform(.8, 1.15)
    fill = f'<rect y="{top * h + .11 * min(w, h):.0f}" width="{w}" height="{h}"/>'
    return (
        f'<svg class="a" style="left:0;top:0" width="{w}" height="{h}" fill="#fff" opacity="{opacity}">'
        f"{dots}{fill}</svg>"
    )


def specks(w, h, count, colour, seed=3, box=(0, 0, 1, 1), clear=None):
    """[clear] is left empty, so words stay readable."""
    rng, dots, unit = random.Random(seed), "", min(w, h) / 1000
    for _ in range(count):
        x, y = rng.uniform(box[0], box[2]), rng.uniform(box[1], box[3])
        if clear and clear[0] < x < clear[2] and clear[1] < y < clear[3]:
            continue
        dots += (
            f'<circle cx="{x * w:.0f}" cy="{y * h:.0f}" '
            f'r="{rng.uniform(2, 10) * unit:.1f}" opacity="{rng.uniform(.2, .6):.2f}"/>'
        )
    return (
        f'<svg class="a" style="left:0;top:0" width="{w}" height="{h}" fill="{colour}">{dots}</svg>'
    )


def photo(name):
    """Chrome would show a missing one as an empty screen."""
    path = RAW / f"{name}.png"
    if not path.exists():
        raise SystemExit(f"{path} is missing. Run: flutter test tool/store/capture.dart")
    return path.as_uri()


def fefu(mood, x, floor, size):
    """Standing on [floor], with [x] its middle. It fills 89% of its picture's
    width, and its feet are 85% of the way down."""
    return (
        f'<img class="a" src="{photo(f"fefu-{mood}")}" '
        f'style="width:{size:.0f}px;left:{x - size / 2:.0f}px;top:{floor - size * .85:.0f}px">'
    )


def device(shot, kind, units, x, y, width):
    """The app's screen in a plain frame that is no one's phone in particular."""
    tablet = units[0] > 500
    edge = width * (.022 if tablet else .026)
    inner = width - 2 * edge
    k = inner / units[0]  # one of the app's units, in pixels
    height = inner * units[1] / units[0] + 2 * edge
    radius = (24 if tablet else 44) * k
    high = 28 if tablet else 44
    bar = (
        f'<div class="bar" style="left:{(18 if tablet else 30) * k:.1f}px;'
        f'right:{(18 if tablet else 26) * k:.1f}px;top:0;height:{high * k:.1f}px;'
        f'font-size:{(12 if tablet else 15) * k:.1f}px"><span>9:41</span>{STATUS}</div>'
    )
    html = (
        f'<div class="a device" style="left:{x:.1f}px;top:{y:.1f}px;width:{width:.1f}px;'
        f'height:{height:.1f}px;border-radius:{radius + edge:.1f}px;'
        f'box-shadow:0 {30 * k:.0f}px {70 * k:.0f}px #0a1a1850">'
        f'<div class="screen" style="inset:{edge:.1f}px;border-radius:{radius:.1f}px">'
        f'<img src="{photo(f"{kind}-{shot}")}">{bar}</div></div>'
    )
    return html, height


def words(headline, line, ink, x, y, width, size, align="center"):
    return (
        f'<div class="a" style="left:{x:.0f}px;top:{y:.0f}px;width:{width:.0f}px;'
        f'text-align:{align};color:{ink};font-size:{size:.0f}px"><h1>{headline}</h1>'
        f'<p style="font-size:.4em;margin-top:.62em;opacity:.88">{line}</p></div>'
    )


def portrait(shot, headline, line, ink, w, h, kind, units):
    phone = units[0] < 500
    tall = h / w > 2
    size = w * (.098 if phone else .072)
    wide = w * (.84 if tall else .76 if phone else .8)
    left = (w - wide) / 2
    top = h * (.215 if tall else .245 if phone else .24)
    if shot in ("trends", "looks"):
        top += w * (.13 if phone else .115)
    back = front = ""
    text = words(headline, line, ink, w * .07, h * (.052 if tall else .045), w * .86, size)
    if shot == "healing":
        back = clouds(w, h, .66, 9, .5) + clouds(w, h, .8, 5)
    elif shot == "smog":
        back = specks(w, h, 130, "#5f411a", clear=(.08, .03, .92, .25))
        front = specks(w, h, 26, "#5f411a", 8, (0, .3, .13, 1)) + specks(
            w, h, 26, "#5f411a", 12, (.87, .3, 1, 1)
        )
    elif shot == "trends":
        for mood, at in (("sick", .24), ("uneasy", .5), ("happy", .76)):
            back += fefu(mood, w * at, top + 4, w * (.225 if phone else .17))
    elif shot == "looks":
        for look, at in (("fefu", .16), ("sprout", .33), ("duo", .5), ("nova", .67), ("frost", .84)):
            back += fefu(f"as-{look}", w * at, top + 4, w * (.19 if phone else .15))
    return back + text + device(shot, kind, units, left, top, wide)[0] + front


def landscape(shot, headline, line, ink, w, h, kind, units):
    wide, left = w * .635, w * .34
    height = device(shot, kind, units, 0, 0, wide)[1]
    top = (h - height) / 2
    text_top = h * .19
    back = front = ""
    if shot == "healing":
        back = clouds(w, h, .64, 9, .5) + clouds(w, h, .8, 5)
    elif shot == "smog":
        back = specks(w, h, 150, "#5f411a", clear=(.02, .16, .34, .56))
    elif shot == "week":
        front = fefu("content", w * .165, h * .93, w * .22)
    elif shot == "looks":
        for look, at in (("fefu", .075), ("sprout", .17), ("frost", .265)):
            front += fefu(f"as-{look}", w * at, h * .9, w * .1)
    elif shot == "trends":
        for mood, at, size in (("sick", .072, .092), ("uneasy", .165, .1), ("happy", .264, .108)):
            front += fefu(mood, w * at, h * .9, w * size)
    text = words(headline, line, ink, w * .035, text_top, w * .29, w * .0425, "left")
    return back + text + device(shot, kind, units, left, top, wide)[0] + front


def feature():
    w, h = 1024, 500
    sky = (
        '<div class="a" style="inset:0;background:linear-gradient(#45b3ea,#cdeefc)"></div>'
        '<div class="a" style="inset:0;background:linear-gradient(#b98f52,#ead7b2);'
        '-webkit-mask-image:linear-gradient(97deg,transparent 60%,#000 86%)"></div>'
    )
    return (
        sky
        + specks(w, h, 60, "#5f411a", 21, (.76, 0, 1, 1))
        + clouds(w, h, .74, 9, .5)
        + fefu("sad", 916, 436, 224)
        + fefu("happy", 626, 452, 430)
        + clouds(w, h, .86, 5)
        + '<div class="a" style="left:52px;top:118px;width:420px;color:#0c2f40">'
        '<h1 style="font-size:78px">FeFu</h1>'
        '<p style="font-size:29px;margin-top:14px;width:330px">The little lung that breathes your air</p></div>'
    )


def main(only):
    TMP.mkdir(parents=True, exist_ok=True)
    jobs = []

    def add(name, body, w, h, sky, out):
        page = TMP / f"{name}.html"
        page.write_text(
            f'<!doctype html><meta charset="utf-8"><style>{CSS}body{{width:{w}px;height:{h}px;'
            f"background:linear-gradient({sky[0]},{sky[1]})}}</style>{body}",
            encoding="utf-8",
        )
        jobs.append((page, out, w, h))

    for key, (folder, (w, h), kind, units) in FORMATS.items():
        if only and key not in only:
            continue
        draw = portrait if h > w else landscape
        shots = [
            s for s in SHOTS
            if not (folder.startswith("app-store") and s[0] in NOT_FOR_APPLE)
        ]
        for i, (shot, headline, line, sky, ink) in enumerate(shots):
            out = OUT / folder / f"{i + 1}-{shot}.png"
            body = draw(shot, headline, line, ink, w, h, kind, units)
            add(f"{key}-{shot}", body, w, h, sky, out)
    if not only or "feature" in only:
        out = OUT / "google-play/feature-graphic-1024x500.png"
        add("feature", feature(), 1024, 500, ("#fff", "#fff"), out)
    # A picture that is no longer made must not be uploaded by mistake. The
    # graphic for the top of the page has a folder to itself.
    for folder in {out.parent for _, out, _, _ in jobs if out.parent != OUT / "google-play"}:
        for old in folder.glob("*.png"):
            old.unlink()
    shoot(jobs)
    # Neither store takes transparency here.
    for _, out, w, h in jobs:
        image = Image.open(out)
        assert image.size == (w, h), f"{out} is {image.size}"
        assert image.convert("RGBA").getchannel("A").getextrema() == (255, 255), out
        image.convert("RGB").save(out, optimize=True)


if __name__ == "__main__":
    main(sys.argv[1:])
