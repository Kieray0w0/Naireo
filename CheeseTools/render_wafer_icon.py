"""Regenerate the front-facing Naiwa app icons with Python and Pillow."""
from math import cos, pi, sin
from pathlib import Path
import struct

from PIL import Image, ImageDraw


PROJECT = Path(__file__).resolve().parents[1] / 'CheeseRun'
SIZES = (16, 24, 32, 48, 64, 128, 256)


def title_bar_icon():
    # Snap the pupils, mouth and knuckles to full pixels in the title bar.
    rows = (
        "......rrrr......",
        "....rrccccrr....",
        "..rrccchhhccrr..",
        "..rccchhhhhccr..",
        ".rccEhhEEhhhccr.",
        ".rccehheEhhhhcr.",
        "rcccchhhhhhhhccr",
        "rccccchiiihhhhcr",
        "rcccctttihhhhhcr",
        "rccctttihhhhhhcr",
        ".rcttttihhhhhcr.",
        ".rctttihhhhihcr.",
        "..rctihhhiihcr..",
        "..rrcchhhhccrr..",
        "....rrccccrr....",
        "......rrrr......",
    )
    palette = {".": "#00000000", "r": "#996b4eff", "c": "#543529ff",
               "h": "#e1ac68ff", "E": "#ffe7b5ff", "e": "#2c1c16ff",
               "i": "#593621ff", "t": "#b57846ff"}
    image = Image.new("RGBA", (16, 16))
    draw = ImageDraw.Draw(image)
    for y, row in enumerate(rows):
        assert len(row) == 16
        for x, pixel in enumerate(row):
            draw.point((x, y), fill=palette[pixel])
    return image


def curve(start, *segments):
    points = [start]
    for x1, y1, x2, y2, x3, y3 in segments:
        x0, y0 = points[-1]
        for step in range(1, 21):
            t = step / 20
            s = 1 - t
            points.append((s**3*x0 + 3*s*s*t*x1 + 3*s*t*t*x2 + t**3*x3,
                           s**3*y0 + 3*s*s*t*y1 + 3*s*t*t*y2 + t**3*y3))
    return points


def render(size):
    # Coordinates are measured across a 100-unit cookie face. At 16 px the
    # knuckles merge into one chin-rest and the fluted rim replaces the florets.
    resolution = max(512, size * 2)
    scale = resolution / 100
    image = Image.new('RGBA', (resolution, resolution))
    draw = ImageDraw.Draw(image)

    def coords(points):
        return [(round(x*scale), round(y*scale)) for x, y in points]

    def ellipse(x, y, rx, ry, color):
        draw.ellipse(coords([(x-rx, y-ry), (x+rx, y+ry)]), fill=color)

    def patch(points, fill, edge, weight):
        outline = coords(points)
        draw.polygon(outline, fill=fill)
        draw.line(outline + outline[:1], fill=edge, width=round(weight*scale), joint='curve')

    def stroke(points, fill, weight):
        draw.line(coords(points), fill=fill, width=round(weight*scale), joint='curve')
        for x, y in (points[0], points[-1]):
            ellipse(x, y, weight/2, weight/2, fill)

    flutes = 12 if size < 24 else 18 if size < 48 else 32
    edge = []
    for i in range(720):
        a = 2*pi*i/720
        r = 47.5 + (1.45 if size <= 32 else .85)*cos(flutes*a)
        edge.append((50+r*cos(a), 50+r*sin(a)))
    patch(edge, '#9f6648', '#40251c', 1.5)
    ellipse(50, 50, 44.8, 44.8, '#c18b60')
    ellipse(50, 50.6, 42.7, 42.7, '#462a21')
    ellipse(50.3, 51.3, 40.7, 40.7, '#603e30')
    if size >= 32:
        for angle in (-140, -95, -49, -9, 28, 99, 145, 179):
            a = angle*pi/180
            x, y = 50+36.5*cos(a), 50+36.5*sin(a)
            if size >= 48:
                for dx, dy in [(0,-1.25), (-1.25,.75), (1.25,.75)]:
                    ellipse(x+dx, y+dy, 1.25, 1.25, '#996a4e')
            else:
                ellipse(x, y, 1.9, 1.9, '#996a4e')

    # Landmarks from naiwa.png: sloping brow, offset eyes, high chin-rest,
    # diagonal forearm and the second arm folded low across the body.
    ink = '#41271c'
    body = curve((31,49), (25,42,25,31,31,24), (37,16,50,14,57,21),
                 (62,26,63,33,69,40), (76,49,85,61,84,71),
                 (83,78,60,83,49,83), (37,83,23,81,19,74),
                 (16,66,26,58,31,49))
    patch(body, '#dca462', ink, 2.1)
    stroke(curve((48,81), (56,77,63,76,65,75), (65,71,67,66,69,63)), '#975d37', 2.4)
    tiny = size <= 24
    for x,y,rx,ry in [(29.9,34.5,4.1,5.7), (46.1,29.4,6.3,6.8)]:
        if tiny:
            rx += 1.3
            ry += 1
        ellipse(x, y, rx, ry, '#ffe3ac')
        ellipse(x-.7, y+.55, rx*.54, ry*.59, '#30221a')
    stroke(curve((31.7,46), (35,44.3,39.1,43,42.8,42)), ink, 3.2 if tiny else 1.9)
    hand = curve((19,70), (20,64,26,59,29,54), (30,52,28,47,30,46.8),
                 (32,46.5,33,49,34,49), (38,46.7,44,46.5,44,50),
                 (44,52,42,53,43,54), (45,57,42,60,39,61),
                 (37,67,35,77,32,79), (28,81,17,78,19,70))
    patch(hand, '#b57b4d', ink, 3.2 if tiny else 2)
    if size >= 32:
        stroke(curve((37.5,53.4), (39.3,52.3,41.5,52,43,52)), ink, 1.8)
    if size >= 48:
        stroke(curve((39,57.3), (40,56.5,42,56,43,55.8)), ink, 1.35)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def write_ico(frames):
    # 32-bit Windows DIBs plus a DWORD-aligned 1-bit transparency mask.
    directory = bytearray(struct.pack('<HHH', 0, 1, len(frames)))
    data = bytearray()
    for image in frames:
        size = image.width
        flipped = image.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        pixels = flipped.tobytes('raw', 'BGRA')
        mask = flipped.getchannel('A').point(lambda a: 255 if a == 0 else 0, '1')
        stride = ((size+31)//32)*4
        header = struct.pack('<IiiHHIIiiII', 40, size, size*2, 1, 32, 0, len(pixels), 0, 0, 0, 0)
        frame = header + pixels + mask.tobytes('raw', '1', stride)
        offset = 6 + 16*len(frames) + len(data)
        directory.extend(struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0, 1, 32, len(frame), offset))
        data.extend(frame)
    (PROJECT / 'icon.ico').write_bytes(directory + data)


if __name__ == '__main__':
    render(512).save(PROJECT / 'icon.png')
    write_ico([title_bar_icon() if size == 16 else render(size) for size in SIZES])
