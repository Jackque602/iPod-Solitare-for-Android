#!/usr/bin/env python3
"""Draw the iOS app icon.

The artwork is the same original spade the Android launcher uses
(app/src/main/res/drawable/ic_launcher_foreground.xml): a black spade on
white, drawn for this game and not derived from any Apple asset. Android
states it as a vector; iOS wants pixels, so the same path is sampled and
filled here.

The Android foreground keeps the spade small because an adaptive icon
masks a 108dp canvas down to a 72dp safe zone. iOS masks only the
corners, so the spade is scaled up to fill the square properly.

Run from anywhere:  python3 ios/Tools/make_app_icon.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

# The spade, copied verbatim from the Android vector's pathData and
# expressed as a start point plus cubic segments (control, control, end).
# Coordinates are in the vector's 108x108 viewport.
START = (54.0, 26.0)
SEGMENTS = [
    ((46.0, 38.0), (34.0, 46.0), (34.0, 57.0)),
    ((34.0, 64.0), (39.0, 69.0), (46.0, 69.0)),
    ((49.0, 69.0), (51.5, 68.0), (53.0, 66.5)),
    ((52.0, 72.0), (50.0, 76.0), (46.0, 80.0)),
    None,  # L62,80 - the straight base of the stem
    ((58.0, 76.0), (56.0, 72.0), (55.0, 66.5)),
    ((56.5, 68.0), (59.0, 69.0), (62.0, 69.0)),
    ((69.0, 69.0), (74.0, 64.0), (74.0, 57.0)),
    ((74.0, 46.0), (62.0, 38.0), (54.0, 26.0)),
]
LINE_TO = (62.0, 80.0)

# Bounding box of the path above, used to centre and scale it.
PATH_LEFT, PATH_RIGHT = 34.0, 74.0
PATH_TOP, PATH_BOTTOM = 26.0, 80.0

SIZE = 1024
# Fraction of the icon's height the spade spans. Apple's own icons leave
# roughly a fifth of the square clear on each side.
FILL = 0.58
SUPERSAMPLE = 4

BACKGROUND = (255, 255, 255, 255)
INK = (0, 0, 0, 255)


def cubic(p0, c1, c2, p3, steps=96):
    """Sample one cubic bezier, excluding its start point."""
    points = []
    for i in range(1, steps + 1):
        t = i / steps
        u = 1.0 - t
        x = u * u * u * p0[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t * t * t * p3[0]
        y = u * u * u * p0[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t * t * t * p3[1]
        points.append((x, y))
    return points


def spade_polygon():
    """The whole path flattened to a polygon in viewport coordinates."""
    points = [START]
    cursor = START
    for segment in SEGMENTS:
        if segment is None:
            points.append(LINE_TO)
            cursor = LINE_TO
            continue
        c1, c2, end = segment
        points.extend(cubic(cursor, c1, c2, end))
        cursor = end
    return points


def render(path):
    canvas = SIZE * SUPERSAMPLE
    image = Image.new("RGBA", (canvas, canvas), BACKGROUND)
    draw = ImageDraw.Draw(image)

    scale = (canvas * FILL) / (PATH_BOTTOM - PATH_TOP)
    width = (PATH_RIGHT - PATH_LEFT) * scale
    height = (PATH_BOTTOM - PATH_TOP) * scale
    offset_x = (canvas - width) / 2 - PATH_LEFT * scale
    offset_y = (canvas - height) / 2 - PATH_TOP * scale

    draw.polygon(
        [(x * scale + offset_x, y * scale + offset_y) for x, y in spade_polygon()],
        fill=INK,
    )

    # iOS icons must be fully opaque with square corners; the system
    # applies the rounded mask itself.
    image = image.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG", optimize=True)
    return path


if __name__ == "__main__":
    target = (
        Path(__file__).resolve().parents[1]
        / "App"
        / "Assets.xcassets"
        / "AppIcon.appiconset"
        / "icon-1024.png"
    )
    print("wrote", render(target))
