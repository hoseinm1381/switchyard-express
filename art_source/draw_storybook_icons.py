"""Build the painted enamel button and result icons shipped with Switchyard Express."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "art/ui/storybook"
INK, GOLD, CREAM = "#443b31", "#f7b962", "#fff1c6"
TEAL, RED, PINK, BLUE, LEAF = "#6aaf99", "#e76e63", "#efa6a1", "#87bcc8", "#9cbb70"


def path(d, fill="none"):
    return f'<path d="{d}" fill="{fill}"/>'


def circle(x, y, radius, fill):
    return f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{fill}"/>'


def rect(x, y, w, h, radius, fill):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" fill="{fill}"/>'


def star(x, y, size, color):
    import math
    points = []
    for i in range(10):
        arm = size * (1 if i % 2 == 0 else .46)
        angle = math.pi * (i / 5 - .5)
        points.append(f"{x + math.cos(angle)*arm:.2f},{y + math.sin(angle)*arm:.2f}")
    return f'<polygon points="{" ".join(points)}" fill="{color}"/>'


def train(body=RED):
    return (path("M6 22h7l4 7 6-4V15h11v17h5l3 6H6Z", body)
            + path("M19 13h18v5H19zM8 15h9v6H8z", GOLD)
            + rect(26, 20, 5, 7, 1, CREAM) + circle(14, 38, 4, BLUE) + circle(31, 38, 4, BLUE)
            + path("M9 9q-3-3 1-5q4 0 5 5q2-3 5-2", CREAM))


def station():
    return (path("M8 21h32v20H8z", CREAM) + path("M4 22 24 7l20 15Z", RED)
            + rect(19, 26, 10, 15, 3, TEAL) + circle(24, 17, 3, GOLD)
            + rect(10, 28, 5, 6, 1, GOLD) + rect(33, 28, 5, 6, 1, GOLD))


def book():
    return path("M24 14Q15 7 5 11v24q11-4 19 3q8-7 19-3V11q-10-4-19 3Z", CREAM) + path("M24 15v22M10 17q6-1 10 2m-10 4q6-1 10 2m9-6q5-3 9-2m-9 8q5-3 9-2") + star(36, 10, 6, GOLD)


def clock():
    return (path("M19 6h10v6H19z", GOLD) + circle(24, 27, 16, RED) + circle(24, 27, 11, CREAM)
            + path("M24 19v8l6 4M13 40l-3 4m24-4 3 4"))


def signal():
    return rect(19, 4, 12, 24, 5, TEAL) + circle(25, 11, 3, RED) + circle(25, 21, 3, GOLD) + path("M25 28v13M15 42h20")


def route():
    return (path("M7 39Q14 28 23 29q10 0 11-11") + circle(7, 39, 4, GOLD)
            + path("M43 14c0 6-9 13-9 13s-9-7-9-13a9 9 0 1 1 18 0Z", RED) + circle(34, 14, 3, CREAM)
            + path("m15 18 5-6 4 5", TEAL))


def star_badge():
    return path("m15 28-3 15 11-5 10 5-3-15", RED) + circle(23, 19, 14, GOLD) + star(23, 19, 9, CREAM)


def duck():
    return (path("M29 25c-13 4-17-6-22-4 2 16 14 21 25 15 7-3 10-7 8-14-1-6-4-10-10-9-5 1-7 5-6 10Z", GOLD)
            + path("m38 20 8 3-8 4", RED) + path("M15 28q5 6 13 2") + circle(34, 19, 1.2, INK))


icons = {
    "board": train(), "route": route(), "garage": station(), "brief": book(),
    "endless": path("M25 20c-5-8-10-10-15-5S4 30 10 34s11 0 15-6l4-6c4-6 8-7 12-3s3 10-1 13c-3 3-8 1-11-3", "none")
               + star(36, 11, 7, GOLD) + star(11, 35, 7, TEAL),
    "shop": path("M9 19h30l-2 23H11Z", GOLD) + path("M17 20v-6a7 7 0 0 1 14 0v6") + star(24, 30, 8, PINK),
    "medal": star_badge(),
    "pennant": path("M13 42V7") + path("M13 9q8-5 15-1t12-1v19q-5 5-12 1t-15 1Z", TEAL) + star(26, 17, 7, CREAM),
    "trophy": path("M17 9H7v8q1 8 13 11m11-19h10v8q-1 8-13 11", GOLD)
              + path("M13 6h22v12q0 10-8 12v6l7 3v4H14v-4l7-3v-6q-8-2-8-12Z", GOLD)
              + star(24, 17, 7, CREAM),
    "settings": circle(24, 24, 16, BLUE) + path("M24 10v6m0 16v6M10 24h6m16 0h6") + circle(24, 24, 8, GOLD),
    "locked": rect(11, 19, 26, 22, 6, GOLD) + path("M17 19v-6a7 7 0 0 1 14 0v6m-7 9v5"),
    "clock": clock(), "signal": signal(),
    "play": circle(24, 24, 17, TEAL) + path("m20 14 15 10-15 10Z", CREAM),
    "pause": circle(24, 24, 17, GOLD) + rect(16, 15, 5, 18, 2, CREAM) + rect(27, 15, 5, 18, 2, CREAM),
    "speed": path("M4 13h9l10 11-10 11H4l10-11Zm20 0h9l10 11-10 11h-9l10-11Z", GOLD),
    "emergency": path("m15 5 18 0 10 10 0 18-10 10H15L5 33V15Z", RED)
                 + rect(21, 12, 6, 14, 2, CREAM) + circle(24, 33, 3, CREAM),
    "reset": path("M11 18a15 15 0 1 1 2 18l6-5a8 8 0 1 0-1-11l7 1-13 9-7-16Z", GOLD),
    "hint": path("M14 20a10 10 0 1 1 17 7q-3 3-3 8h-8q0-5-3-8q-3-3-3-7Z", GOLD)
            + path("M20 39h8m-4-33V3M9 11l-3-2m33 2 3-2M8 24H4m36 0h4"),
    "passenger": path("M8 38q0-13 16-13t16 13Z", TEAL) + circle(24, 19, 10, "#f6c18f")
                 + path("M13 16q-1-12 11-12t12 12Z", RED) + path("M10 16h27m-14 5h3"),
    "cargo": path("m7 15 17-9 17 9v20l-17 9-17-9Z", GOLD)
             + path("m7 15 17 9 17-9M24 24v20m-9-34 17 9v8") + rect(11, 25, 8, 7, 1, CREAM),
    "repair": path("M8 39 24 22Q18 11 30 7l-1 9 7 3 6-6q4 12-9 15L16 44Z", BLUE),
    "signal_hold": circle(24, 24, 18, RED) + rect(12, 20, 24, 8, 4, CREAM),
    "back": path("m6 24 17-16v10h14q6 0 6 6t-6 6H23v10Z", GOLD),
    "duck": duck(),
    "impact": path("m24 4 4 11 11-5-4 11 10 4-11 5 4 11-10-4-4 10-6-11-11 5 5-11-9-5 11-4-3-11 10 5Z", RED)
              + star(24, 24, 9, GOLD),
    "runaway": train(RED) + path("m4 29 5-5m-7 11 8-4m-8 10 6-3"),
    "dead_end": path("M12 10h6v31h-6Zm18 0h6v31h-6Z", TEAL) + rect(5, 14, 38, 13, 3, RED) + path("m10 24 7-7m4 7 7-7m4 7 7-7"),
    "report": book(),
}


if __name__ == "__main__":
    ROOT.mkdir(exist_ok=True)
    for name, drawing in icons.items():
        (ROOT / f"{name}.svg").write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48">'
            f'<g stroke="{INK}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">{drawing}</g></svg>\n',
            encoding="utf-8",
        )
