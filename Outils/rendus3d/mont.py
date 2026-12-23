from archi import *
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; q = max(w / 4096, .3); reset(w, spp, .95, 'AgX - High Contrast'); hz = (5200, tuple(v * .62 for v in rgb('#ecc6b4')), 1.2, (0, 13, 900, .5)); G = np.random.default_rng(8)
def pierre(name, c1, c2, mor, bw=1.0, rh=.42, stain=.5):
    m, n = material(name); g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); X, Y, Z = n.last.outputs; n('TexBrick', Vector=n('CombineXYZ', X=n.m('ADD', X, n.m('MULTIPLY', Y, .97)), Y=Z), Scale=1., Mortar_Size=.025, Brick_Width=bw, Row_Height=rh, Color1=(*c1, 1), Color2=(*c2, 1), Mortar=(*mor, 1)); b = n.last.outputs[0]
    a = n('TexNoise', Vector=g, Scale=.12, Detail=10., Roughness=.7); n('Mapping', Vector=g, Scale=(.7, .7, .06)); st = n('TexNoise', Vector=n.last.outputs[0], Scale=1., Detail=5.); c = n.mix(n.map(a, .34, .62, stain, 0.), b, tuple(v * .32 for v in c1)); c = n.mix(n.map(st, .52, .72, 0., .5), c, (.10, .095, .07)); n('Bump', Height=a, Strength=.4, Distance=.15)
    return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.9, Normal=n.last.outputs[0], Specular_IOR_Level=.2), *hz))
def uni(name, col, rough=.7, var=.35, sc=.8, metal=0., bump=.02):
    m, n = material(name); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=sc, Detail=8., Roughness=.7); c = n.mix(n.map(a, .3, .7), tuple(v * (1 - var) for v in col), tuple(min(1, v * (1 + var * .6)) for v in col)); n('Bump', Height=a, Strength=.4, Distance=bump); return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=rough, Metallic=metal, Normal=n.last.outputs[0]), *hz))
def ardoise(name, c1, c2):
    m, n = material(name); g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); X, Y, Z = n.last.outputs; n('TexBrick', Vector=n('CombineXYZ', X=n.m('ADD', X, Y), Y=n.m('MULTIPLY', Z, 1.)), Scale=1., Mortar_Size=.02, Brick_Width=.34, Row_Height=.24, Color1=(*c1, 1), Color2=(*c2, 1), Mortar=(.025, .025, .03, 1)); b = n.last.outputs[0]; a = n('TexNoise', Vector=g, Scale=.35, Detail=8., Roughness=.7); c = n.mix(n.map(a, .5, .72, 0., .55), b, (.13, .12, .055)); return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.55), *hz))
lum, n = material('lumiere'); finish(lum, haze(n, n('Emission', Color=(1, .60, .24, 1), Strength=2.), *hz))
M = [pierre('granit', (.40, .33, .26), (.29, .245, .20), (.17, .145, .12)), ardoise('ardoise', (.095, .105, .135), (.06, .068, .09)), uni('vitre', (.03, .032, .045), .15), lum, pierre('rempart', (.33, .275, .215), (.22, .185, .15), (.13, .11, .09), 1.2, .5, .65), uni('or', (.8, .55, .2), .3, .1, 1., 1.), uni('crepi', (.52, .46, .38), .9, .2), uni('bois', (.17, .10, .06), .8), ardoise('tuile', (.20, .095, .06), (.13, .06, .042)), uni('volet', (.11, .16, .17), .6)]
B = Bati(M)
def toit(x0, x1, y0, y1, z, h, m=1, ov=.35, wall=0, axe='x'):
    """Toit à deux pentes et pignons."""
    if axe == 'x': c = (y0 + y1) / 2; B.quads([[x0 - ov, y0 - ov, z - ov * .6], [x1 + ov, y0 - ov, z - ov * .6], [x1 + ov, c, z + h], [x0 - ov, c, z + h], [x1 + ov, y1 + ov, z - ov * .6], [x0 - ov, y1 + ov, z - ov * .6], [x0 - ov, c, z + h], [x1 + ov, c, z + h]], m); B.quads([[x, y, zz] for x in (x0, x1) for y, zz in ((y0, z), (y1, z), (c + .05, z + h - .1), (c - .05, z + h - .1))], wall)
    else: c = (x0 + x1) / 2; B.quads([[x0 - ov, y0 - ov, z - ov * .6], [x0 - ov, y1 + ov, z - ov * .6], [c, y1 + ov, z + h], [c, y0 - ov, z + h], [x1 + ov, y1 + ov, z - ov * .6], [x1 + ov, y0 - ov, z - ov * .6], [c, y0 - ov, z + h], [c, y1 + ov, z + h]], m); B.quads([[x, y, zz] for y in (y0, y1) for x, zz in ((x0, z), (x1, z), (c + .05, z + h - .1), (c - .05, z + h - .1))], wall)
