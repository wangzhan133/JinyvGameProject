# -*- coding: utf-8 -*-
"""生成 4 个家族的宠物像素精灵（16x16）"""
import os

from PIL import Image, ImageDraw

OUT = r"F:\Game porject\whale_realm\assets\pixels\pets"
os.makedirs(OUT, exist_ok=True)


def canvas():
    return Image.new("RGBA", (16, 16), (0, 0, 0, 0))


# watercat：沿用现有图
src = r"F:\Game porject\whale_realm\assets\pixels\pet_watercat.png"
Image.open(src).save(os.path.join(OUT, "watercat.png"))

# emberfox（橙狐）
im = canvas()
d = ImageDraw.Draw(im)
ORANGE = (230, 130, 50)
WHITE = (245, 235, 220)
BLACK = (40, 30, 25)
d.ellipse([3, 7, 13, 15], fill=ORANGE)
d.ellipse([6, 10, 11, 14], fill=WHITE)
d.ellipse([2, 2, 13, 10], fill=ORANGE)
d.polygon([(3, 3), (4, 0), (6, 3)], fill=ORANGE)
d.polygon([(9, 3), (11, 0), (12, 3)], fill=ORANGE)
d.point((5, 5), fill=BLACK)
d.point((9, 5), fill=BLACK)
d.point((7, 7), fill=BLACK)
d.polygon([(13, 9), (15, 6), (14, 12)], fill=ORANGE)
im.save(os.path.join(OUT, "emberfox.png"))

# grass rabbit（草兔）
im = canvas()
d = ImageDraw.Draw(im)
GREEN = (70, 160, 80)
WHITE = (240, 245, 235)
d.ellipse([3, 7, 13, 15], fill=GREEN)
d.ellipse([6, 10, 11, 14], fill=WHITE)
d.ellipse([3, 3, 13, 11], fill=GREEN)
d.ellipse([4, 0, 6, 5], fill=GREEN)
d.ellipse([9, 0, 11, 5], fill=GREEN)
d.point((5, 6), fill=(30, 30, 30))
d.point((9, 6), fill=(30, 30, 30))
d.point((7, 8), fill=(200, 120, 140))
im.save(os.path.join(OUT, "grass.png"))

# rock bug（岩壳虫）
im = canvas()
d = ImageDraw.Draw(im)
BROWN = (140, 110, 80)
DB = (100, 80, 60)
d.ellipse([3, 8, 13, 15], fill=BROWN)
d.ellipse([5, 4, 12, 11], fill=BROWN)
d.arc([4, 8, 12, 14], 180, 360, fill=DB)
d.point((6, 6), fill=(30, 30, 30))
d.point((10, 6), fill=(30, 30, 30))
d.rectangle([3, 13, 4, 15], fill=DB)
d.rectangle([7, 13, 8, 15], fill=DB)
d.rectangle([11, 13, 12, 15], fill=DB)
im.save(os.path.join(OUT, "rock.png"))

print("pets saved:", os.listdir(OUT))
