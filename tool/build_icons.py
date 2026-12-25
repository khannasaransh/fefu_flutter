"""Puts the chosen icon into every platform, with the start-up pictures.

    python tool/build_icons.py

Needs Chrome and Pillow. The drawing itself is one of the options in
tool/store/icons.py, so the app and the stores always show the same one. To
change the icon, change CHOSEN; don't edit the pictures. The one-colour version
is only made from filled paths and rounded boxes, as in the first three options.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tool/store"))

from PIL import Image, ImageChops, ImageDraw  # noqa: E402

from chrome import shoot  # noqa: E402
from icons import FRAME, OPTIONS, svg  # noqa: E402

CHOSEN = "1-open-air"
TMP = ROOT / "build/icons"
RES = ROOT / "android/app/src/main/res"
APPLE = "Runner/Assets.xcassets"
SIZE = 2048

# 108 dp around the 72 dp that shows. Android only promises the middle 66.
WIDE = "-256 -256 1536 1536"
# Web icons promise the middle 80%, so they need less room around the lung.
MASKABLE = "-75 -75 1174 1174"


def render():
    """Every layer once, large. The sizes below are made from these."""
    back, front, mono = OPTIONS[CHOSEN][1]()
    layers = {
        "full": svg(back + front),
        "maskable": svg(back + front, MASKABLE),
        "background": svg(back, WIDE),
        "foreground": svg(front, WIDE),
        "lung": svg(front),
    }
    TMP.mkdir(parents=True, exist_ok=True)
    jobs = []
    for name, drawing in layers.items():
        page = TMP / f"{name}.html"
        page.write_text(FRAME + drawing, encoding="utf-8")
        jobs.append((page, TMP / f"{name}.png", SIZE, SIZE))
    shoot(jobs)
    pictures = {n: Image.open(TMP / f"{n}.png").convert("RGBA") for n in layers}
    for name in ("full", "maskable", "background"):
        assert pictures[name].getchannel("A").getextrema() == (255, 255), name
    lung = pictures["lung"]
    pictures["lung"] = lung.crop(lung.getbbox())
    return pictures, mono


def write(path, picture):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    picture.save(path, optimize=True)


def scaled(picture, size):
    return picture.resize((size, size), Image.LANCZOS)


def opaque(picture, size):
    """Without transparency, which the App Store insists on."""
    return scaled(picture.convert("RGB"), size)


def rounded(picture, size, radius=0.2, inset=0.0):
    """With its own rounded corners, for places that cut none. Both numbers
    are parts of [size]."""
    room = round(SIZE * inset)
    inner = scaled(picture, SIZE - 2 * room)
    shape = Image.new("L", inner.size)
    ImageDraw.Draw(shape).rounded_rectangle(
        (0, 0, inner.width - 1, inner.height - 1), SIZE * radius, fill=255
    )
    out = Image.new("RGBA", (SIZE, SIZE))
    inner.putalpha(ImageChops.multiply(inner.getchannel("A"), shape))
    out.paste(inner, (room, room))
    return scaled(out, size)


def alone(lung, width, height, fill=0.8):
    """The lung without its sky, on the app's own background while it starts."""
    k = min(width, height) * fill / max(lung.size)
    small = lung.resize((round(lung.width * k), round(lung.height * k)), Image.LANCZOS)
    out = Image.new("RGBA", (width, height))
    out.paste(small, ((width - small.width) // 2, (height - small.height) // 2))
    return out


def vector(mono, dp, left, top, size):
    """The one-colour drawing as Android's own format, for the notification
    bar and for themed icons."""
    shapes = []
    for tag, inside in re.findall(r"<(path|rect)\s([^>]*?)/?>", mono):
        at = dict(re.findall(r'([\w-]+)="([^"]*)"', inside))
        if tag == "rect":
            x, y, w, h, r = (float(at[n]) for n in ("x", "y", "width", "height", "rx"))
            at["d"] = (
                f"M{x + r:g},{y:g}h{w - 2 * r:g}a{r:g},{r:g} 0,0 1 {r:g},{r:g}"
                f"v{h - 2 * r:g}a{r:g},{r:g} 0,0 1 {-r:g},{r:g}h{2 * r - w:g}"
                f"a{r:g},{r:g} 0,0 1 {-r:g},{-r:g}v{2 * r - h:g}"
                f"a{r:g},{r:g} 0,0 1 {r:g},{-r:g}Z"
            )
        rule = "evenOdd" if at.get("fill-rule") == "evenodd" else "nonZero"
        shapes.append(
            "        <path\n"
            '            android:fillColor="#FFFFFFFF"\n'
            f'            android:fillType="{rule}"\n'
            f'            android:pathData="{at["d"]}" />\n'
        )
    assert len(shapes) == len(re.findall(r"<\w", mono)), "a shape is not drawn"
    return (
        "<!-- Written by tool/build_icons.py. -->\n"
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{dp}dp"\n'
        f'    android:height="{dp}dp"\n'
        f'    android:viewportWidth="{size:g}"\n'
        f'    android:viewportHeight="{size:g}">\n'
        "    <group\n"
        f'        android:translateX="{-left:g}"\n'
        f'        android:translateY="{-top:g}">\n'
        f"{''.join(shapes)}"
        "    </group>\n"
        "</vector>\n"
    )


def main():
    pictures, mono = render()
    full, lung = pictures["full"], pictures["lung"]

    write("assets/icon.png", rounded(full, 256))

    for name, k in (("m", 1), ("h", 1.5), ("xh", 2), ("xxh", 3), ("xxxh", 4)):
        mipmap, px = RES / f"mipmap-{name}dpi", lambda dp: round(dp * k)
        write(mipmap / "ic_launcher.png", rounded(full, px(48), inset=0.04))
        for layer in ("background", "foreground"):
            write(mipmap / f"ic_launcher_{layer}.png", scaled(pictures[layer], px(108)))
        write(
            RES / f"drawable-{name}dpi/launch_lung.png", alone(lung, px(144), px(144))
        )
    # The notification bar shows it at 24 dp, so there it fills the square.
    for name, dp, box in (
        ("ic_launcher_monochrome", 108, (-256, -256, 1536)),
        ("ic_notification", 24, (76, 62, 872)),
    ):
        (RES / f"drawable/{name}.xml").write_text(
            vector(mono, dp, *box), encoding="utf-8", newline="\n"
        )

    # iPhone and iPad round the corners themselves.
    ios = Path("ios") / APPLE
    for points, scales in (
        ("20", (1, 2, 3)), ("29", (1, 2, 3)), ("40", (1, 2, 3)), ("60", (2, 3)),
        ("76", (1, 2)), ("83.5", (2,)), ("1024", (1,)),
    ):
        for s in scales:
            write(
                ios / f"AppIcon.appiconset/Icon-App-{points}x{points}@{s}x.png",
                opaque(full, round(float(points) * s)),
            )
    for suffix, s in (("", 1), ("@2x", 2), ("@3x", 3)):
        write(
            ios / f"LaunchImage.imageset/LaunchImage{suffix}.png",
            alone(lung, 168 * s, 185 * s),
        )

    # Mac icons carry their own rounded shape and margin.
    for size in (16, 32, 64, 128, 256, 512, 1024):
        write(
            Path("macos") / APPLE / f"AppIcon.appiconset/app_icon_{size}.png",
            rounded(full, size, radius=0.18, inset=0.098),
        )

    sizes = (16, 24, 32, 48, 64, 128, 256)
    icons = [rounded(full, size) for size in sizes]
    icons[-1].save(
        ROOT / "windows/runner/resources/app_icon.ico",
        sizes=[(size, size) for size in sizes],
        append_images=icons[:-1],
    )

    write("web/favicon.png", rounded(full, 64))
    for size in (192, 512):
        write(f"web/icons/Icon-{size}.png", rounded(full, size))
        write(
            f"web/icons/Icon-maskable-{size}.png", opaque(pictures["maskable"], size)
        )


if __name__ == "__main__":
    main()