def baie(c, y, z, wd, h, kind='ogive', m=2, deep=.5, mull=True):
    """Fenêtre ogivale en creux apparent : encadrement saillant, vitrage sombre."""
    A = B.arch(c, z, wd / 2, z + h * .68, z + h, 8, kind); O = B.arch(c, z - .1, wd / 2 + .28, z + h * .68, z + h + .4, 8, kind); B.reveal(O, O, y - .22, y, 0); B.reveal(A, A, y - .22, y - .02, 0); B.reveal(O, A, y - .22, y - .22, 0); B.fill(A, y - .03, m)
    if mull and wd > 1.3: B.box(c - .07, c + .07, y - .14, y - .03, z, z + h * .86); B.box(c - wd / 2, c + wd / 2, y - .12, y - .03, z + h * .64, z + h * .67)
def contrefort(c, y, z0, z1, wd=1.3, d=2.2, pin=True):
    h = z1 - z0; B.box(c - wd / 2, c + wd / 2, y - d, y, z0, z0 + h * .55); B.box(c - wd / 2, c + wd / 2, y - d * .66, y, z0 + h * .55, z0 + h * .85); B.box(c - wd / 2, c + wd / 2, y - d * .36, y, z0 + h * .85, z1)
    for a, b, z in ((d, d * .66, z0 + h * .55), (d * .66, d * .36, z0 + h * .85)): B.quads([[c - wd / 2, y - a, z], [c + wd / 2, y - a, z], [c + wd / 2, y - b, z + (a - b) * 1.4], [c - wd / 2, y - b, z + (a - b) * 1.4]], 0)
    if pin: B.lathe(c, y - d * .4, [(wd * .5, z1), (wd * .5, z1 + 1.6), (wd * .62, z1 + 1.7), (.05, z1 + 5.2)], 0, 4, False)
def corps(x0, x1, y0, y1, z0, z1, rh, rows, nb, m=1, axe='x', cf=True, win=(1.2, 3.2), kind='ogive', lit=.1):
    """Corps de bâtiment, façade sud percée de baies, contreforts."""
    B.box(x0, x1, y0, y1, z0, z1); toit(x0, x1, y0, y1, z1, rh, m, axe=axe); s_ = (x1 - x0) / nb; B.box(x0 - .15, x1 + .15, y0 - .25, y0, z1 - .7, z1 - .3)
    for k in range(nb):
        c = x0 + s_ * (k + .5); [baie(c, y0, z, *win, kind, 3 if G.random() < lit else 2) for z in rows]
    if cf: [contrefort(x0 + s_ * k, y0, z0, z1 - 1.2, 1.2, 2.4, False) for k in range(nb + 1)]
def fleche(x, y, z, h, r, n=8, m=1): B.lathe(x, y, [(r, z), (r * .52, z + h * .47), (.12, z + h)], m, n, False)
def tour(x, y, r, z0, z1, rh, m=0, n=28, cren=False, roof=1):
    B.lathe(x, y, [(r * 1.12, z0), (r, z0 + (z1 - z0) * .25), (r, z1 - 1.3), (r * 1.12, z1 - .8), (r * 1.12, z1)], m, n, False)
    if rh: B.lathe(x, y, [(r * 1.28, z1 - .15), (r * .7, z1 + rh * .42), (.05, z1 + rh)], roof, n, False)
    if cren: B.lathe(x, y, [(r * 1.12, z1), (.01, z1 - .3)], m, n, False); [B.box(x + r * 1.04 * math.cos(a) - .5, x + r * 1.04 * math.cos(a) + .5, y + r * 1.04 * math.sin(a) - .5, y + r * 1.04 * math.sin(a) + .5, z1, z1 + 1.2, m) for a in np.arange(0, 6.28, 6.28 / 9)]
