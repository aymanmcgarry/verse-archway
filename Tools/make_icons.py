"""Draws the app icon in the color of each style, and the small pictures of them inside the app. Cobalt is the approved icon and stays as it is.

Run: python3 Tools/make_icons.py
"""
import json
import pathlib

from PIL import Image, ImageDraw

ASSETS = pathlib.Path(__file__).parent.parent / "App/Assets.xcassets"
# Wall, three arches and the light, each from top to bottom.
COLORS = {
    "Coral": ["C8123F 860A2E", "E8234A A80F38", "FF5A3C E23030", "FFA24A FF7A3A", "FFFBEA FFDD9A"],
    "Olive": ["00574F 00302F", "007A68 005248", "12A884 007D66", "6FD69A 2FB489", "FDFFF0 D8F2A6"],
    "Night": ["121C6A 060A2E", "1F36B8 142478", "3458F0 2140C4", "7C8CFF 4A5CF0", "FFF3D6 FFA868"],
    "Rose": ["8A1070 4E0840", "BE2090 86106A", "F04CB0 C42A8C", "FF9CCB FF6CB4", "FFFBFD FFCFE4"],
    "Gold": ["B25200 703000", "DC7000 A84A00", "F89A1C E07A06", "FFC75A FFAE2A", "FFFEF4 FFEBA2"],
}
# Left, right and top of each arch in the approved icon.
ARCHES = [(162, 862, 146), (252, 772, 254), (342, 682, 362), (428, 596, 470)]
BIG = 4096


def fill(colors):
    """A gradient over the whole icon."""
    top, bottom = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in colors.split()]
    line = Image.new("RGB", (1, 1024))
    line.putdata([tuple(round(a + (b - a) * y / 1023) for a, b in zip(top, bottom)) for y in range(1024)])
    return line.resize((1024, 1024))


def save(folder, name, picture, contents):
    folder.mkdir(exist_ok=True)
    picture.save(folder / name, optimize=True)
    (folder / "Contents.json").write_text(json.dumps(contents) + "\n")


def small(style, picture):
    save(ASSETS / f"icon-{style}.imageset", "icon.png", picture.resize((360, 360), Image.LANCZOS),
         {"images": [{"filename": "icon.png", "idiom": "universal", "scale": "3x"}], "info": {"author": "xcode", "version": 1}})


small("Cobalt", Image.open(ASSETS / "AppIcon.appiconset/icon.png"))
for style, colors in COLORS.items():
    icon = fill(colors[0])
    for (left, right, top), arch in zip(ARCHES, colors[1:]):
        shape, k = Image.new("L", (BIG, BIG)), BIG // 1024
        draw, r = ImageDraw.Draw(shape), (right - left) / 2
        draw.ellipse((left * k, top * k, right * k, (top + 2 * r) * k), fill=255)
        draw.rectangle((left * k, (top + r) * k, right * k, BIG), fill=255)
        icon.paste(fill(arch), mask=shape.resize((1024, 1024), Image.LANCZOS))
    save(ASSETS / f"Icon{style}.appiconset", "icon.png", icon,
         {"images": [{"filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}})
    small(style, icon)
