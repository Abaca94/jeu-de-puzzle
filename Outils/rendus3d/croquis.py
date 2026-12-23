"""Croquis au crayon et lavis sépia, tracés trait par trait à partir des scènes 3D.
python croquis.py <scène> <sortie.jpg>   (F-<scène>.png = rendu, P-<scène>.exr = profondeur et normales)"""

import sys
import math
import time
import numpy as np
import cv2
import OpenEXR
from numba import njit

T0 = time.time()
log = lambda *a: print(f"[{time.time()-T0:.0f}s]", *a, flush=True)
name, out = sys.argv[1], sys.argv[2]
# azimut de la caméra, hachures selon la pente (relief) ou selon le plan (architecture), vigueur du ciel, contraste
CFG = dict(
    mont=(5.8, 0, 0.5),
    taj=(0, 0, 0.5),
    paris=(-11.5, 0, 0.55),
    fuji=(-172, 1, 0.5),
    cervin=(-95.5, 1, 0.55),
    canyon=(14, 1, 0.5),
)[name]
rng = np.random.default_rng(5)
MARGE = 24


def etendre(a):
    return cv2.copyMakeBorder(
        np.ascontiguousarray(a), MARGE, MARGE, MARGE, MARGE, cv2.BORDER_REFLECT_101
    )  # le trait doit courir jusqu'au bord