# ——— Église abbatiale (vue du sud : nef à gauche, chœur gothique à droite)
Z = 78
corps(-44, -7, -7, 7, Z, Z + 17, 9.5, [Z + 10.2], 7, win=(1.5, 4.2), kind='rond', cf=True); corps(-42, -7, -13, -7, Z - 4, Z + 7.4, 1.6, [Z + 1.6], 7, win=(1.3, 3.4), kind='rond', cf=True); B.box(-46, -44, -8, 8, Z - 4, Z + 19)
corps(-7, 7, -21, 21, Z - 4, Z + 17, 9.5, [], 1, axe='y', cf=False); [baie(c, -21, Z + 5, 2.0, 7.4, 'rond') for c in (-3.2, 3.2)]; baie(0, -21, Z + 15.6, 1.7, 4.2, 'rond'); [contrefort(c, -21, Z - 14, Z + 14, 1.5, 2.2, False) for c in (-6.6, 0, 6.6)]
B.box(-7.2, 7.2, -7.2, 7.2, Z + 14, Z + 42); T0 = Z + 24
for z, h in ((T0 + 1, 5.4), (T0 + 9, 7.2)):
    for a, o in ((0, (0, -7.2)), (90, (7.2, 0)), (270, (-7.2, 0))): B.frame((*o, 0), a); [baie(c, 0, z, 1.35, h, 'rond', 2) for c in (-4.6, -1.55, 1.55, 4.6)]; e = .03 * (a > 0) + .03 * (a > 90) + .1 * (z > T0 + 5); B.box(-7.58 + e, 7.58 - e, -.4 + e, .1, z - 1.3, z - .8)
B.frame(); B.box(-7.75, 7.75, -7.75, 7.75, Z + 41.4, Z + 42.2); [B.box(a * 6.95 - .62, a * 6.95 + .62, b * 6.95 - .62, b * 6.95 + .62, T0 - 3, Z + 41.39) for a in (-1, 1) for b in (-1, 1)]; [B.lathe(a * 6.4, b * 6.4, [(1.0, Z + 42), (1.0, Z + 44.5), (1.25, Z + 44.7), (.05, Z + 52)], 0, 8, False) for a in (-1, 1) for b in (-1, 1)]; B.lathe(0, 0, [(6.6, Z + 42), (6.2, Z + 45), (5.0, Z + 47)], 1, 8, False); fleche(0, 0, Z + 47, 29, 4.9)
for a, o in ((0, (0, -5.4)), (90, (5.4, 0)), (270, (-5.4, 0)), (180, (0, 5.4))): B.frame((*o, 0), a); B.box(-1.1, 1.1, -.4, 2, Z + 44.5, Z + 48); toit(-1.1, 1.1, -.4, 2, Z + 48, 3.4, 1, .1, axe='y'); baie(0, -.4, Z + 45, 1.1, 2.6)
B.frame(); B.lathe(0, 0, [(.12, Z + 76), (.35, Z + 76.4), (.2, Z + 77), (.42, Z + 78), (.3, Z + 79.2), (.12, Z + 79.6), (.2, Z + 80), (.02, Z + 80.5)], 5, 10); B.box(-.9, .9, -.06, .06, Z + 78.3, Z + 79.4, 5)
# chœur : haut vaisseau, abside, arcs-boutants et pinacles
corps(7, 25, -6.2, 6.2, Z, Z + 23, 9, [Z + 12.5], 4, win=(2.5, 8.6), cf=False, lit=0); B.lathe(25, 0, [(6.7, Z), (6.7, Z + 23)], 0, 10, False); B.lathe(25, 0, [(7, Z + 22.8), (.05, Z + 32)], 1, 10, False); B.box(7, 27, -14, 14, Z - 6, Z + 8.6); B.lathe(26, 0, [(14.4, Z - 6), (14.4, Z + 8.6)], 0, 12, False); B.lathe(26, 0, [(14.8, Z + 8.5), (6.7, Z + 11.4)], 1, 12, False); B.quads([[7, -14.4, Z + 8.5], [26, -14.4, Z + 8.5], [26, -6.2, Z + 11.4], [7, -6.2, Z + 11.4]], 1); [baie(c, -14, Z - .5, 2.2, 7.4) for c in (9.6, 14, 18.4, 22.8)]; B.box(7, 26, -6.7, -6.2, Z + 23, Z + 24.1); B.box(7, 27, -14.4, -14, Z + 8.6, Z + 9.6)
def boutant(x, y, a):
    B.frame((x, y, 0), a); B.box(-.65, .65, -2.6, 0, Z - 8, Z + 17); B.lathe(0, -1.3, [(1., Z + 17), (.95, Z + 19.5), (1.15, Z + 19.7), (.05, Z + 26)], 0, 4, False); [B.lathe(e, -2.3, [(.3, Z + 15), (.3, Z + 18), (.02, Z + 20.5)], 0, 4, False) for e in (-.6, .6)]
    for z0, z1 in ((Z + 9.5, Z + 15.5), (Z + 14.5, Z + 20.5)):
        t = np.linspace(0, 1, 9); y_ = 8.0 * t; lo = z0 + (z1 - z0) * np.sin(t * np.pi / 2) ** .9; hi = z0 + 2.2 + (z1 - z0) * t * .92
        for i in range(8): B.add([[e, y_[i + j], h[i + j]] for h in (lo, hi) for j in (0, 1) for e in (-.32, .32)], [0, 1, 3, 2, 4, 6, 7, 5, 0, 2, 6, 4, 1, 5, 7, 3], 0)
    B.frame()
