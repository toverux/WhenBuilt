"""Captures to the pieces store.py composes. Usage: python3 art/cut.py (after art/capture.sh)
Reads art/work/captures/, writes art/work/cuts/panel-<name>.png, art/work/cuts/notification.png and
art/work/scenes/<name>.jpg.
A matte pair is the interface captured over a black then a white full-screen window: per pixel,
alpha = 1 - (white - black) and colour = black / alpha, so a cut keeps the game's own transparency."""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CAP, CUTS, SCENES = f'{HERE}/work/captures', f'{HERE}/work/cuts', f'{HERE}/work/scenes'
PANELS = ['site', 'built', 'DomeBasic', 'MartianUniversity', 'HydroponicFarm', 'Apartments']

def matte(name, box):
    """box is in 1920x1080 coordinates whatever the captures' size, measured from the right edge
    when it lies in the right half: the interface docks to the edges and does not scale exactly
    with the window."""
    black, white = (Image.open(f'{CAP}/{name}-{c}.png').convert('RGB') for c in ('black', 'white'))
    k = black.height / 1080
    x0, y0, x1, y1 = box
    xs = (black.width - (1920 - x0) * k, black.width - (1920 - x1) * k) if x0 >= 960 else (x0 * k, x1 * k)
    box = (round(xs[0]), round(y0 * k), round(xs[1]), round(y1 * k))
    b = np.asarray(black.crop(box), dtype=np.float32)
    w = np.asarray(white.crop(box), dtype=np.float32)
    alpha = np.clip(1 - (w - b).mean(axis=2) / 255, 0, 1)
    alpha[alpha < .03] = 0
    rgb = np.clip(b / np.maximum(alpha, .02)[..., None], 0, 255)
    im = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), 'RGBA')
    return im.crop(im.getbbox())

def notification():
    """The "Construction Complete" row. In game its bar is about 80% opaque all along and fades out
    to the right, a smudge over a bright scene: here the bar keeps its own colour at full opacity up
    to the end of the text, then fades out over the game's own length."""
    a = np.asarray(matte('built', (0, 64, 640, 420)), dtype=np.float32)
    al = a[..., 3] / 255
    band = np.nonzero(al[:, int(al.shape[1] * .6)] > .25)[0]          # the bar's rows
    top, bottom = max(band[0] - 16, 0), min(band[-1] + 16, al.shape[0])
    a, al = a[top:bottom], al[top:bottom]
    text_end = np.nonzero(((a[..., :3].mean(axis=2) > 215) & (al > .9)).any(axis=0))[0].max()
    start, end = text_end + 30, np.nonzero((al > .12).any(axis=0))[0].max()
    xs = np.arange(al.shape[1])
    fade = np.clip((end - xs) / (end - start), 0, 1)
    rows = (al[:, text_end + 8:start - 4].mean(axis=1) > .3)[:, None]
    shape = np.where(xs[None, :] >= start - 4, rows.astype(np.float32), np.clip((al - .12) / .2, 0, 1))
    colour = a[..., :3].copy()
    colour[:, start - 4:] = np.median(a[:, text_end + 8:start - 4, :3], axis=1, keepdims=True)
    out = Image.fromarray(np.dstack([colour, shape * fade[None, :] * 255]).astype(np.uint8), 'RGBA')
    return out.crop(out.getbbox())

os.makedirs(CUTS, exist_ok=True)
os.makedirs(SCENES, exist_ok=True)
for name in PANELS:
    matte(name, (1380, 64, 1920, 1015)).save(f'{CUTS}/panel-{name}.png')
notification().save(f'{CUTS}/notification.png')
for name in ('site', 'built', 'dome'):
    Image.open(f'{CAP}/{name}-clean.png').convert('RGB').save(f'{SCENES}/{name}.jpg', quality=92)
for d in (CUTS, SCENES):
    for n in sorted(os.listdir(d)):
        print(os.path.relpath(f'{d}/{n}', HERE), Image.open(f'{d}/{n}').size, os.path.getsize(f'{d}/{n}') // 1024, 'KB')
