"""Генерация плоских PNG-иконок для GUI CreateAI 3D (96x96, прозрачный фон).
Запуск: python3 tools/gen_icons.py   (выход: assets/icons/*.png)
"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "icons")
os.makedirs(OUT, exist_ok=True)
S = 96
AMBER = (232, 163, 61, 255)
TEAL = (111, 211, 192, 255)
STEEL = (199, 208, 216, 255)
DARK = (46, 53, 62, 255)
DARK2 = (62, 70, 80, 255)
RED = (255, 107, 87, 255)
GREEN = (157, 196, 106, 255)
PURPLE = (180, 140, 224, 255)
BLUE = (110, 170, 255, 255)
WHITE = (240, 244, 248, 255)


def font(sz):
    try:
        return ImageFont.load_default(size=sz)
    except Exception:
        return ImageFont.load_default()


def new():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))
    print("icon", name)


def rr(d, box, r, **kw):
    d.rounded_rectangle(box, radius=r, **kw)


# ---- стойка сервера (шкаф с юнитами)
def i_rack():
    img, d = new()
    rr(d, [22, 8, 74, 88], 5, fill=DARK, outline=STEEL, width=4)
    for i in range(5):
        y0 = 16 + i * 14
        rr(d, [30, y0, 66, y0 + 9], 2, fill=DARK2)
        c = [AMBER, TEAL, GREEN, TEAL, AMBER][i]
        d.ellipse([34, y0 + 3, 39, y0 + 8], fill=c)
    save(img, "rack")


def i_server():
    img, d = new()
    for i in range(3):
        y0 = 14 + i * 24
        rr(d, [12, y0, 84, y0 + 20], 4, fill=DARK, outline=STEEL, width=4)
        d.ellipse([20, y0 + 7, 27, y0 + 14], fill=TEAL if i != 1 else AMBER)
        d.ellipse([32, y0 + 7, 39, y0 + 14], fill=GREEN)
        rr(d, [48, y0 + 6, 76, y0 + 14], 3, fill=DARK2)
    save(img, "server")


def i_chip():
    img, d = new()
    rr(d, [28, 28, 68, 68], 6, fill=DARK, outline=TEAL, width=5)
    rr(d, [40, 40, 56, 56], 3, fill=TEAL)
    for x in (38, 48, 58):
        d.line([x, 28, x, 14], fill=STEEL, width=4)
        d.line([x, 68, x, 82], fill=STEEL, width=4)
    for y in (38, 48, 58):
        d.line([28, y, 14, y], fill=STEEL, width=4)
        d.line([68, y, 82, y], fill=STEEL, width=4)
    save(img, "chip")


def i_cpu():
    img, d = new()
    rr(d, [30, 30, 66, 66], 5, fill=DARK, outline=AMBER, width=5)
    rr(d, [41, 41, 55, 55], 3, fill=AMBER)
    for x in (40, 48, 56):
        d.line([x, 30, x, 16], fill=STEEL, width=4)
        d.line([x, 66, x, 80], fill=STEEL, width=4)
    for y in (40, 48, 56):
        d.line([30, y, 16, y], fill=STEEL, width=4)
        d.line([66, y, 80, y], fill=STEEL, width=4)
    save(img, "cpu")


def i_brain():
    img, d = new()
    # боковой срез мозга: большой овал + извилинные дуги + ствол
    d.ellipse([18, 14, 80, 66], fill=PURPLE)
    d.ellipse([52, 8, 84, 54], fill=PURPLE)
    for (box, a0, a1) in [([28,22,52,44],20,200), ([44,20,68,44],0,180), ([30,40,54,60],160,340), ([52,38,72,58],20,200)]:
        d.arc(box, a0, a1, fill=(90,55,140,255), width=4)
    d.rounded_rectangle([42, 62, 56, 86], radius=5, fill=PURPLE)
    d.line([49, 62, 49, 82], fill=(90,55,140,255), width=3)
    save(img, "brain")
def i_flask():
    img, d = new()
    d.polygon([(40, 12), (56, 12), (56, 36), (76, 68), (72, 82), (24, 82), (20, 68), (40, 36)], fill=DARK, outline=TEAL, width=4)
    d.polygon([(30, 62), (66, 62), (72, 76), (24, 76)], fill=TEAL)
    for (x, y) in [(42, 50), (54, 56), (48, 44)]:
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=WHITE)
    save(img, "flask")


def i_users():
    img, d = new()
    d.ellipse([30, 18, 58, 46], fill=AMBER)
    d.pieslice([22, 48, 66, 92], 180, 360, fill=AMBER)
    d.ellipse([58, 26, 80, 48], fill=TEAL)
    d.pieslice([54, 52, 86, 84], 180, 360, fill=TEAL)
    save(img, "users")


def i_cart():
    img, d = new()
    d.line([10, 18, 22, 18], fill=STEEL, width=6)
    d.polygon([(22, 18), (80, 18), (74, 52), (28, 52)], outline=AMBER, width=5)
    d.ellipse([32, 66, 44, 78], fill=STEEL)
    d.ellipse([62, 66, 74, 78], fill=STEEL)
    rr(d, [34, 28, 46, 40], 2, fill=AMBER)
    rr(d, [52, 28, 64, 40], 2, fill=TEAL)
    save(img, "cart")


def i_box():
    img, d = new()
    d.polygon([(48, 10), (84, 28), (84, 64), (48, 84), (12, 64), (12, 28)], fill=DARK, outline=STEEL, width=4)
    d.polygon([(48, 10), (84, 28), (48, 46), (12, 28)], fill=DARK2)
    d.line([48, 46, 48, 84], fill=STEEL, width=4)
    d.line([12, 28, 48, 46], fill=STEEL, width=3)
    d.line([84, 28, 48, 46], fill=STEEL, width=3)
    save(img, "box")


def i_wrench():
    img, d = new()
    d.line([30, 66, 58, 38], fill=STEEL, width=11)
    d.ellipse([52, 14, 82, 44], outline=STEEL, width=9)
    d.polygon([(62, 10), (84, 10), (78, 26), (66, 28)], fill=(0, 0, 0, 0))
    d.ellipse([22, 62, 40, 80], outline=STEEL, width=8)
    save(img, "wrench")


def i_coin():
    img, d = new()
    d.ellipse([14, 14, 82, 82], fill=AMBER, outline=(255, 207, 135, 255), width=4)
    d.ellipse([24, 24, 72, 72], outline=(160, 105, 30, 255), width=3)
    f = font(44)
    d.text((38, 26), "$", font=f, fill=(90, 58, 10, 255))
    save(img, "coin")


def i_bolt():
    img, d = new()
    d.polygon([(54, 6), (24, 52), (44, 52), (38, 90), (74, 40), (52, 40)], fill=AMBER, outline=(255, 207, 135, 255))
    save(img, "bolt")


def i_thermo():
    img, d = new()
    rr(d, [40, 8, 56, 62], 8, fill=DARK, outline=STEEL, width=4)
    rr(d, [45, 30, 51, 62], 3, fill=RED)
    d.ellipse([32, 58, 64, 90], fill=DARK, outline=STEEL, width=4)
    d.ellipse([41, 67, 55, 81], fill=RED)
    save(img, "thermo")


def i_chart():
    img, d = new()
    d.line([14, 14, 14, 82], fill=STEEL, width=5)
    d.line([14, 82, 86, 82], fill=STEEL, width=5)
    bars = [(24, GREEN, 30), (40, TEAL, 48), (56, AMBER, 38), (72, RED, 58)]
    for x, c, h in bars:
        rr(d, [x, 82 - h, x + 11, 82], 2, fill=c)
    d.line([22, 48, 40, 32], fill=WHITE, width=4)
    d.line([40, 32, 56, 40], fill=WHITE, width=4)
    d.line([56, 40, 76, 20], fill=WHITE, width=4)
    save(img, "chart")


def i_db():
    img, d = new()
    d.rectangle([22, 24, 74, 72], fill=DARK)
    d.line([22, 24, 22, 72], fill=STEEL, width=4)
    d.line([74, 24, 74, 72], fill=STEEL, width=4)
    d.arc([22, 36, 74, 60], 0, 180, fill=TEAL, width=4)
    d.arc([22, 48, 74, 72], 0, 180, fill=STEEL, width=3)
    d.arc([22, 60, 74, 84], 0, 180, fill=STEEL, width=4)
    d.ellipse([22, 12, 74, 36], fill=DARK2, outline=STEEL, width=4)
    save(img, "db")
def i_snow():
    img, d = new()
    cx = cy = 48
    import math
    for a in range(6):
        ang = math.radians(a * 60)
        x2, y2 = cx + 34 * math.cos(ang), cy + 34 * math.sin(ang)
        d.line([cx, cy, x2, y2], fill=BLUE, width=6)
        for t in (0.55, 0.8):
            bx, by = cx + 34 * t * math.cos(ang), cy + 34 * t * math.sin(ang)
            for da in (40, -40, 140, -140):
                a2 = ang + math.radians(da)
                d.line([bx, by, bx + 12 * math.cos(a2), by + 12 * math.sin(a2)], fill=BLUE, width=4)
    save(img, "snow")


def i_net():
    img, d = new()
    nodes = [(48, 16), (18, 36), (78, 36), (30, 72), (66, 72)]
    for (x, y) in [(18, 36), (78, 36), (30, 72), (66, 72)]:
        d.line([48, 16, x, y], fill=STEEL, width=4)
    d.line([18, 36, 30, 72], fill=STEEL, width=3)
    d.line([78, 36, 66, 72], fill=STEEL, width=3)
    d.line([30, 72, 66, 72], fill=STEEL, width=3)
    for i, (x, y) in enumerate(nodes):
        c = [AMBER, TEAL, GREEN, BLUE, RED][i]
        d.ellipse([x - 10, y - 10, x + 10, y + 10], fill=c, outline=WHITE, width=2)
    save(img, "net")


def i_play():
    img, d = new()
    d.polygon([(30, 16), (30, 80), (80, 48)], fill=GREEN)
    save(img, "play")


def i_close():
    img, d = new()
    d.line([22, 22, 74, 74], fill=RED, width=10)
    d.line([74, 22, 22, 74], fill=RED, width=10)
    save(img, "close")


def i_save():
    img, d = new()
    rr(d, [16, 14, 80, 82], 6, fill=DARK, outline=STEEL, width=4)
    rr(d, [28, 14, 62, 38], 2, fill=DARK2)
    rr(d, [28, 52, 68, 82], 2, fill=BLUE)
    save(img, "save")


def i_trash():
    img, d = new()
    d.polygon([(24, 28), (72, 28), (66, 84), (30, 84)], fill=DARK, outline=RED, width=4)
    rr(d, [36, 14, 60, 26], 3, fill=RED)
    d.line([40, 38, 40, 74], fill=STEEL, width=4)
    d.line([48, 38, 48, 74], fill=STEEL, width=4)
    d.line([56, 38, 56, 74], fill=STEEL, width=4)
    save(img, "trash")


def i_gear():
    img, d = new()
    import math
    cx = cy = 48
    for a in range(8):
        ang = math.radians(a * 45)
        x1, y1 = cx + 26 * math.cos(ang), cy + 26 * math.sin(ang)
        x2, y2 = cx + 40 * math.cos(ang), cy + 40 * math.sin(ang)
        d.line([x1, y1, x2, y2], fill=STEEL, width=11)
    d.ellipse([20, 20, 76, 76], fill=STEEL)
    d.ellipse([36, 36, 60, 60], fill=(0, 0, 0, 0), outline=DARK, width=6)
    save(img, "gear")


def i_rocket():
    img, d = new()
    d.ellipse([36, 8, 62, 58], fill=STEEL)
    d.polygon([(36, 44), (20, 72), (38, 66)], fill=RED)
    d.polygon([(62, 44), (78, 72), (60, 66)], fill=RED)
    d.ellipse([41, 24, 57, 40], fill=TEAL, outline=DARK, width=3)
    d.polygon([(42, 66), (56, 66), (49, 88)], fill=AMBER)
    save(img, "rocket")


def i_chat():
    img, d = new()
    rr(d, [12, 18, 84, 58], 10, fill=DARK, outline=TEAL, width=4)
    d.polygon([(28, 56), (28, 76), (48, 56)], fill=DARK, outline=TEAL, width=3)
    for x in (28, 42, 56):
        d.ellipse([x, 32, x + 9, y0] if False else [x, 32, x + 9, 41], fill=TEAL)
    save(img, "chat")


def i_code():
    img, d = new()
    rr(d, [10, 20, 86, 76], 6, fill=DARK, outline=STEEL, width=4)
    d.line([36, 38, 22, 48], fill=AMBER, width=6)
    d.line([22, 48, 36, 58], fill=AMBER, width=6)
    d.line([60, 38, 74, 48], fill=TEAL, width=6)
    d.line([74, 48, 60, 58], fill=TEAL, width=6)
    d.line([52, 34, 44, 62], fill=RED, width=6)
    save(img, "code")


def i_image():
    img, d = new()
    rr(d, [12, 16, 84, 80], 6, fill=DARK, outline=STEEL, width=4)
    d.ellipse([24, 26, 40, 42], fill=AMBER)
    d.polygon([(16, 76), (40, 48), (56, 64), (68, 52), (84, 68), (84, 76)], fill=TEAL)
    save(img, "image")


def i_voice():
    img, d = new()
    rr(d, [38, 10, 58, 52], 10, fill=AMBER)
    d.arc([26, 24, 70, 68], 0, 180, fill=STEEL, width=5)
    d.line([48, 66, 48, 80], fill=STEEL, width=6)
    d.line([32, 84, 64, 84], fill=STEEL, width=6)
    save(img, "voice")


def i_layers():
    img, d = new()
    d.polygon([(48, 10), (88, 32), (48, 54), (8, 32)], fill=TEAL)
    d.polygon([(8, 48), (48, 70), (88, 48), (88, 60), (48, 84), (8, 60)], fill=DARK, outline=TEAL, width=3)
    save(img, "layers")


def i_check():
    img, d = new()
    d.line([16, 50, 40, 74], fill=GREEN, width=11)
    d.line([40, 74, 82, 24], fill=GREEN, width=11)
    save(img, "check")


def i_cursor():
    img, d = new()
    d.polygon([(24, 12), (24, 78), (46, 60), (56, 82), (68, 76), (58, 54), (80, 54)], fill=AMBER, outline=WHITE, width=2)
    save(img, "cursor")


for fn in [i_rack, i_server, i_chip, i_cpu, i_brain, i_flask, i_users, i_cart, i_box,
           i_wrench, i_coin, i_bolt, i_thermo, i_chart, i_db, i_snow, i_net, i_play,
           i_close, i_save, i_trash, i_gear, i_rocket, i_chat, i_code, i_image,
           i_voice, i_layers, i_check, i_cursor]:
    fn()
print("ICONS_DONE", OUT)
