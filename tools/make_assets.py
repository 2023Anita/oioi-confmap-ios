#!/usr/bin/env python3
"""Generate asset catalogs for the iOS app from the approved design + web build (re-runnable).
  • Shared/Flags.xcassets/flag-<cc>.imageset — round-ready 1:1 flags (flag-icons MIT) as 192 px PNG
    (SVG→PNG with cairosvg; Xcode's SVG renderer is a subset, so PNGs avoid surprises), + flag-xx.
  • ConfMap/Resources/Assets.xcassets — AppIcon (neutral badge icon, approved 2026-12-03),
    EarthNight (NASA Black Marble, 4096×2048), AccentColor, LaunchBackground.
  • ConfMapWidgets/Assets.xcassets — AccentColor, WidgetBackground.
python3 tools/make_assets.py
"""
import json, os, shutil, glob
import cairosvg
from PIL import Image

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(APP)
FLAGS = os.path.join(ROOT, 'oioi-confmap', 'public', 'flags', '1x1')
DESIGN = os.path.join(ROOT, 'ios-design', 'v1')

def write(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f: json.dump(obj, f, indent=2); f.write('\n')

INFO = {"info": {"author": "xcode", "version": 1}}

def colorset(path, hex_, alpha=1.0):
    r, g, b = (int(hex_[i:i+2], 16) / 255 for i in (1, 3, 5))
    write(os.path.join(path, 'Contents.json'), {**INFO, "colors": [{"idiom": "universal", "color": {
        "color-space": "srgb", "components": {"red": f"{r:.3f}", "green": f"{g:.3f}", "blue": f"{b:.3f}", "alpha": f"{alpha:.3f}"}}}]})

def flags():
    cat = os.path.join(APP, 'Shared', 'Flags.xcassets')
    shutil.rmtree(cat, ignore_errors=True)
    write(os.path.join(cat, 'Contents.json'), INFO)
    n = 0
    for svg in sorted(glob.glob(os.path.join(FLAGS, '*.svg'))):
        cc = os.path.splitext(os.path.basename(svg))[0].lower()
        d = os.path.join(cat, f'flag-{cc}.imageset')
        os.makedirs(d, exist_ok=True)
        png = os.path.join(d, f'flag-{cc}.png')
        cairosvg.svg2png(url=svg, write_to=png, output_width=192, output_height=192)
        Image.open(png).convert('RGB').save(png, optimize=True)
        write(os.path.join(d, 'Contents.json'), {**INFO, "images": [{"idiom": "universal", "filename": f'flag-{cc}.png', "scale": "1x"}],
                                                 "properties": {"preserves-vector-representation": False}})
        n += 1
    print('flags', n)

def app_assets():
    cat = os.path.join(APP, 'ConfMap', 'Resources', 'Assets.xcassets')
    write(os.path.join(cat, 'Contents.json'), INFO)
    icon = os.path.join(cat, 'AppIcon.appiconset')
    os.makedirs(icon, exist_ok=True)
    Image.open(os.path.join(DESIGN, 'AppIcon-1024-neutral.png')).convert('RGB').save(os.path.join(icon, 'AppIcon-1024.png'))
    write(os.path.join(icon, 'Contents.json'), {**INFO, "images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "AppIcon-1024.png"}]})
    earth = os.path.join(cat, 'EarthNight.imageset')
    os.makedirs(earth, exist_ok=True)
    shutil.copy(os.path.join(DESIGN, 'src', 'assets', 'earth-night.jpg'), os.path.join(earth, 'earth-night.jpg'))
    write(os.path.join(earth, 'Contents.json'), {**INFO, "images": [{"idiom": "universal", "filename": "earth-night.jpg", "scale": "1x"}]})
    colorset(os.path.join(cat, 'AccentColor.colorset'), '#4FF5FF')
    colorset(os.path.join(cat, 'LaunchBackground.colorset'), '#050A18')
    w = os.path.join(APP, 'ConfMapWidgets', 'Assets.xcassets')
    write(os.path.join(w, 'Contents.json'), INFO)
    colorset(os.path.join(w, 'AccentColor.colorset'), '#4FF5FF')
    colorset(os.path.join(w, 'WidgetBackground.colorset'), '#0E2A44')
    print('assets ok')

if __name__ == '__main__':
    flags(); app_assets()
