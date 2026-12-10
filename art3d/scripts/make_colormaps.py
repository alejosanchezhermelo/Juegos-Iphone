"""Edited copies of the Kenney City Kit (Suburban) colormap for the three houses:
green roof -> clay-tile colours (teja), white walls -> cream / pale yellow variants.
Run with system python (needs Pillow)."""
from PIL import Image
import os

SRC = '/home/user/Juegos-Iphone/art3d/sources/kenney_city-kit-suburban/Textures/colormap.png'
OUTD = os.path.dirname(SRC)
CW, CH = 64, 128  # colormap cell size (8 x 4 cells)


def cell(c, r):
    return (c * CW, r * CH, c * CW + CW, r * CH + CH)


def copy_cell(im, src, dst):
    im.paste(im.crop(cell(*src)), cell(*dst)[:2])


def tint_cell(im, c, r, mul):
    box = cell(c, r)
    reg = im.crop(box)
    px = reg.load()
    for y in range(reg.size[1]):
        for x in range(reg.size[0]):
            p = px[x, y]
            px[x, y] = tuple(min(255, int(p[i] * mul[i])) for i in range(3)) + (p[3] if len(p) > 3 else 255,)
    im.paste(reg, box[:2])


ROOF = (0, 1)   # green roof cell
WALL = (3, 2)   # white wall cell

im = Image.open(SRC).convert('RGBA')
h1 = im.copy(); copy_cell(h1, (2, 3), ROOF)                 # terracotta roof, white walls
h1.save(os.path.join(OUTD, 'colormap_house_1.png'))

h2 = im.copy(); copy_cell(h2, (4, 2), ROOF); copy_cell(h2, (7, 2), WALL)  # orange tile, cream walls
h2.save(os.path.join(OUTD, 'colormap_house_2.png'))

h3 = im.copy(); copy_cell(h3, (5, 2), ROOF); tint_cell(h3, *WALL, (1.0, 0.92, 0.70))  # brown tile, yellow walls
h3.save(os.path.join(OUTD, 'colormap_house_3.png'))
print('ok')

# ---- worker (Kenney Mini Characters): vivid orange vest + new vivid-yellow cell for the hard hat
WSRC = '/home/user/Juegos-Iphone/art3d/sources/kenney_mini-characters/Textures/colormap.png'
w = Image.open(WSRC).convert('RGBA')
copy_cell(w, (6, 3), (0, 2))     # waist band (salmon) -> light grey reflective stripe
copy_cell(w, (6, 2), (6, 1))     # unused cell <- safety orange (torso faces get their UVs moved here)
copy_cell(w, (5, 2), (5, 1))     # unused cell <- vivid yellow (hat faces get their UVs moved here)
w.save(os.path.join(os.path.dirname(WSRC), 'colormap_worker.png'))
print('worker ok')

# ---- backhoe (Kenney Car Kit tractor-shovel): green paint cell (3,1) -> yellow cell (4,1)
CSRC = '/home/user/Juegos-Iphone/art3d/sources/kenney_car-kit/Textures/colormap.png'
c = Image.open(CSRC).convert('RGBA')
copy_cell(c, (4, 1), (3, 1))
copy_cell(c, (6, 3), (3, 2))   # grey chassis/cab frame -> deeper yellow (all-yellow backhoe look)
c.save(os.path.join(os.path.dirname(CSRC), 'colormap_backhoe.png'))
print('backhoe ok')
