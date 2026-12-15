"""《耳证》应用图标。用系统 Python 和 Pillow 从同一组贝塞尔曲线生成各平台尺寸。"""
from pathlib import Path
from PIL import Image, ImageDraw

TARGET = Path(__file__).resolve().parents[1] / 'game/art/identity'
INK = '#102126'
GOLD = '#f4d499'
RED = '#ff6948'
S = 4
SIZE = 512 * S


def mark():
    img = Image.new('RGBA', (SIZE, SIZE))
    draw = ImageDraw.Draw(img)

    def stroke(start, curves, width, color):
        pts = [start]
        for a, b, end in curves:
            origin = pts[-1]
            for i in range(1, 65):
                t = i / 64
                u = 1 - t
                pts.append(tuple(u**3 * x + 3*u*u*t * y + 3*u*t*t * z + t**3 * w
                                 for x, y, z, w in zip(origin, a, b, end)))
        draw.line([(round(x*S), round(y*S)) for x, y in pts], fill=color, width=S*width, joint='curve')
        for x, y in (pts[0], pts[-1]):
            draw.circle((x*S, y*S), width*S/2, fill=color)

    # 外耳轮、耳垂与内耳蜗；开口让出一条向内传递的录音波形。
    stroke((143, 195), [((151, 118), (207, 79), (277, 79)),
                         ((358, 79), (416, 141), (411, 216)),
                         ((407, 282), (350, 307), (334, 352)),
                         ((318, 403), (298, 434), (251, 434)),
                         ((214, 434), (189, 411), (185, 378))], 38, GOLD)
    stroke((222, 196), [((235, 142), (319, 140), (335, 201)),
                         ((344, 236), (325, 255), (306, 271)),
                         ((280, 292), (267, 309), (264, 339))], 32, GOLD)
    for x, h in ((84, 11), (128, 40), (172, 18), (216, 52), (260, 8)):
        stroke((x, 283-h), [((x, 283-h), (x, 283+h), (x, 283+h))], 26, RED)
    return img


def resize(img, size):
    return img.resize((size, size), Image.Resampling.LANCZOS)


def main():
    TARGET.mkdir(exist_ok=True, parents=True)
    symbol = mark()
    base = Image.new('RGBA', symbol.size)
    d = ImageDraw.Draw(base)
    d.rounded_rectangle((0, 0, SIZE-1, SIZE-1), 105*S, fill=INK)
    d.rounded_rectangle((17*S, 17*S, 495*S, 495*S), 88*S, outline='#627367', width=5*S)
    base.alpha_composite(symbol)
    icon = resize(base, 512)
    icon.save(TARGET/'earwitness.png')
    icon.save(TARGET/'earwitness.ico', sizes=[(n, n) for n in (16, 32, 48, 64, 128, 256)])
    resize(base, 192).save(TARGET/'launcher.png')
    bg = Image.new('RGB', (432,432), INK)
    bg.save(TARGET/'back.png')
    fg = Image.new('RGBA', (432,432))
    fg.alpha_composite(resize(symbol, 324), (54,54))
    fg.save(TARGET/'front.png')
    mono = Image.new('RGBA', fg.size, 'white')
    mono.putalpha(fg.getchannel('A'))
    mono.save(TARGET/'mono.png')


if __name__ == '__main__':
    main()