for x in (7.6, 11.8, 16.2, 20.6, 25): boutant(x, -14, 0); boutant(x, 14, 180)
for k, a in enumerate((26, 58, 90, 122)): r = math.radians(a); boutant(26 + 14.2 * math.sin(r), -14.2 * math.cos(r), a); B.frame((26 + 13.9 * math.sin(r - .28), -13.9 * math.cos(r - .28), 0), a - 16); baie(0, 0, Z - .5, 2.2, 7.2); B.frame((25 + 6.6 * math.sin(r - .28), -6.6 * math.cos(r - .28), 0), a - 16); baie(0, 0, Z + 12.5, 1.9, 8.4); B.frame()
# ——— Bâtiments abbatiaux au sud et à l'est
W_ = [(-66, -46, -20, 6, 36, 76, 8, [46, 55, 64], 4, (1.1, 3.2)), (-47, -24, -31, -8, 34, 72, 8, [42, 51, 60], 5, (1.2, 3.6)), (-24, -4, -35, -8, 31, 67, 9, [38, 47, 56], 4, (1.4, 4.2)), (-4, 14, -31, -8, 32, 71, 8, [40, 50, 60], 4, (1.2, 4.4)), (14, 34, -34, -8, 29, 64, 9, [37, 46, 54], 4, (1.3, 3.8)), (34, 50, -29, -4, 30, 69, 9, [39, 48, 58], 3, (1.2, 3.6)), (50, 66, -22, 8, 28, 60, 8, [36, 45, 52], 3, (1.1, 3.0))]
for i, (x0, x1, y0, y1, z0, z1, rh, rows, nb, win) in enumerate(W_): corps(x0, x1, y0, y1, z0, z1, rh, rows, nb, win=win, axe='xy'[i % 3 == 2], lit=.12); [baie(c, y0, z1 - 4.6, .8, 1.7, 'rond', mull=False) for c in np.linspace(x0 + 2.4, x1 - 2.4, nb)]
for x, y, r, z0, z1, rh in ((-24, -34, 2.2, 28, 73, 9), (14, -34, 2.6, 28, 76, 10), (50, -28, 3.0, 24, 72, 11), (58, -24, 2.8, 24, 70, 11), (-66, -20, 2.4, 30, 78, 9), (66, -20, 2.6, 24, 63, 9)): tour(x, y, r, z0, z1, rh); [B.box(x - .25, x + .25, y - r - .06, y - r + .3, z, z + 1.5, 2) for z in np.arange(z0 + 14, z1 - 3, 6.5)]
log('abbaye', B.n)
# ——— Le rocher
def rocher(x, y):
    u, v = x / 1.32 + 2, y; r = np.hypot(u, v); a = np.arctan2(v, u); rr = r * (1 + .16 * (fbm(np.cos(a) * 2 + 5, np.sin(a) * 2 + 5, 4, 3) - .5)); h = np.interp(rr, [0, 22, 33, 45, 62, 80, 100, 122, 134, 160], [74, 69, 49, 42, 33, 23, 14, 7, 2, -6]); s_ = smooth(130, 100, rr) * smooth(28, 42, rr); return h + ((fbm(x / 22, y / 22, 6, 5, True) - .5) * 14 + (fbm(x / 6, y / 6, 4, 9, True) - .5) * 3.4) * s_
