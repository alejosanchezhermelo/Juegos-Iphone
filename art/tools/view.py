# Debug viewer: python3 view.py out.png [--zoom Z] [--tile NxM] name...
import sys, os
from PIL import Image
XC = os.path.join(os.path.dirname(__file__), '..', '..', 'ObraEnMarcha', 'Assets.xcassets')
args = sys.argv[1:]; out = args.pop(0); zoom = 1.0; tile = None; bg = (128,128,128,255)
names = []
while args:
    a = args.pop(0)
    if a == '--zoom': zoom = float(args.pop(0))
    elif a == '--tile': tile = tuple(int(x) for x in args.pop(0).split('x'))
    elif a == '--bg': bg = tuple(int(x) for x in args.pop(0).split(','))+(255,)
    else: names.append(a)
ims = []
for n in names:
    p = os.path.join(XC, n + '.imageset', n + '@3x.png')
    if n == 'AppIcon': p = os.path.join(XC, 'AppIcon.appiconset', 'AppIcon.png')
    im = Image.open(p).convert('RGBA')
    if tile:
        t = Image.new('RGBA', (im.width*tile[0], im.height*tile[1]))
        for i in range(tile[0]):
            for j in range(tile[1]): t.paste(im, (i*im.width, j*im.height))
        im = t
    if zoom != 1: im = im.resize((int(im.width*zoom), int(im.height*zoom)), Image.LANCZOS)
    ims.append(im)
pad = 12
W = sum(i.width for i in ims) + pad*(len(ims)+1); H = max(i.height for i in ims) + pad*2
sheet = Image.new('RGBA', (W, H), bg); x = pad
for i in ims: sheet.alpha_composite(i, (x, pad)); x += i.width + pad
sheet.save(out)
