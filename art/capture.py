"""The interface cut out of a matte pair that art/capture.sh took, its alpha rebuilt.
Usage, in a mod's art script:
  sys.path.insert(0, '<repo>/art'); from capture import cut
  cut('<mod>/art/work/captures', '<name>', (x0, y0, x1, y1)) -> an RGBA image
A matte pair is the interface captured over a black then a white full-screen window: per pixel,
alpha = 1 - (white - black) and colour = black / alpha, so a cut keeps the game's own
transparency."""

import numpy as np
from PIL import Image

def cut(captures, name, box):
  """Cuts <captures>/<name>-black.png and -white.png to box, then to what is opaque in it. box is in
    1920x1080 coordinates whatever the captures' size, measured from the right edge when it lies
    in the right half: the interface docks to the edges and does not scale exactly with the
    window."""
  black, white = (Image.open(f'{captures}/{name}-{c}.png').convert('RGB')
          for c in ('black', 'white'))
  k = black.height / 1080
  x0, y0, x1, y1 = box
  xs = (black.width - (1920 - x0) * k,
     black.width - (1920 - x1) * k) if x0 >= 960 else (x0 * k, x1 * k)
  box = (round(xs[0]), round(y0 * k), round(xs[1]), round(y1 * k))

  b = np.asarray(black.crop(box), dtype=np.float32)
  w = np.asarray(white.crop(box), dtype=np.float32)
  alpha = np.clip(1 - (w - b).mean(axis=2) / 255, 0, 1)
  alpha[alpha < .03] = 0
  rgb = np.clip(b / np.maximum(alpha, .02)[..., None], 0, 255)

  im = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), 'RGBA')
  return im.crop(im.getbbox())
