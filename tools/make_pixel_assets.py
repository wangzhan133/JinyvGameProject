# -*- coding: utf-8 -*-
"""生成 M0a 占位像素素材：8 向玩家精灵（16x24）+ 16x16 tile"""
import os

from PIL import Image, ImageDraw

OUT = r"F:\Game porject\whale_realm\assets\pixels"
os.makedirs(OUT, exist_ok=True)

# 16 色板（简化）
SKIN = (242, 196, 141)
HAIR = (42, 58, 92)
SHIRT = (46, 107, 196)
PANTS = (58, 58, 74)
SHOES = (30, 30, 40)
OUTLINE = (22, 26, 38)

# 8 向：S, SE, E, NE, N, NW, W, SW
DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]


def draw_hero(di, frame):
    im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    name = DIRS[di]
    dx = {"SE": 2, "E": 3, "NE": 2, "NW": -2, "W": -3, "SW": -2, "S": 0, "N": 0}[name]
    back = name == "N"
    # 腿（走路交替）
    leg_off = [0, 2, 0, -2, 0][frame]
    if name in ("SE", "E", "NE"):
        leg_off = [0, 2, 0, -2, 0][frame]
    lx, rx = 5 + dx // 2, 9 + dx // 2
    d.rectangle([lx, 17, lx + 1, 21], fill=PANTS)
    d.rectangle([rx, 17, rx + 1, 21], fill=PANTS)
    # 鞋
    d.rectangle([lx - (leg_off > 0), 21, lx + 1 + (leg_off < 0), 22], fill=SHOES)
    d.rectangle([rx - (leg_off < 0), 21, rx + 1 + (leg_off > 0), 22], fill=SHOES)
    # 身体
    d.rectangle([4 + dx // 2, 10, 11 + dx // 2, 17], fill=SHIRT)
    d.rectangle([4 + dx // 2, 10, 5 + dx // 2, 17], fill=OUTLINE)
    # 头
    cx, cy = 8 + dx, 6
    d.ellipse([cx - 4, cy - 4, cx + 3, cy + 3], fill=SKIN, outline=OUTLINE)
    # 头发（上半）
    d.chord([cx - 4, cy - 4, cx + 3, cy + 3], 180, 360, fill=HAIR)
    d.rectangle([cx - 4, cy - 1, cx - 3, cy + 1], fill=HAIR)
    if not back:
        # 眼睛：朝向前方
        ex = 0 if name in ("S", "N") else (2 if name in ("SE", "E", "NE") else -2)
        if name in ("SE", "E", "NE", "NW", "W", "SW"):
            d.point((cx + ex - 1, cy), fill=OUTLINE)
            if name in ("E", "W"):
                d.point((cx + ex + 0, cy), fill=OUTLINE)
        else:
            d.point((cx - 2, cy), fill=OUTLINE)
            d.point((cx + 1, cy), fill=OUTLINE)
    return im


def main():
    fw, fh = 16, 24
    cols = 5
    sheet = Image.new("RGBA", (fw * cols, fh * len(DIRS)), (0, 0, 0, 0))
    for di, name in enumerate(DIRS):
        for f in range(cols):
            im = draw_hero(di, f)
            sheet.paste(im, (f * fw, di * fh))
    sheet.save(os.path.join(OUT, "hero_sheet.png"))
    print("hero_sheet:", sheet.size)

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
