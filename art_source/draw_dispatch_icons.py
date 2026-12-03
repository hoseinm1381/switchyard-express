"""Rebuild the original illustrated dispatch icon family."""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "art" / "ui"
GOLD = "#f1d393"
EDGE = "#593c27"
LIGHT = "#fff1cb"


def line(draw, points, width=2):
    points = [(x * 4, y * 4) for x, y in points]
    draw.line(points, fill=EDGE, width=(width + 2) * 4, joint="curve")
    draw.line(points, fill=GOLD, width=width * 4, joint="curve")


def shape(draw, points, fill=GOLD):
    points = [(x * 4, y * 4) for x, y in points]
    draw.polygon(points, fill)
    draw.line(points + points[:1], fill=EDGE, width=5, joint="curve")


def dot(draw, x, y, radius, fill=GOLD):
    draw.ellipse(((x - radius) * 4, (y - radius) * 4, (x + radius) * 4, (y + radius) * 4),
                 fill=fill, outline=EDGE, width=5)


def icon(name):
    image = Image.new("RGBA", (96, 96))
    draw = ImageDraw.Draw(image)
    if name == "cargo":
        shape(draw, [(3, 8), (12, 3), (21, 8), (21, 17), (12, 22), (3, 17)])
        line(draw, [(3, 8), (12, 13), (21, 8)], 1)
        line(draw, [(12, 13), (12, 22)], 1)
        line(draw, [(8, 5), (17, 10)], 1)
    elif name == "passenger":
        dot(draw, 12, 7, 4)
        shape(draw, [(3, 20), (5, 14), (8, 12), (16, 12), (19, 14), (21, 20)])
    elif name == "signal":
        line(draw, [(12, 11), (12, 21)])
        line(draw, [(8, 21), (16, 21)])
        shape(draw, [(7, 4), (9, 2), (15, 2), (17, 4), (17, 13), (15, 15), (9, 15), (7, 13)], "#a99463")
        dot(draw, 12, 6, 2.5, "#e58d71")
        dot(draw, 12, 11, 2.5, "#cbd886")
    elif name == "clock":
        dot(draw, 12, 13, 8)
        dot(draw, 12, 13, 5.9, LIGHT)
        line(draw, [(12, 8), (12, 13), (16, 15)], 1)
        line(draw, [(10, 3), (14, 3)])
    elif name == "repair":
        line(draw, [(4, 20), (17, 7)], 4)
        shape(draw, [(13, 9), (12, 5), (16, 2), (17, 6), (20, 7), (22, 4), (22, 10), (17, 12)])
    elif name == "route":
        line(draw, [(4, 17), (11, 7), (20, 16)])
        line(draw, [(11, 7), (16, 4)], 1)
        for x, y in [(4, 17), (11, 7), (20, 16), (16, 4)]:
            dot(draw, x, y, 2.8)
    elif name == "play":
        shape(draw, [(6, 3), (21, 12), (6, 21)])
    elif name == "pause":
        for x in (6, 14):
            shape(draw, [(x, 4), (x + 4, 4), (x + 4, 20), (x, 20)])
    elif name == "speed":
        line(draw, [(4, 6), (10, 12), (4, 18)])
        line(draw, [(13, 6), (19, 12), (13, 18)])
    elif name == "emergency":
        shape(draw, [(8, 2), (16, 2), (22, 8), (22, 16), (16, 22), (8, 22), (2, 16), (2, 8)], "#f98e76")
        shape(draw, [(10, 6), (14, 6), (13, 14), (11, 14)], LIGHT)
        dot(draw, 12, 17, 1.5, LIGHT)
    elif name == "signal_hold":
        line(draw, [(4, 12), (20, 12)], 5)
    elif name == "reset":
        line(draw, [(5, 7), (10, 4), (16, 4), (21, 10), (20, 16), (15, 20), (9, 20), (5, 17)])
        shape(draw, [(4, 3), (4, 10), (11, 10)])
    path = OUT / ("dispatch_" + name + ".png")
    image.resize((72, 72), Image.Resampling.LANCZOS).save(path, optimize=True)
    return path


if __name__ == "__main__":
    for key in ("cargo", "passenger", "signal", "clock", "repair", "route", "play",
                "pause", "speed", "emergency", "signal_hold", "reset"):
        icon(key)
