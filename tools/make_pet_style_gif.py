from PIL import Image, ImageDraw
import glob
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tmp_preview", "pet_styles")

files = sorted(glob.glob(os.path.join(SRC, "shot*.png")))
files = [f for f in files if os.path.basename(f)[4:12].isdigit()]
print("frames:", len(files))

picks = files[::3]  # 30fps -> 10fps
frames = []
for f in picks:
    im = Image.open(f).convert("RGB").resize((640, 360), Image.NEAREST)
    frames.append(im)

gif = os.path.join(SRC, "pet_styles.gif")
frames[0].save(
    gif,
    save_all=True,
    append_images=frames[1:],
    duration=100,
    loop=0,
    optimize=True,
    disposal=2,
)
print("gif:", gif, os.path.getsize(gif), "bytes", len(frames), "frames")

keys = [30, 180, 330, 480]
thumbs = []
for i in keys:
    im = Image.open(files[i]).convert("RGB").resize((320, 180), Image.NEAREST)
    thumbs.append((i, im))

sheet = Image.new("RGB", (320 * 4, 180 + 24), (15, 20, 28))
d = ImageDraw.Draw(sheet)
for n, (i, im) in enumerate(thumbs):
    x = n * 320
    sheet.paste(im, (x, 0))
    d.text((x + 6, 4), f"{i / 30:.1f}s", fill=(255, 255, 255))

sheet_path = os.path.join(SRC, "pet_styles_sheet.png")
sheet.save(sheet_path)
print("sheet:", sheet_path, os.path.getsize(sheet_path))
