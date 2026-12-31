"""Builds the icon font and lib/core/view/app_icons.dart from Phosphor icons.

To add an icon, find its name at https://icon-sets.iconify.design/ph/, add it
to ICONS, and run this from the project folder:

    pip install fonttools
    python tool/build_icons.py

"-bold" icons are for actions and status, "-fill" icons for things such as
categories, tabs and cards. See "Icons" in DESIGN.md.
"""

import json
import re
import urllib.request

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

ICONS = """
airplane-tilt-fill arrow-down-left-bold arrow-left-bold arrow-up-right-bold
arrows-left-right-bold bank-fill bell-bold bell-fill briefcase-fill bus-fill
calculator-fill calendar-blank-bold camera-bold calendar-check-bold calendar-dots-fill
calendar-x-bold caret-left-bold caret-right-bold chart-bar-fill
chart-donut-fill chart-line-up-fill check-bold check-circle-bold
check-circle-fill circle-half-fill clock-bold coins-fill credit-card-fill
device-mobile-fill export-bold export-fill eye-bold eye-slash-bold
file-arrow-down-fill film-slate-fill first-aid-kit-fill flag-bold
folder-open-bold image-bold fork-knife-fill gear-six-fill gift-fill graduation-cap-fill
heart-fill house-fill info-bold magnifying-glass-bold minus-bold money-fill
paw-print-fill pencil-simple-bold piggy-bank-fill plus-bold receipt-fill
shapes-fill shopping-bag-bold shopping-bag-fill sign-out-bold
sliders-horizontal-bold squares-four-fill trash-bold trash-fill
trend-down-bold user-circle-fill user-fill wallet-fill warning-bold
warning-circle-bold warning-circle-fill warning-fill x-bold
""".split()

FAMILY = "AppIcons"
FONT_FILE = "assets/icons/AppIcons.ttf"
DART_FILE = "lib/core/view/app_icons.dart"
EM = 1024
FIRST_CODE = 0xE000


def download():
    icons = {}
    for start in range(0, len(ICONS), 40):
        names = ",".join(ICONS[start : start + 40])
        request = urllib.request.Request(
            f"https://api.iconify.design/ph.json?icons={names}",
            headers={"User-Agent": "icon-font-build"},
        )
        with urllib.request.urlopen(request) as response:
            data = json.load(response)
        assert data["width"] == data["height"] == 256
        for name, icon in data["icons"].items():
            icons[name] = icon["body"]
    missing = [name for name in ICONS if name not in icons]
    assert not missing, f"Not in Phosphor: {missing}"
    return icons


def glyph(name, body):
    # Only plain filled paths can be turned into a font glyph.
    paths = re.findall(r'<path fill="currentColor" d="([^"]+)"/>', body)
    rest = re.sub(r'<path fill="currentColor" d="[^"]+"/>', "", body)
    assert paths and not rest, f"Cannot convert {name}: {rest or body}"
    pen = TTGlyphPen(None)
    scale = EM / 256
    # SVG counts down from the top, and fonts count up from the bottom.
    flipped = TransformPen(
        Cu2QuPen(pen, max_err=1, reverse_direction=False),
        (scale, 0, 0, -scale, 0, EM),
    )
    for path in paths:
        parse_path(path, flipped)
    return pen.glyph()


def dart_name(name):
    first, *others = name.removesuffix("-bold").split("-")
    return first + "".join(word.capitalize() for word in others)


def main():
    names = sorted(ICONS)
    bodies = download()
    codes = {name: FIRST_CODE + i for i, name in enumerate(names)}

    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder([".notdef", *names])
    font.setupCharacterMap({code: name for name, code in codes.items()})
    glyphs = {name: glyph(name, bodies[name]) for name in names}
    font.setupGlyf({".notdef": TTGlyphPen(None).glyph(), **glyphs})
    table = font.font["glyf"]
    font.setupHorizontalMetrics(
        {
            name: (EM, getattr(table[name], "xMin", 0))
            for name in [".notdef", *names]
        }
    )
    font.setupHorizontalHeader(ascent=EM, descent=0)
    font.setupOS2(
        sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0,
        usWinAscent=EM, usWinDescent=0,
    )
    font.setupNameTable({"familyName": FAMILY, "styleName": "Regular"})
    font.setupPost()
    font.save(FONT_FILE)

    lines = [
        "// Made by tool/build_icons.py. Add icons there instead of here.",
        "",
        "import 'package:flutter/widgets.dart';",
        "",
        "/// The app's icons, from Phosphor. Names ending in `Fill` are solid.",
        "abstract final class AppIcons {",
        f"  static const _family = '{FAMILY}';",
        "",
    ]
    for name in names:
        lines.append(
            f"  static const {dart_name(name)} = "
            f"IconData(0x{codes[name]:x}, fontFamily: _family);"
        )
    lines += ["}", ""]
    with open(DART_FILE, "w", encoding="utf-8", newline="\n") as file:
        file.write("\n".join(lines))
    print(f"{len(names)} icons")


main()