nr = int(1400 * max(q, .4)); X, Y = np.meshgrid(np.linspace(-205, 205, nr), np.linspace(-160, 160, int(nr * .78))); m, n = material('roche'); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=.22, Detail=12., Roughness=.7); n('NewGeometry'); n('SeparateXYZ', Vector=n.last.outputs['Normal']); gr = n.map(n.m('ADD', n.last.outputs[2], n.m('SUBTRACT', a, .5)), .55, .8); n('SeparateXYZ', Vector=g); wet = n.map(n.last.outputs[2], 3.5, .6); c = n.mix(n.map(a, .35, .65), (.07, .06, .05), (.30, .25, .20)); c = n.mix(gr, c, n.mix(n.map(a, .4, .6), (.035, .055, .018), (.10, .115, .035))); c = n.mix(wet, c, (.030, .032, .020)); n('Bump', Height=a, Strength=.8, Distance=.9); finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.9, Normal=n.last.outputs[0], Specular_IOR_Level=.2), *hz)); grid('rocher', X, Y, rocher(X, Y), None, m)
# ——— Remparts
th = np.radians(np.linspace(-172, -8, 14)); RP = np.stack([np.cos(th) * 172 - 3, np.sin(th) * 126], 1)
for i in range(13):
    a, b = RP[i], RP[i + 1]; d = b - a; L = np.hypot(*d); B.frame((*((a + b) / 2), 0), math.degrees(math.atan2(d[1], d[0]))); H = 11.5 + 1.5 * math.sin(i * 1.7); B.box(-L / 2, L / 2, 0, 3, -3, H, 4); B.box(-L / 2, L / 2, -.55, 0, H - 1.3, H, 4); [B.box(x, x + .5, -.5, 0, H - 2.1, H - 1.3, 4) for x in np.arange(-L / 2, L / 2, 1.3)]; [B.box(x, x + 1.5, -.55, -.1, H, H + 1.3, 4) for x in np.arange(-L / 2, L / 2 - 1, 2.5)]; [B.box(x - .16, x + .16, -.05, .1, H * .5, H * .5 + 1.5, 2) for x in np.arange(-L / 2 + 5, L / 2 - 3, 8)]; B.frame()
for i, p in enumerate(RP[1:-1]): tour(*p, 5.2 + (i % 3) * .7, -3, 14.5 + (i % 4) * 1.4, [0, 8.5, 0, 9.5][i % 4], 4, 32, i % 2 == 0)
# ——— Le village
def maison(x, y, z, wd, dp, h, ang, k):
    B.frame((x, y, z), ang); wl = [0, 0, 6, 4][k % 4]; rf = 8 if k % 7 == 3 else 1; B.box(-wd / 2, wd / 2, 0, dp, -7, h, wl); ax = 'xy'[k % 3 == 0]; rh = (dp if ax == 'x' else wd) * .62; toit(-wd / 2, wd / 2, 0, dp, h, rh, rf, .3, wl, ax); nb = max(2, int(wd / 2.3)); s_ = wd / nb
    for f in range(int(h / 2.8)):
        for j in range(nb):
            c = -wd / 2 + s_ * (j + .5); zf = .8 + f * 2.8; B.box(c - .56, c + .56, -.07, 0, zf - .14, zf + 1.62, 0); B.rect(c - .42, c + .42, zf, zf + 1.45, -.09, 3 if G.random() < .2 else 2); B.box(c - .03, c + .03, -.12, -.08, zf, zf + 1.45, 6)
            if k % 2: [B.box(*sorted((c + e * .57, c + e * .98)), -.09, -.03, zf - .05, zf + 1.5, 9) for e in (-1, 1)]
    e = -wd / 2 + .6 if k % 2 else wd / 2 - .6; B.box(e - .5, e + .5, dp / 2 - .4, dp / 2 + .4, h, h + rh + 1.4, 0); B.box(e - .28, e + .28, dp / 2 - .2, dp / 2 + .2, h + rh + 1.4, h + rh + 1.9, 8)
    if ax == 'x' and wd > 6: [(B.box(c - .6, c + .6, .5, 2.4, h, h + 1.9, wl), toit(c - .6, c + .6, .4, 2.6, h + 1.9, .9, rf, .12, wl, 'y'), B.rect(c - .35, c + .35, h + .5, h + 1.7, .47, 2)) for c in (-wd / 4, wd / 4)]
    B.frame()
