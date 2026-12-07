"""Gera os ícones de todas as plataformas a partir do logo oficial.

Fontes (as mesmas do site): ../public/icons/icon-512.png (cantos arredondados)
e ../public/icons/maskable-512.png (quadrado cheio, para o sistema recortar).
Uso, dentro de flutter_app/:  python3 tool/gerar_icones.py
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, '..', 'public', 'icons')
L = Image.LANCZOS

rounded = Image.open(os.path.join(SRC, 'icon-512.png')).convert('RGBA')
full = Image.open(os.path.join(SRC, 'maskable-512.png')).convert('RGB')


def p(*parts):
    path = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


def save(img, *parts):
    img.save(p(*parts), optimize=True)


def rr(size):
    return rounded.resize((size, size), L)


def fb(size):
    return full.resize((size, size), L)


def circle(size):
    img = fb(size).convert('RGBA')
    mask = Image.new('L', (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    img.putalpha(mask.resize((size, size), L))
    return img


# Logo usado dentro do app (abertura, topo): nítido até em telas 3x.
save(rr(512), 'assets', 'brand', 'logo.png')

# Android: ícone clássico, redondo e adaptativo (fundo = arte cheia,
# conteúdo já fica dentro da zona segura de 66/108).
dens = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for d, k in dens.items():
    res = ('android', 'app', 'src', 'main', 'res', f'mipmap-{d}')
    save(rr(round(48 * k)), *res, 'ic_launcher.png')
    save(circle(round(48 * k)), *res, 'ic_launcher_round.png')
    save(fb(round(108 * k)), *res, 'ic_launcher_background.png')
adaptive = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@android:color/transparent" />
</adaptive-icon>
"""
for name in ('ic_launcher', 'ic_launcher_round'):
    with open(p('android', 'app', 'src', 'main', 'res', 'mipmap-anydpi-v26', f'{name}.xml'), 'w') as f:
        f.write(adaptive)

# iOS: quadrado cheio e sem transparência (o iOS arredonda sozinho).
ios = ('ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
for img in json.load(open(p(*ios, 'Contents.json')))['images']:
    px = round(float(img['size'].split('x')[0]) * int(img['scale'][0]))
    save(fb(px), *ios, img['filename'])

# macOS: padrão da Apple, arte arredondada de 824/1024 com sombra suave.
def mac(size):
    canvas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    art = rounded.resize((824, 824), L)
    shadow = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 90), (100, 112), art.split()[3])
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(14)))
    canvas.alpha_composite(art, (100, 100))
    return canvas.resize((size, size), L)
for s in (16, 32, 64, 128, 256, 512, 1024):
    save(mac(s), 'macos', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', f'app_icon_{s}.png')

# Windows: .ico com vários tamanhos.
rr(256).save(p('windows', 'runner', 'resources', 'app_icon.ico'), sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])

# Linux: ícone da janela/lançador.
save(rr(256), 'linux', 'runner', 'resources', 'app_icon.png')

# Web / PWA.
save(rr(32), 'web', 'favicon.png')
rr(64).save(p('web', 'favicon.ico'), sizes=[(16, 16), (32, 32), (48, 48), (64, 64)])
save(rr(192), 'web', 'icons', 'Icon-192.png')
save(rr(512), 'web', 'icons', 'Icon-512.png')
save(fb(192), 'web', 'icons', 'Icon-maskable-192.png')
save(fb(512), 'web', 'icons', 'Icon-maskable-512.png')
save(fb(180), 'web', 'icons', 'apple-touch-icon.png')  # iPhone: sem cantos transparentes
print('ícones gerados')