I = etendre(cv2.imread(f"F-{name}.png"))
H, W = I.shape[:2]
G = cv2.cvtColor(I, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255
P = {k: etendre(c.pixels) for p in OpenEXR.File(f"P-{name}.exr").parts for k, c in p.channels.items()}
Z = np.nan_to_num(P["ViewLayer.Depth.Z"], posinf=1e10)
N = np.stack([P[f"ViewLayer.Normal.{a}"] for a in "XYZ"], -1).astype(np.float32)
sky = (Z > 1e6).astype(np.float32)


def blur(a, s):
    return cv2.GaussianBlur(a, (0, 0), s)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(s, seed=0):
    r = np.random.default_rng(seed)
    return cv2.resize(
        r.random((int(H / s) + 2, int(W / s) + 2)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC
    )


# ——— Valeurs : du blanc du papier (0) au plus sombre (1)
B = cv2.bilateralFilter(G, 9, 0.08, 5)
lo, hi = np.percentile(B[sky < 0.5], (1, 98.5))
V = np.clip((B - lo) / (hi - lo), 0, 1)
C = cv2.createCLAHE(2.2, (10, 7)).apply((V * 255).astype(np.uint8)).astype(np.float32) / 255
lc = 0.72 if name == "canyon" else 0.4
V = (1 - lc) * V + lc * C
T = 0.74 * np.clip(1 - V, 0, 1) ** 1.4
J = cv2.bilateralFilter(I.astype(np.float32) / 255, 9, 0.08, 5)
bleu = J[..., 0] - J[..., 2]
bleu = bleu - 0.75 * cv2.resize(
    cv2.GaussianBlur(
        cv2.resize(
            np.where(sky > 0.5, bleu, np.median(bleu[sky > 0.5])).astype(np.float32),
            (256, 171),
            interpolation=cv2.INTER_AREA,
        ),
        (0, 0),
        45,
    ),
    (W, H),
    interpolation=cv2.INTER_CUBIC,
)
p1, p2 = np.percentile(bleu[sky > 0.5], (3, 97))
S = 1 - np.clip((bleu - p1) / (p2 - p1), 0, 1)
T = np.where(sky > 0.5, np.clip(1 - blur(S, 6), 0, 1) ** 1.6 * CFG[2] * 0.5, T * 0.98).astype(np.float32)
# ——— Contours : ruptures de profondeur, d'orientation, puis détails de lumière
q = 1 / np.minimum(Z, 1e6)
lap = np.abs(cv2.Laplacian(blur(q, 0.7), cv2.CV_32F, ksize=3)) / (blur(q, 2) + 1e-9)
ed = smooth(0.03, 0.25, lap)
Nb = cv2.GaussianBlur(N, (0, 0), 1.0)
ln = np.linalg.norm(Nb, axis=2)
g = np.sqrt(
    sum(
        cv2.Sobel(Nb[..., i], cv2.CV_32F, 1, 0) ** 2 + cv2.Sobel(Nb[..., i], cv2.CV_32F, 0, 1) ** 2
        for i in range(3)
    )
)
en = smooth(1.0, 3.0, g)
D1 = blur(G, 0.9) - blur(G, 1.8)
el = smooth(0.008, 0.045, -D1)
zf = dict(fuji=9500, canyon=0).get(name, 1e6)
rough = blur(
    (((1 - ln) > 0.12) & (Z < zf)).astype(np.float32), 16 if name == "fuji" else 9
)  # feuillages, herbes : contours allégés
if name == "paris":
    tour = np.zeros_like(rough)
    tour[:2070, 1500:2480] = 1
    tour = blur(tour, 30) * (1 - blur(sky, 1.5))
    rough = rough * (1 - tour)  # le treillis de la tour n'est pas un feuillage
E = np.maximum(
    ed * (1 - 0.75 * smooth(0.2, 0.5, rough)),
    np.maximum(en * 0.7 * (1 - smooth(0.15, 0.45, rough)), el * 0.85 * (1 - 0.5 * smooth(0.2, 0.5, rough))),
)
T = (T * (1 - 0.16 * smooth(0.2, 0.5, rough))).astype(np.float32)
E = np.where(sky > 0.5, np.minimum(E, ed), E)
E = blur(E, 0.75)
if name == "fuji":
    rough = np.maximum(rough, blur((Z < 60).astype(np.float32), 24) * 1.6)
rg = smooth(0.22, 0.42, rough).astype(np.float32)
D2 = blur(G, 2.2) - blur(G, 6)
E = np.maximum(E * (1 - 0.75 * rg), rg * 0.65 * smooth(0.03, 0.10, -D2)).astype(np.float32)
rg = np.where(sky > 0.5, rg * (name == "fuji"), rg).astype(np.float32)
if name == "paris":
    E = (E * (1 - 0.35 * tour)).astype(np.float32)
    T = (T * (1 - 0.2 * tour)).astype(np.float32)
if name == "cervin":
    loin = (Z > 230).astype(np.float32)
    rg = rg * (1 - 0.4 * loin)
    E = (E * (1 - 0.3 * loin * (1 - ed))).astype(np.float32)
barr = (cv2.dilate(ed * (1 - rg), np.ones((3, 3))) > 0.45).astype(np.uint8)


# ——— Directions
def tenseur(a, s):
    gx, gy = cv2.Sobel(a, cv2.CV_32F, 1, 0), cv2.Sobel(a, cv2.CV_32F, 0, 1)
    xx, yy, xy = blur(gx * gx, s), blur(gy * gy, s), blur(gx * gy, s)
    th = 0.5 * np.arctan2(2 * xy, xx - yy) + np.pi / 2
    coh = np.sqrt((xx - yy) ** 2 + 4 * xy**2) / (xx + yy + 1e-7)
    return th.astype(np.float32), coh


tl, _ = tenseur(blur(E, 0.9), 2.0)
tf, coh = tenseur(blur(G, 2), 11)
amp = blur(np.abs(blur(G, 2) - blur(G, 9)), 11)
coh = coh * smooth(0.006, 0.025, amp)
Ns = cv2.GaussianBlur(N, (0, 0), 5)
az = math.radians(CFG[0])
R = np.array([math.cos(az), -math.sin(az), 0])
F = np.array([math.sin(az), math.cos(az), 0])
nr, nf, nz = Ns @ R.astype(np.float32), Ns @ F.astype(np.float32), Ns[..., 2]
if CFG[1]:
    hx, hy = nr * nz, (1 - nz * nz) + 0.25 * nf * nz + 0.02
    base = np.arctan2(hy, hx) + 0.22  # ligne de plus grande pente
else:
    base = np.where(np.abs(nz) > 0.75, 0.10, np.radians(-58) + 1.15 * nr)
base = np.where(sky > 0.5, -0.32, base)
flat = (nz > 0.985) & (sky < 0.5)
base = np.where(flat, 0.03, base).astype(np.float32)
k = np.clip(coh * 1.5 - 0.5, 0, 0.8) * (sky < 0.5) * (~flat)
if name == "cervin":
    k = k * (1 - 0.75 * loin)
u = (1 - k) * np.cos(2 * base) + k * np.cos(2 * tf)
v = (1 - k) * np.sin(2 * base) + k * np.sin(2 * tf)
th = (0.5 * np.arctan2(blur(v.astype(np.float32), 3), blur(u.astype(np.float32), 3))).astype(np.float32)
log("champs")
# ——— Papier : grain et fibres
tooth = 0.5 * noise(1.6, 1) + 0.3 * noise(3.2, 2) + 0.2 * noise(7, 3)
tooth = (tooth - tooth.mean()) / tooth.std()
grain = np.clip(0.5 + 0.28 * tooth, 0, 1).astype(np.float32)


@njit(cache=True)
def trace(D, A, cell, T, th, barr, rg, E, grain, X, Y, L, rad, pm, gain, off, wob, seed, mode, used):
    """mode 0 : hachures (la pression suit ce qui manque à la valeur voulue) ; mode 1 : contours."""
    np.random.seed(seed)
    h, w = D.shape
    n = 0
    for i in range(len(X)):
        x, y = X[i], Y[i]
        ix, iy = int(x), int(y)
        if mode == 1 and used[iy, ix]:
            continue
        if mode == 0 and T[iy, ix] - A[iy // cell, ix // cell] < 0.025:
            continue
        s = 1.0 if np.random.random() < 0.5 else -1.0
        pts = np.empty((2 * int(L[i]) + 4, 3))
        m = 0
        ph = np.random.random() * 6.28
        fr = 0.03 + 0.03 * np.random.random()
        dev = np.random.normal() * wob
        phi = off + dev
        for side in range(2 if mode == 1 else 1):
            px, py = x, y
            phi += rg[iy, ix] * (mode == 0) * np.random.uniform(-0.9, 0.9)
            a0 = th[iy, ix] + phi
            dx, dy = s * math.cos(a0), s * math.sin(a0)
            if side:
                dx, dy = -dx, -dy
            miss = 0
            st = m
            for t in range(int(L[i] * (1 - 0.6 * rg[iy, ix] * (mode == 0)))):
                jx, jy = int(px), int(py)
                if jx < 1 or jy < 1 or jx >= w - 1 or jy >= h - 1:
                    break
                if mode == 0:
                    if barr[jy, jx] and t > 2:
                        break
                    p = min(pm, max(0.0, (T[jy, jx] - A[jy // cell, jx // cell])) * gain)
                else:
                    e = E[jy, jx]
                    used[max(0, jy - 3) : jy + 4, max(0, jx - 3) : jx + 4] = 1
                    miss = miss + 1 if e < 0.12 else 0
                    if miss > 9:
                        break
                    p = pm * min(1.0, 0.25 + e * 1.1)
                pts[m, 0] = px + wob * 9 * math.sin(ph + t * fr) * (mode == 1)
                pts[m, 1] = py + wob * 9 * math.cos(ph * 1.7 + t * fr * 0.8) * (mode == 1)
                pts[m, 2] = p
                m += 1
                a = th[jy, jx] + phi
                cx, cy = math.cos(a), math.sin(a)
                if cx * dx + cy * dy < 0:
                    cx, cy = -cx, -cy
                f = 0.25 if mode == 0 else 0.5
                dx, dy = dx * (1 - f) + cx * f, dy * (1 - f) + cy * f
                q = math.sqrt(dx * dx + dy * dy) + 1e-9
                dx /= q
                dy /= q
                px += dx
                py += dy
                if mode == 1:  # rester sur la crête du contour
                    bx, by = int(px - dy * 1.2), int(py + dx * 1.2)
                    ex, ey = int(px + dy * 1.2), int(py - dx * 1.2)
                    if 0 < bx < w and 0 < by < h and 0 < ex < w and 0 < ey < h:
                        g = E[by, bx] - E[ey, ex]
                        px -= dy * g * 0.8
                        py += dx * g * 0.8
            if mode == 1 and side == 0:
                sp = m
        if m < (14 + int(30 * rg[iy, ix]) if mode == 1 else 14):
            continue
        if mode == 1:  # ni points ni petites boucles
            ax, ay = (pts[sp - 1, 0], pts[sp - 1, 1]) if sp > 0 else (x, y)
            if math.sqrt((pts[m - 1, 0] - ax) ** 2 + (pts[m - 1, 1] - ay) ** 2) < 0.42 * min(m, 60):
                continue
        n += 1
        r0 = rad * (0.85 + 0.3 * np.random.random())
        prs = 0.8 + 0.35 * np.random.random()
        for j in range(m):
            if mode == 1:
                d1 = (sp - j) if j < sp else (m - j)
                len_ = max(1, sp if j < sp else m - sp)
                env = min(1.0, d1 / (len_ * 0.45 + 4))
            else:
                env = min(1.0, (j + 2) / (m * 0.12 + 2)) * min(1.0, (m - j) / (m * 0.45))
            p = pts[j, 2] * prs * env
            if p < 0.01:
                continue
            r = r0 * (0.7 + 0.5 * min(1.0, p * 1.6))
            x0, x1, y0, y1 = (
                int(pts[j, 0] - r - 1),
                int(pts[j, 0] + r + 2),
                int(pts[j, 1] - r - 1),
                int(pts[j, 1] + r + 2),
            )
            for yy in range(max(0, y0), min(h, y1)):
                for xx in range(max(0, x0), min(w, x1)):
                    d2 = math.sqrt((xx - pts[j, 0]) ** 2 + (yy - pts[j, 1]) ** 2)
                    c = min(1.0, max(0.0, r + 0.45 - d2))
                    if c > 0:
                        c *= p * min(1.0, max(0.0, (p * 1.5 + 0.72 - grain[yy, xx]) * 2.2)) * 0.42
                        o = D[yy, xx]
                        D[yy, xx] = o + (1.25 - o) * c * 0.55
                        A[yy // cell, xx // cell] += (D[yy, xx] - o) / (cell * cell)
    return n


cell = 8


def mk():
    return (np.zeros((H, W), np.float32), np.zeros((H // cell + 1, W // cell + 1), np.float32))


def seeds(s, sd):
    r = np.random.default_rng(sd)
    y, x = np.mgrid[s / 2 : H - 2 : s, s / 2 : W - 2 : s]
    x = np.clip(x + r.uniform(-s * 0.7, s * 0.7, x.shape), 1, W - 2).ravel()
    y = np.clip(y + r.uniform(-s * 0.7, s * 0.7, y.shape), 1, H - 2).ravel()
    o = r.permutation(len(x))
    return x[o], y[o], r


g1, a1 = mk()
g2, a2 = mk()
used = np.zeros((H, W), np.uint8)
# Une part de la valeur vient du lavis, le reste des hachures
wash = blur(T, 7)
Th = np.clip(T * 1.0 - 0.10, 0, 1)
gris = Th.astype(np.float32)
for i, (s, off, L0, L1, rd, pm) in enumerate(
    (
        (11, 0.0, 60, 170, 1.0, 0.42),
        (10, 0.05, 45, 140, 0.95, 0.45),
        (10, 0.5, 40, 110, 0.95, 0.5),
        (9, -0.7, 30, 90, 0.9, 0.6),
        (8, 0.2, 20, 60, 0.9, 0.85),
    )
):
    x, y, r = seeds(s, i)
    L = r.uniform(L0, L1, len(x))
    L = np.where(sky[y.astype(int), x.astype(int)] > 0.5, L * 1.7, L)
    print(
        trace(g1, a1, cell, gris, th, barr, rg, E, grain, x, y, L, rd, pm, 2.6, off, 0.05, i, 0, used),
        end=" ",
        flush=True,
    )
log("hachures")
ys, xs = np.nonzero((E > 0.3) & (E >= cv2.dilate(E, np.ones((3, 3))) - 1e-4))
o = np.argsort(-E[ys, xs] + rng.uniform(0, 0.5, len(ys)))
xs, ys = xs[o].astype(float), ys[o].astype(float)
for i, (pm, rd, wb) in enumerate(((0.85, 0.85, 0.06), (0.42, 0.75, 0.20))):
    used[:] = 0
    print(
        trace(
            g2,
            a2,
            cell,
            gris,
            tl,
            barr,
            rg,
            E,
            grain,
            xs,
            ys,
            rng.uniform(60, 260, len(xs)),
            rd,
            pm,
            1.0,
            0.0,
            wb,
            20 + i,
            1,
            used,
        ),
        end=" ",
        flush=True,
    )
log("contours")
# ——— Lavis sépia : aplats doux en trois valeurs, bords plus denses
w1 = cv2.bilateralFilter(cv2.resize(wash, (W // 4, H // 4), interpolation=cv2.INTER_AREA), 15, 0.12, 9)
w1 = cv2.resize(w1, (W, H), interpolation=cv2.INTER_CUBIC)
w1 += (noise(110, 7) - 0.5) * 0.06 + (noise(26, 8) - 0.5) * 0.02
w1 = np.where(sky > 0.5, w1 * 0.8, w1)
lav = np.zeros((H, W), np.float32)
for t, a in ((0.13, 0.075), (0.30, 0.10), (0.48, 0.13)):
    m = smooth(t - 0.06, t + 0.06, w1).astype(np.float32)
    lav += a * m * (1 + 0.5 * (m - blur(m, 7))) + a * 0.35 * np.clip(m - blur(m, 4), 0, 1)
lav *= (0.86 + 0.28 * noise(140, 9)) * (1 - 0.10 * tooth.clip(-1.5, 1.5) / 1.5)


# ——— Mélange sur papier ivoire
def c(h_):
    return np.array([int(h_[i : i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def mel(d, col):
    return np.exp(-np.maximum(d, 0)[..., None] * -np.log(col)[None, None] * 1.0)


paper = c("#f3eadb") * (1 + 0.010 * tooth[..., None] + 0.02 * (noise(300, 12)[..., None] - 0.5))
graph, sep, ink = c("#43474f"), c("#a17c5a"), c("#33302f")
im = paper * mel(lav * 1.5, sep) * mel(g1 * 1.25, graph) * mel(g2 * 1.4, ink)
im = np.clip(im, 0, 1)
cv2.imwrite(
    out, (im[MARGE:-MARGE, MARGE:-MARGE, ::-1] * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90]
)
log("fini")
