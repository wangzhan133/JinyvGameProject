from PIL import Image, ImageDraw, ImageFont

W, H = 1100, 720
BG = (18, 24, 33)
FG = (235, 240, 245)
DIM = (120, 135, 150)
GRID = (45, 55, 68)

FONT = "C:/Windows/Fonts/msyh.ttc"


def font(size):
    return ImageFont.truetype(FONT, size)


img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

# 标题
d.text((40, 22), "鲸域 · 精灵战斗风格坐标", font=font(34), fill=FG)
d.text((42, 66), "横轴：距离   纵轴：节奏   虚线：布置型", font=font(16), fill=DIM)

# 绘图区
x0, y0, x1, y1 = 130, 110, 1010, 620
for i in range(6):
    x = x0 + (x1 - x0) * i / 5
    y = y0 + (y1 - y0) * i / 5
    d.line([(x, y0), (x, y1)], fill=GRID, width=1)
    d.line([(x0, y), (x1, y)], fill=GRID, width=1)

# 轴
d.line([(x0, y1), (x1, y1)], fill=DIM, width=2)
d.line([(x0, y1), (x0, y0)], fill=DIM, width=2)
d.text((x0 - 10, y1 + 10), "近战", font=font(18), fill=FG)
d.text((x1 - 50, y1 + 10), "远程", font=font(18), fill=FG)
d.text((40, y1 - 30), "持续", font=font(18), fill=FG)
d.text((40, y0 - 4), "爆发", font=font(18), fill=FG)

# 象限标签
d.text((x0 + 20, y0 + 16), "近战爆发", font=font(16), fill=(150, 160, 175))
d.text((x1 - 160, y0 + 16), "远程爆发", font=font(16), fill=(150, 160, 175))

ELEM = {
    "water": (74, 158, 226),
    "fire": (220, 86, 62),
    "grass": (86, 176, 96),
    "rock": (176, 148, 96),
}

# 名字, 定位, 元素, 坐标, 是否布置型
ITEMS = [
    ("焰尾狐", "突进刺客", "fire", (260, 225), False),
    ("沙隐蟹", "埋伏反伤", "rock", (410, 335), True),
    ("岩壳虫", "嘲讽坦克", "rock", (235, 500), False),
    ("树妖", "阵地控制", "grass", (540, 450), False),
    ("草芽兔", "孢子陷阱", "grass", (690, 545), True),
    ("潮汐猫", "风筝炮台", "water", (840, 440), False),
    ("灯水母", "续航辅助", "water", (930, 560), False),
]


def dashed_circle(cx, cy, r, color, width=3, dash=9):
    import math
    steps = 72
    for i in range(steps):
        if (i // dash) % 2 == 0:
            a0 = 2 * math.pi * i / steps
            a1 = 2 * math.pi * (i + 1) / steps
            d.line([(cx + r * math.cos(a0), cy + r * math.sin(a0)),
                    (cx + r * math.cos(a1), cy + r * math.sin(a1))], fill=color, width=width)


for name, role, elem, (cx, cy), trap in ITEMS:
    color = ELEM[elem]
    r = 62
    # 外发光
    for k in range(4, 0, -1):
        d.ellipse([cx - r - k * 2, cy - r - k * 2, cx + r + k * 2, cy + r + k * 2],
                  fill=(color[0] // 6, color[1] // 6, color[2] // 6))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color, outline=(245, 250, 255), width=3)
    if trap:
        dashed_circle(cx, cy, r + 10, (245, 250, 255), width=2, dash=8)
    # 名字 / 定位
    tw = d.textlength(name, font=font(22))
    d.text((cx - tw / 2, cy - 24), name, font=font(22), fill=(20, 24, 30))
    tw2 = d.textlength(role, font=font(14))
    d.text((cx - tw2 / 2, cy + 8), role, font=font(14), fill=(20, 24, 30))

# 图例
lx, ly = 130, 675
for key, label in [("water", "水"), ("fire", "火"), ("grass", "草"), ("rock", "岩")]:
    d.ellipse([lx, ly, lx + 16, ly + 16], fill=ELEM[key])
    d.text((lx + 24, ly - 3), label, font=font(16), fill=FG)
    lx += 80
d.text((lx + 10, ly - 3), "虚线 = 布置型", font=font(16), fill=DIM)

img.save(r"F:\Game porject\whale_realm\docs\精灵战斗风格-坐标.png")
print("saved")
