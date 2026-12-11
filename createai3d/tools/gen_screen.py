"""Текстура экрана ноутбука для 3D-сцены: дашборд CreateAI (1024x640).
Запуск: python3 tools/gen_screen.py -> assets/screen_gui.png
"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "screen_gui.png")
W, H = 1024, 640
BG = (18, 21, 27, 255)
PANEL = (27, 32, 41, 255)
PANEL2 = (34, 40, 50, 255)
LINE = (52, 60, 72, 255)
AMBER = (232, 163, 61, 255)
TEAL = (111, 211, 192, 255)
GREEN = (157, 196, 106, 255)
RED = (255, 107, 87, 255)
TXT = (232, 237, 242, 255)
DIM = (139, 150, 165, 255)


def font(sz):
    for path in ("/usr/share/fonts/liberation/LiberationSans-Bold.ttf",
                 "/usr/share/fonts/liberation/LiberationSans-Regular.ttf",
                 "/usr/share/fonts/noto/NotoSans-Regular.ttf"):
        try:
            return ImageFont.truetype(path, sz)
        except Exception:
            continue
    return ImageFont.load_default()


img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)
f_title = font(26)
f_chip = font(19)
f_small = font(15)
f_tiny = font(12)

# верхняя полоса ресурсов
d.rectangle([0, 0, W, 64], fill=(24, 28, 35))
d.text((18, 18), "CreateAI 3D", font=f_title, fill=AMBER)
chips = [("$10 431 325", TEAL), ("101 175 TFLOPS", TEAL), ("353/374 кВт", TXT), ("22°C", TXT), ("+$1554/сек", GREEN), ("5 RP", AMBER)]
x = 230
for label, col in chips:
    tw = d.textlength(label, font=f_chip) + 28
    d.rounded_rectangle([x, 12, x + tw, 52], 10, fill=PANEL2, outline=LINE, width=2)
    d.text((x + 14, 22), label, font=f_chip, fill=col)
    x += tw + 10

# карта стоек слева
d.rounded_rectangle([16, 80, 620, 520], 12, fill=PANEL, outline=LINE, width=2)
d.text((32, 94), "КАРТА СТОЕК", font=f_chip, fill=AMBER)
occ = [4, 6, 5, 6, 6, 4, 0, 3, 5, 2, 4, 3, 3, 5, 2, 4, 6, 3]
temps = [37, 50, 84, 42, 25, 34, 22, 26, 39, 52, 31, 61, 57, 36, 49, 28, 41, 54]
for i in range(18):
    cx = 32 + (i % 6) * 96
    cy = 128 + (i // 6) * 126
    hot = temps[i] >= 78
    border = RED if hot else (AMBER if i == 4 else LINE)
    d.rounded_rectangle([cx, cy, cx + 84, cy + 108], 8, fill=(40, 28, 30) if hot else PANEL2, outline=border, width=3 if (hot or i == 4) else 2)
    d.text((cx + 10, cy + 8), "R-%d" % (i + 1), font=f_chip, fill=TXT)
    d.text((cx + 10, cy + 34), "%d/6" % occ[i], font=f_small, fill=DIM)
    # пипсы слотов
    for s in range(6):
        px = cx + 10 + s * 12
        col = RED if (hot and s < occ[i]) else (TEAL if s < occ[i] else (70, 78, 90))
        d.rounded_rectangle([px, cy + 58, px + 9, cy + 70], 2, fill=col)
    d.text((cx + 10, cy + 78), "%d°C" % temps[i], font=f_small, fill=RED if hot else TEAL)
d.text((32, 492), "R-3: 84°C — перегрев", font=f_small, fill=RED)

# деталь стойки справа
d.rounded_rectangle([636, 80, W - 16, 520], 12, fill=PANEL, outline=LINE, width=2)
d.text((654, 94), "СТОЙКА R-5", font=f_title, fill=TXT)
d.text((654, 128), "6/6 занято · 25°C · 4096 TF", font=f_small, fill=DIM)
for s in range(6):
    sy = 162 + s * 56
    d.rounded_rectangle([654, sy, W - 32, sy + 46], 8, fill=PANEL2, outline=LINE, width=1)
    d.text((666, sy + 6), "TPU×4 · 128C · 8192GB", font=f_small, fill=TXT)
    d.text((666, sy + 26), "25°C · OC 0%", font=f_tiny, fill=TEAL)
    d.rounded_rectangle([W - 150, sy + 8, W - 44, sy + 30], 6, fill=AMBER)
    d.text((W - 132, sy + 12), "Снять", font=f_tiny, fill=(20, 16, 10))

# нижний док
dock = ["Обзор", "Серверы", "Стойки", "Обучение", "Модели", "Наука", "Заказы"]
x = 230
for i, label in enumerate(dock):
    active = i == 2
    tw = d.textlength(label, font=f_chip) + 30
    d.rounded_rectangle([x, H - 62, x + tw, H - 18], 12, fill=AMBER if active else PANEL2, outline=AMBER if active else LINE, width=2)
    d.text((x + 15, H - 50), label, font=f_chip, fill=(20, 16, 10) if active else TXT)
    x += tw + 10
d.text((18, H - 48), "Обучение: idle", font=f_small, fill=DIM)

img.save(OUT)
print("SCREEN_TEX", OUT, img.size)