k = 0; PT = []
for ry, sc in ((108, 1.), (97, .92), (86, .84), (75, .76)):
    a = -158.
    while a < -14: 
        t = math.radians(a); x, y = ry * 1.36 * math.cos(t), ry * math.sin(t); wd = G.uniform(6, 10.5); z = float(rocher(np.array([x]), np.array([y]))[0]); a += math.degrees((wd + G.uniform(.2, 2.6)) / (ry * 1.2))
        if G.random() < .10 + .3 * (ry < 80) or z > 40: PT.append((x, y, z)); continue
        maison(x, y, max(z, 4) + .5, wd, G.uniform(6.5, 8.5), G.uniform(6.2, 10.5), math.degrees(math.atan2(math.cos(t) * 1.0, -math.sin(t) * 1.2)) * .8 + G.uniform(-6, 6), k); k += 1
corps(74, 92, -52, -43, 18, 33, 7, [24], 4, win=(1.1, 3.4)); B.box(70, 75, -52, -46, 18, 41); fleche(72.5, -49, 41, 8, 3.9, 4); log('village', k, B.n); B.build()
bark = uni('ecorce', (.07, .055, .04), .9); TR = [broad(f'a{i}', [leafmat(f'l{i}', c1, c2, hz, .35, .4), bark], 30 + i, 16000, .028, puff=.035, dense=True) for i, (c1, c2) in enumerate([((.025, .05, .014), (.07, .10, .025)), ((.05, .06, .015), (.14, .13, .035))])]
x, y = G.uniform(-120, 120, 5200), G.uniform(-104, 90, 5200); z = rocher(x, y); ok = (z > 16) & (z < 60) & (fbm(x / 24, y / 24, 4, 70) > .47) & ((np.hypot(x / 1.36, y) < 74) | (np.abs(x) > 100)); P = np.c_[x, y, z - .5][ok]; P = np.r_[P, np.array(PT)]; scatter('arbres', P, G.uniform(3.2, 7.5, len(P)), TR, 3, .08); log('arbres', len(P))
# ——— La baie à marée basse : bancs de sable et eau calme
cam = (-70, -690, 4.2); X, Y, r = polar(cam, 4, 44, 5, 9000, int(2700 * q), int(1900 * q)); d = 1 - smooth(1.05, 1.5, np.hypot((X + 3) / 172, Y / 126)); S = (fbm(X / 95 + 3, Y / 30, 6, 21) - .52) * .95 + (fbm(X / 14, Y / 5, 4, 25) - .5) * .10 + .25 * d; S += .014 * np.sin(Y * 9 + 5 * fbm(X / 2.2, Y / 2.2, 3, 27)) * smooth(150, 40, r); S = np.where(r > 1500, -.4, S)
m, n = material('sable'); g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); wet = n.map(n.last.outputs[2], .16, .0); a = n('TexNoise', Vector=g, Scale=1.3, Detail=9., Roughness=.7); c = n.mix(n.map(a, .3, .7), (.27, .215, .16), (.40, .33, .25)); c = n.mix(wet, c, (.115, .088, .066)); n('Bump', Height=a, Strength=.35, Distance=.05); finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=n.map(wet, 0., 1., .85, .22), Normal=n.last.outputs[0], Specular_IOR_Level=.5), *hz)); grid('sable', X, Y, S, None, m)
water('eau', -9000, 9000, -760, 12000, 0, (.03, .04, .04), hz, (1.1, .004), .008)
az, el = 112, 10; sun(az, el, 8, (1, .62, .38), .7); sky(az, el, rgb('#31508f'), rgb('#96a6d2'), rgb('#f7cfb6'), rgb('#ffcb94'), .62, (.55, .62, rgb('#ffdcc6'), rgb('#8e88b2'), .9), 44.)
camera(cam, (0, 0, cam[2]), 33, (0, .145)); render(out)
