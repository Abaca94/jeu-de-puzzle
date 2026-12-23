"""Relief réel (tuiles « Terrain Tiles », AWS Open Data) en grilles métriques locales."""
import io, math, os, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'dem')
def tile(z, x, y):
    p = f'{D}/{z}-{x}-{y}.png'
    if not os.path.exists(p):
        b = urllib.request.urlopen(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{z}/{x}/{y}.png', timeout=60).read()
        open(p, 'wb').write(b)
    a = np.asarray(Image.open(p).convert('RGB')).astype(np.float32)
    return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
class Relief:
    """x = est, y = nord, en mètres depuis (lat, lon)."""
    def __init__(s, lat, lon, z, x0, x1, y0, y1):
        s.lat, s.lon, s.z = lat, lon, z; s.R = 6371000 * math.pi / 180; s.n = 256 * 2 ** z
        px, py = s.pix(np.array([x0, x1]), np.array([y1, y0]))
        a, b, c, d = [int(v // 256) for v in (px[0], px[1], py[0], py[1])]
        T = [(x, y) for y in range(c, d + 1) for x in range(a, b + 1)]
        with ThreadPoolExecutor(16) as e: R = list(e.map(lambda t: tile(z, *t), T))
        w = b - a + 1; s.a = np.vstack([np.hstack(R[i * w:(i + 1) * w]) for i in range(d - c + 1)]); s.ox, s.oy = a * 256, c * 256
    def pix(s, x, y):
        lon = s.lon + x / (s.R * math.cos(math.radians(s.lat))); la = np.radians(s.lat + y / s.R)
        return (lon + 180) / 360 * s.n, (1 - np.arcsinh(np.tan(la)) / math.pi) / 2 * s.n
    def h(s, x, y, order=3):
        px, py = s.pix(np.asarray(x, float), np.asarray(y, float))
        return map_coordinates(s.a, [py - s.oy - .5, px - s.ox - .5], order=order, mode='nearest', output=np.float32)
def loc(lat, lon, la, lo): R = 6371000 * math.pi / 180; return (lo - lon) * R * math.cos(math.radians(lat)), (la - lat) * R
