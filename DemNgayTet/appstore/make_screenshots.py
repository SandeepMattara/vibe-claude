"""Dàn ảnh App Store từ ảnh chụp simulator iPhone 17 (6,3") trong raw/.

Chạy: python3 make_screenshots.py   (cần Pillow)
Ra 2 bộ cùng nội dung:
  screenshots/iphone-6.3/  1206x2622  (iPhone 6,3")
  screenshots/ipad-13/     2064x2752  (iPad 13" — phóng từ ảnh iPhone, không chụp iPad riêng)
Ảnh gốc lấy bằng integration test (xem README.md).
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

DIR = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(DIR, "raw")
FONT_B = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_R = "/System/Library/Fonts/Supplemental/Arial.ttf"

# (thư mục, rộng, cao, cỡ tiêu đề, cỡ dòng phụ, y tiêu đề, y dòng phụ, y ảnh, tỉ lệ rộng ảnh, bo góc)
TARGETS = [
    ("iphone-6.3", 1206, 2622, 92, 48, 180, 310, 470, 0.80, 64),
    # iPad: ảnh iPhone đặt giữa, cao gần hết khung để chữ trên ảnh vẫn đọc được.
    ("ipad-13", 2064, 2752, 116, 60, 150, 300, 450, 0.49, 56),
]

# (ảnh gốc, tiêu đề, dòng phụ) — theo thứ tự hiển thị trên store
SLIDES = [
    ("01_home", "Đếm ngược tới Tết", "Tết Đinh Mùi 2027 · từng ngày"),
    ("02_calendar", "Lịch âm dương mỗi ngày", "Ngày lễ · lịch họp · việc cần làm"),
    ("03_tuvi", "Lá số Tử Vi & Bát Tự", "Lập ngay trên máy, luận giải chi tiết"),
    ("04_tarot", "Tarot đầu năm", "Trải bài ba lá cho câu hỏi của bạn"),
    ("05_hailoc", "Hái lộc đầu xuân", "Gieo quẻ, nhận lời chúc an yên"),
    ("06_camnang", "Cẩm nang Tết Việt", "Phong tục, mâm cỗ, lời chúc"),
    ("07_settings", "9 màu giao diện", "Sáng/tối theo máy · widget màn hình chính"),
]

TOP, BOTTOM = (156, 28, 28), (222, 150, 20)  # đỏ Tết -> vàng


def gradient(w, h):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return img


def rounded(im, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, *im.size), r, fill=255)
    out = im.convert("RGBA")
    out.putalpha(m)
    return out


def centered(d, w, y, text, font, fill):
    d.text(((w - d.textlength(text, font=font)) / 2, y), text, font=font, fill=fill)


def slide(raw, title, sub, w, h, t_size, s_size, t_y, s_y, shot_y, shot_w, radius):
    bg = gradient(w, h).convert("RGBA")
    d = ImageDraw.Draw(bg)
    centered(d, w, t_y, title, ImageFont.truetype(FONT_B, t_size), "white")
    centered(d, w, s_y, sub, ImageFont.truetype(FONT_R, s_size), (255, 236, 200))

    shot = Image.open(raw).convert("RGB")
    sw = int(w * shot_w)
    sh = int(shot.height * sw / shot.width)
    shot = rounded(shot.resize((sw, sh), Image.LANCZOS), radius)
    x, y = (w - sw) // 2, shot_y
    shadow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 30, x + sw, y + sh + 30), radius, fill=(0, 0, 0, 120))
    bg = Image.alpha_composite(bg, shadow.filter(ImageFilter.GaussianBlur(40)))
    # viền tối như khung máy
    frame = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((x - 14, y - 14, x + sw + 14, y + sh + 14), radius + 14, fill=(30, 12, 8, 255))
    bg = Image.alpha_composite(bg, frame)
    bg.alpha_composite(shot, (x, y))
    return bg.convert("RGB")


def main():
    for folder, w, h, *style in TARGETS:
        out = os.path.join(DIR, "screenshots", folder)
        os.makedirs(out, exist_ok=True)
        for i, (name, title, sub) in enumerate(SLIDES, 1):
            raw = os.path.join(RAW, name + ".png")
            if not os.path.exists(raw):
                print("thiếu", raw)
                continue
            path = os.path.join(out, f"{i:02d}_{name}.png")
            slide(raw, title, sub, w, h, *style).save(path)
            print(path)


if __name__ == "__main__":
    main()
