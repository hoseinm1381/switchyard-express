"""Draw the original four-colour Duck Parade mission pin."""
from pathlib import Path

from PIL import Image, ImageDraw

OUTPUT = Path(__file__).resolve().parents[1] / "art" / "ui" / "duck_parade_pin.png"
image = Image.new("RGBA", (384, 384))
draw = ImageDraw.Draw(image)
ink = "#503b30"

draw.ellipse((14, 20, 370, 376), fill="#ac6a41")
draw.ellipse((14, 9, 370, 360), fill="#fff3cb", outline=ink, width=10)
draw.ellipse((43, 37, 342, 333), fill="#96c9ad", outline="#cb9853", width=11)
draw.ellipse((70, 257, 319, 301), fill="#68aa92")
draw.ellipse((74, 254, 293, 276), fill="#bdd8ae")
draw.ellipse((111, 187, 279, 272), fill="#ffcf64", outline=ink, width=10)
draw.polygon([(108, 218), (92, 166), (150, 194), (157, 227)], fill="#ffcf64")
draw.line([(115, 222), (93, 167), (158, 195)], fill=ink, width=10, joint="curve")
draw.ellipse((199, 97, 305, 208), fill="#ffcf64", outline=ink, width=10)
draw.ellipse((206, 107, 298, 208), fill="#ffcf64")
draw.ellipse((207, 158, 290, 220), fill="#ffcf64")
draw.ellipse((253, 128, 270, 153), fill=ink)
draw.ellipse((258, 128, 264, 137), fill="#fff3cb")
draw.ellipse((240, 156, 260, 172), fill="#ee946c")
draw.polygon([(294, 148), (323, 154), (326, 165), (295, 177)], fill="#f5a368")
draw.line([(293, 148), (322, 153), (327, 164), (314, 172), (294, 177)], fill=ink, width=7, joint="curve")
draw.arc((138, 189, 228, 249), 30, 170, fill="#ba7547", width=9)
for x, y in [(87, 106), (150, 80), (315, 215)]:
    draw.polygon([(x, y - 16), (x + 4, y - 4), (x + 14, y), (x + 4, y + 4),
                  (x, y + 14), (x - 4, y + 4), (x - 14, y), (x - 4, y - 4)], fill="#fff2ca")
image.resize((112, 112), Image.Resampling.LANCZOS).save(OUTPUT, optimize=True)
