# -*- coding: utf-8 -*-
"""生成 M0a 占位像素素材：16x16 tile"""
import os

from PIL import Image, ImageDraw

OUT = r"F:\Game porject\whale_realm\assets\pixels"
os.makedirs(OUT, exist_ok=True)


def main():
    # tile 图：左草地、右墙（16x16 并排）
    tiles = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    td = ImageDraw.Draw(tiles)
    td.rectangle([0, 0, 15, 15], fill=(62, 142, 78))
    for x, y in ((2, 3), (7, 8), (12, 4), (4, 12), (10, 13)):
        td.point((x, y), fill=(48, 120, 62))
    td.rectangle([16, 0, 31, 15], fill=(110, 110, 122))
    td.rectangle([16, 0, 31, 1], fill=(80, 80, 92))
    for y in (5, 10):
        td.line([(16, y), (31, y)], fill=(88, 88, 100))
    for x in (21, 26):
        td.line([(x, 0), (x, 5)], fill=(88, 88, 100))
        td.line([(x + 2, 5), (x + 2, 10)], fill=(88, 88, 100))
    tiles.save(os.path.join(OUT, "tiles.png"))
    print("tiles:", tiles.size)


if __name__ == "__main__":
    main()
