#!/usr/bin/env python3
"""Recorta y reduce los PNG generados: python3 tools/process_sprites.py <carpeta_raw> assets/sprites"""
import sys, os
from PIL import Image

def remove_bg(im):
    """Si la imagen no trae transparencia, elimina el fondo uniforme desde las esquinas."""
    im = im.convert("RGBA")
    a = im.split()[3]
    if a.getextrema()[0] < 250:
        return im
    from PIL import ImageDraw
    w, h = im.size
    for c in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        ImageDraw.floodfill(im, c, (0, 0, 0, 0), thresh=40)
    return im

def main(src, dst):
    os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if not f.endswith(".png"):
            continue
        im = remove_bg(Image.open(os.path.join(src, f)))
        bbox = im.split()[3].point(lambda v: 255 if v > 12 else 0).getbbox()
        if bbox:
            im = im.crop(bbox)
        limit = 320 if f.startswith(("ind_", "st_air")) else 256
        s = min(1.0, limit / max(im.size))
        if s < 1.0:
            im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
        im.save(os.path.join(dst, f), optimize=True)
        print(f, im.size)

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
