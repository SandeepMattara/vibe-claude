"""Dàn ảnh App Store (iPhone 6,9") từ ảnh chụp simulator trong raw/.

Chạy: python3 make_screenshots.py          -> iPhone 6,9" (1320x2868) từ raw/
      python3 make_screenshots.py ipad     -> iPad 13" (2064x2752) từ raw-ipad/
(cần Pillow)
Ảnh chụp lấy bằng: flutter drive ... (xem README.md)
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

DIR = os.path.dirname(os.path.abspath(__file__))
IPAD = False  # app chỉ chạy trên iPhone
RAW = os.path.join(DIR, "raw-ipad" if IPAD else "raw")
OUT = os.path.join(DIR, "screenshots", "ipad-13" if IPAD else "iphone-6.9")
W, H = (2064, 2752) if IPAD else (1320, 2868)
# cỡ chữ tiêu đề/phụ, vị trí ảnh, độ rộng ảnh, bo góc
TITLE, SUB, SHOT_Y, SHOT_W, RADIUS = (
    (120, 62, 470, 0.78, 40) if IPAD else (104, 54, 520, 0.80, 70))
FONT_B = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_R = "/System/Library/Fonts/Supplemental/Arial.ttf"

# (ảnh gốc, tiêu đề, dòng phụ) — theo thứ tự hiển thị trên store
SLIDES = [
    ("01_home", "Truyện ma đọc & nghe", "Truyện chữ · MP3 · Video trong một app"),
    ("03_reader", "Đọc êm, nhớ chỗ đọc", "Chỉnh cỡ chữ, nền giấy, đọc đêm"),
    ("04_short", "Hơn 2.000 truyện ngắn", "Tìm nhanh, đánh dấu đã đọc"),
    ("06_audio_player", "Nghe truyện ma MP3", "Hơn 15.000 truyện, nghe khi tắt màn hình"),
    ("05_audio_list", "Truyện mới mỗi ngày", "Kéo xuống là có truyện mới"),
    ("08_videos", "Xem video truyện ma", "Các kênh YouTube chọn lọc"),
]

TOP, BOTTOM = (26, 6, 12), (139, 30, 63)  # đen -> đỏ rượu (màu theme)


def gradient():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return img


def rounded(im, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, *im.size), r, fill=255)
    out = im.convert("RGBA")
    out.putalpha(m)
    return out


def centered(d, y, text, font, fill):
    w = d.textlength(text, font=font)
    d.text(((W - w) / 2, y), text, font=font, fill=fill)


def slide(raw, title, sub):
    bg = gradient().convert("RGBA")
    d = ImageDraw.Draw(bg)
    centered(d, 170 if IPAD else 200, title, ImageFont.truetype(FONT_B, TITLE), "white")
    centered(d, 330 if IPAD else 345, sub, ImageFont.truetype(FONT_R, SUB), (240, 200, 210))

    shot = Image.open(raw).convert("RGB")
    sw = int(W * SHOT_W)
    sh = int(shot.height * sw / shot.width)
    shot = rounded(shot.resize((sw, sh), Image.LANCZOS), RADIUS)
    x, y = (W - sw) // 2, SHOT_Y
    shadow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 30, x + sw, y + sh + 30), RADIUS, fill=(0, 0, 0, 120))
    bg = Image.alpha_composite(bg, shadow.filter(ImageFilter.GaussianBlur(40)))
    # viền mỏng như khung máy
    frame = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((x - 14, y - 14, x + sw + 14, y + sh + 14), RADIUS + 14, fill=(20, 10, 16, 255))
    bg = Image.alpha_composite(bg, frame)
    bg.alpha_composite(shot, (x, y))
    return bg.convert("RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for name, title, sub in SLIDES:
        raw = os.path.join(RAW, name + ".png")
        if not os.path.exists(raw):
            print("thiếu", raw)
            continue
        n += 1
        slide(raw, title, sub).save(os.path.join(OUT, f"{n:02d}_{name}.png"))
        print("ok", name)


if __name__ == "__main__":
    main()
