import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

src, out = sys.argv[1], sys.argv[2]
N = 1024

# ---------- A: cắt từ ảnh ----------
im = Image.open(src).convert("RGB")
cx, cy, half = 262, 440, 175
a = im.crop((cx - half, cy - half, cx + half, cy + half)).resize((N, N), Image.LANCZOS)
a = ImageEnhance.Contrast(a).enhance(1.15)
a = ImageEnhance.Color(a).enhance(1.2)
a = a.filter(ImageFilter.UnsharpMask(radius=4, percent=120, threshold=2))
yy, xx = np.mgrid[0:N, 0:N]
vig = 1 - 0.45 * np.clip(((xx - N / 2) ** 2 + (yy - N * 0.42) ** 2) ** 0.5 / (N * 0.7), 0, 1) ** 2
a = Image.fromarray((np.asarray(a) * vig[..., None]).clip(0, 255).astype("uint8"))
a.save(f"{out}/icon_A.png")

# ---------- B: vẽ lại ----------
def radial(c0, c1, center=(0.5, 0.4), r=0.8):
    d = (((xx / N - center[0]) ** 2 + (yy / N - center[1]) ** 2) ** 0.5 / r).clip(0, 1)[..., None]
    return np.array(c0) * (1 - d) + np.array(c1) * d

bg = radial((58, 60, 70), (14, 15, 20))
img = Image.fromarray(bg.astype("uint8")).convert("RGBA")

# Thánh giá
vw, vh, hw, hh = 150, 560, 470, 140
x0, y0 = (N - vw) // 2, 190
hy = y0 + 140
mask = Image.new("L", (N, N), 0)
md = ImageDraw.Draw(mask)
md.rounded_rectangle((x0, y0, x0 + vw, y0 + vh), 18, fill=255)
md.rounded_rectangle(((N - hw) // 2, hy, (N + hw) // 2, hy + hh), 18, fill=255)

# Hào quang: nhiều lớp blur
for radius, color, alpha in [(180, (255, 90, 0), 190), (80, (255, 115, 10), 230), (30, (255, 140, 20), 245)]:
    g = mask.filter(ImageFilter.GaussianBlur(radius))
    layer = Image.new("RGBA", (N, N), color + (0,))
    layer.putalpha(g.point(lambda v: v * alpha // 255))
    img = Image.alpha_composite(img, layer)

# Mái nhà thờ phía dưới, được ánh sáng hắt lên
roof = Image.new("RGBA", (N, N), (0, 0, 0, 0))
rd = ImageDraw.Draw(roof)
# mái ngói nhìn chéo: hình thang + các đường ngói hội tụ
top_l, top_r, bot_l, bot_r, ty = 330, 694, 90, 934, 800
rd.polygon([(bot_l, 1024), (top_l, ty), (top_r, ty), (bot_r, 1024)], fill=(120, 58, 22, 255))
for i in range(1, 9):
    f = i / 9
    rd.line([(top_l + (top_r - top_l) * f, ty), (bot_l + (bot_r - bot_l) * f, 1024)], fill=(80, 36, 14, 255), width=6)
for y in (870, 950):
    t = (y - ty) / (1024 - ty)
    rd.line([(top_l + (bot_l - top_l) * t, y), (top_r + (bot_r - top_r) * t, y)], fill=(80, 36, 14, 255), width=4)
rd.rectangle((top_l - 10, ty - 14, top_r + 10, ty + 4), fill=(235, 150, 70, 255))
roof_alpha = roof.split()[3]
shade = radial((1.0,) * 3, (0.35,) * 3, center=(0.5, 0.72), r=0.45)
rarr = np.asarray(roof).astype(float)
rarr[..., :3] *= shade
img = Image.alpha_composite(img, Image.fromarray(rarr.clip(0, 255).astype("uint8")))

# Thân thánh giá: tâm vàng sáng -> viền cam đỏ
dist = np.asarray(mask.filter(ImageFilter.GaussianBlur(28))).astype(float) / 255
core = np.array((255, 196, 60))
edge = np.array((245, 85, 0))
t = (dist[..., None] ** 4.5)
fill = edge * (1 - t) + core * t
cross = Image.fromarray(fill.clip(0, 255).astype("uint8")).convert("RGBA")
cross.putalpha(mask)
img = Image.alpha_composite(img, cross)
# viền đỏ mảnh như đèn neon
rim = mask.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(5))
rl = Image.new("RGBA", (N, N), (215, 45, 0, 0))
rl.putalpha(rim.point(lambda v: 200 if v > 40 else 0))
img = Image.alpha_composite(img, rl)
img.convert("RGB").save(f"{out}/icon_B.png")

# Foreground trong suốt cho Android adaptive icon (chỉ thánh giá + glow, thu nhỏ vào vùng an toàn)
fg = Image.new("RGBA", (N, N), (0, 0, 0, 0))
for radius, color, alpha in [(80, (255, 115, 10), 210), (30, (255, 140, 20), 240)]:
    g = mask.filter(ImageFilter.GaussianBlur(radius))
    layer = Image.new("RGBA", (N, N), color + (0,))
    layer.putalpha(g.point(lambda v: v * alpha // 255))
    fg = Image.alpha_composite(fg, layer)
fg = Image.alpha_composite(fg, cross)
fg = Image.alpha_composite(fg, rl)
small = fg.resize((660, 660), Image.LANCZOS)
fgc = Image.new("RGBA", (N, N), (0, 0, 0, 0))
fgc.paste(small, ((N - 660) // 2, (N - 660) // 2 - 10), small)
fgc.save(f"{out}/icon_B_fg.png")

prev = Image.new("RGB", (N * 2 + 60, N), (255, 255, 255))
prev.paste(a, (0, 0))
prev.paste(img.convert("RGB"), (N + 60, 0))
prev.resize((prev.width // 3, prev.height // 3)).save(f"{out}/preview.png")
