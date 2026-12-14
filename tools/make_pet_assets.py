# -*- coding: utf-8 -*-
"""生成宠物占位精灵：潮汐猫 16x16"""
import os

from PIL import Image, ImageDraw

OUT = r"F:\Game porject\whale_realm\assets\pixels"
os.makedirs(OUT, exist_ok=True)

BLUE = (46, 127, 196)
LIGHT = (120, 190, 235)
WHITE = (240, 244, 248)
YELLOW = (245, 190, 30)
BLACK = (24, 30, 44)
PINK = (240, 160, 180)

im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
# 身体
d.ellipse([3, 7, 13, 15], fill=BLUE)
# 白肚
d.ellipse([6, 10, 11, 14], fill=WHITE)
# 头
d.ellipse([2, 1, 13, 10], fill=BLUE)
# 耳朵
d.polygon([(3, 2), (5, 0), (6, 3)], fill=BLUE)
d.polygon([(10, 2), (12, 0), (13, 3)], fill=BLUE)
# 耳内
d.point((4, 2), fill=PINK)
d.point((11, 1), fill=PINK)
# 眼睛
d.point((5, 5), fill=YELLOW)
d.point((9, 5), fill=YELLOW)
d.point((5, 5), fill=BLACK)
d.point((9, 5), fill=BLACK)
# 鼻子
d.point((7, 7), fill=PINK)
# 尾巴（浪花）
d.polygon([(13, 9), (15, 5), (14, 10), (15, 12)], fill=LIGHT)
im.save(os.path.join(OUT, "pet_watercat.png"))
print("pet_watercat.png saved")
