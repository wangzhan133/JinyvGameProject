# -*- coding: utf-8 -*-
"""生成地图美化 atlas：4x4 的 16x16 tile（草地/花/石板/土路/水/灌木/石头/木箱）"""
import random

from PIL import Image, ImageDraw

random.seed(7)
T = 16
ATLAS = 64
img = Image.new("RGBA", (ATLAS, ATLAS), (0, 0, 0, 0))
d = ImageDraw.Draw(img)


def grass(dx, dy, base, dark, light, flowers=None):
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=base)
    for _ in range(14):
        px = dx + random.randint(0, T - 1)
        py = dy + random.randint(0, T - 1)
        d.point((px, py), fill=dark if random.random() < 0.7 else light)
    for _ in range(5):
        px = dx + random.randint(1, T - 2)
        py = dy + random.randint(1, T - 2)
        d.line([(px, py), (px, py - 2)], fill=dark)
    if flowers:
        for _ in range(3):
            px = dx + random.randint(2, T - 3)
            py = dy + random.randint(2, T - 3)
            d.point((px, py), fill=flowers)


def stone(dx, dy, base=(128, 128, 140), seam=(96, 96, 108), hi=(150, 150, 162)):
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=base)
    for i in range(T):
        d.point((dx + i, dy), fill=hi)
        d.point((dx, dy + i), fill=hi)
    for i in range(2, T, 5):
        d.line([(dx + i, dy), (dx + i, dy + T - 1)], fill=seam)
        d.line([(dx, dy + i), (dx + T - 1, dy + i)], fill=seam)
    for _ in range(6):
        d.point((dx + random.randint(1, T - 2), dy + random.randint(1, T - 2)), fill=seam)


def dirt(dx, dy):
    base = (150, 120, 82)
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=base)
    for _ in range(12):
        px = dx + random.randint(0, T - 1)
        py = dy + random.randint(0, T - 1)
        d.point((px, py), fill=(128, 100, 66) if random.random() < 0.7 else (170, 140, 100))


def bush(dx, dy):
    base = (70, 120, 70)
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=(90, 140, 85))
    for _ in range(10):
        px = dx + random.randint(2, T - 3)
        py = dy + random.randint(2, T - 3)
        d.point((px, py), fill=(55, 100, 55))
        d.point((px + 1, py - 1), fill=(110, 165, 100))


def water(dx, dy):
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=(70, 130, 190))
    for i in range(3):
        y = dy + 4 + i * 4
        d.line([(dx + 2 + i, y), (dx + 12 - i, y)], fill=(110, 170, 220))
        d.line([(dx + 4, y + 1), (dx + 10, y + 1)], fill=(60, 115, 175))


def rock(dx, dy):
    base = (110, 112, 122)
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=base)
    d.rectangle([dx + 2, dy + 2, dx + T - 3, dy + T - 3], fill=(135, 137, 148))
    d.rectangle([dx + 4, dy + 4, dx + T - 5, dy + T - 5], fill=base)
    for _ in range(8):
        d.point((dx + random.randint(2, T - 3), dy + random.randint(2, T - 3)), fill=(90, 92, 102))


def crate(dx, dy):
    d.rectangle([dx, dy, dx + T - 1, dy + T - 1], fill=(160, 120, 70))
    d.rectangle([dx + 1, dy + 1, dx + T - 2, dy + T - 2], fill=(130, 95, 55))
    d.line([(dx + 2, dy + 2), (dx + T - 3, dy + T - 3)], fill=(110, 80, 45))
    d.line([(dx + T - 3, dy + 2), (dx + 2, dy + T - 3)], fill=(110, 80, 45))


def fence(dx, dy):
    grass(dx, dy, (95, 160, 85), (75, 135, 70), (115, 180, 100))
    d.rectangle([dx + 2, dy + 3, dx + 3, dy + T - 1], fill=(150, 110, 70))
    d.rectangle([dx + 11, dy + 3, dx + 12, dy + T - 1], fill=(150, 110, 70))
    d.rectangle([dx + 1, dy + 5, dx + T - 2, dy + 6], fill=(170, 130, 85))
    d.rectangle([dx + 1, dy + 10, dx + T - 2, dy + 11], fill=(170, 130, 85))


def tallgrass(dx, dy):
    grass(dx, dy, (95, 160, 85), (75, 135, 70), (115, 180, 100))
    for _ in range(9):
        px = dx + random.randint(1, T - 2)
        py = dy + random.randint(2, T - 1)
        d.line([(px, py), (px, py - 3)], fill=(70, 130, 65))


# 4x4 布局
grass(0, 0, (95, 160, 85), (75, 135, 70), (115, 180, 100))
grass(T, 0, (88, 152, 80), (70, 125, 66), (108, 172, 95))
grass(2 * T, 0, (95, 160, 85), (75, 135, 70), (115, 180, 100), flowers=(240, 220, 90))
grass(3 * T, 0, (95, 160, 85), (75, 135, 70), (115, 180, 100), flowers=(235, 120, 140))
stone(0, T)
dirt(T, T)
water(2 * T, T)
bush(3 * T, T)
rock(0, 2 * T)
crate(T, 2 * T)
fence(2 * T, 2 * T)
tallgrass(3 * T, 2 * T)
# row3 占位：全草地变体
grass(0, 3 * T, (100, 165, 88), (80, 140, 74), (120, 185, 105))
grass(T, 3 * T, (92, 156, 84), (72, 130, 68), (112, 176, 98))
grass(2 * T, 3 * T, (98, 162, 86), (78, 138, 72), (118, 182, 102))
grass(3 * T, 3 * T, (90, 154, 82), (70, 128, 66), (110, 174, 96))

img.save(r"F:\Game porject\whale_realm\assets\pixels\tiles2.png")
print("tiles2.png saved 64x64")
