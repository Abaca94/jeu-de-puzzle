from archi import *
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; reset(w, spp, .9, 'AgX - High Contrast'); hz = (4200, tuple(v * .62 for v in rgb('#e8c6b0')), 1.2, (0, 26, 1300, .42)); G = np.random.default_rng(12)
def uni(name, col, rough=.7, var=.35, sc=.8, metal=0., bump=.02, h=hz):
    m, n = material(name); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=sc, Detail=8., Roughness=.68); c = n.mix(n.map(a, .3, .7), tuple(v * (1 - var) for v in col), tuple(min(1, v * (1 + var * .6)) for v in col)); n('Bump', Height=a, Strength=.4, Distance=bump); b = n('BsdfPrincipled', Base_Color=c, Roughness=rough, Metallic=metal, Normal=n.last.outputs[0]); return finish(m, haze(n, b, *h) if h else b)
# ——— La tour : poutrelles réelles, quatre piliers en treillis
iron = uni('fer', (.17, .105, .07), .55, .2, .2); V, F = [], []; cnt = [0]
def bar(a, b, t):
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d)
    if L < 1e-3: return
    d /= L; u = np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); v = np.cross(d, u); t /= 2; q = [p + s1 * u * t + s2 * v * t for p in (a, b) for s1, s2 in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; V.extend(q); k = cnt[0]; F.extend([[k + i, k + (i + 1) % 4, k + 4 + (i + 1) % 4, k + 4 + i] for i in range(4)]); cnt[0] += 8
zc = [0, 28, 57.6, 88, 115.7, 150, 190, 230, 276]; oc = [62.4, 46.5, 33.6, 25.5, 19.2, 13.6, 9.9, 7.3, 5.0]; ic = [37.4, 26.8, 18.6, 12.4, 7.6, 3.2, 0, 0, 0]
from scipy.interpolate import PchipInterpolator; fo, fi = PchipInterpolator(zc, oc), PchipInterpolator(zc, ic)
def lattice(P, Q, n, t, sub=3):
    """Face entre deux membrures P(t), Q(t) : croisillons doubles."""
    for i in range(n):
        a, b, c, d = P[i], Q[i], Q[i + 1], P[i + 1]; bar(a, b, t); bar(a, c, t * .8); bar(b, d, t * .8)
        for k in range(1, sub): f = k / sub; bar(a + (b - a) * f, d + (c - d) * f, t * .3); bar(a + (d - a) * f, b + (c - b) * f, t * .3); bar(a + (b - a) * f, a + (d - a) * f, t * .28); bar(c + (b - c) * f, c + (d - c) * f, t * .28)
for z0, z1, n, t in ((0, 57.6, 9, 1.0), (57.6, 115.7, 11, .8), (115.7, 190, 15, .55)):
    Z = np.linspace(z0, z1, n + 1); o, i_ = fo(Z), np.maximum(fi(Z), .15)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K = [np.c_[sx * a, sy * b, Z] for a, b in ((o, o), (i_, o), (i_, i_), (o, i_))]
            for k in range(4):
                for j in range(n): bar(K[k][j], K[k][j + 1], t * 1.5)
                lattice(K[k], K[(k + 1) % 4], n, t * .62)
Z = 190 + (276 - 190) * np.linspace(0, 1, 19) ** .95; o = fo(Z); K = [np.c_[a * o, b * o, Z] for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
for k in range(4): [bar(K[k][j], K[k][j + 1], .75) for j in range(18)]; lattice(K[k], K[(k + 1) % 4], 18, .38)
for y0 in (-1, 1):   # arcs décoratifs et poutres de liaison
    for ax in (0, 1):
        def pt(u, z, yy): p = [u, y0 * yy, z]; return np.array(p if ax == 0 else [p[1], p[0], p[2]])
        th = np.linspace(0, np.pi, 41); ra, rb = 37.2, 40.6; A = [pt(-ra * np.cos(t), 8 + 31.5 * np.sin(t), float(fo(8 + 31.5 * np.sin(t))) - .5) for t in th]; Bb = [pt(-rb * np.cos(t), 8 + 35 * np.sin(t), float(fo(8 + 35 * np.sin(t))) - .5) for t in th]
        for i in range(40): bar(A[i], A[i + 1], .8); bar(Bb[i], Bb[i + 1], .7); bar(A[i], Bb[i + 1], .3); bar(Bb[i], A[i + 1], .3); bar(A[i], Bb[i], .3)
        for i in range(0, 41):
            t = Bb[i]; u = -rb * np.cos(th[i])
            if abs(u) < float(fi(t[2])) + 1: bar(t, pt(u, 52, float(fo(52)) - .3), .28)
        for z0, z1, n in ((50, 55, 26), (109, 113, 16)):
            u = np.linspace(-1, 1, n + 1); a, b = float(fo(z0)), float(fo(z1)); P, Q = [pt(v * a, z0, a) for v in u], [pt(v * b, z1, b) for v in u]; [(bar(P[i], P[i + 1], .7), bar(Q[i], Q[i + 1], .7), bar(P[i], Q[i + 1], .32), bar(Q[i], P[i + 1], .32), bar(P[i], Q[i], .3)) for i in range(n)]
tower = mesh('tour', np.array(V), np.array(F), iron); log('poutrelles', len(F) // 4)
def quai():
    m, n = material('quai'); g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); X, Y, Z = n.last.outputs; n('TexBrick', Vector=n('CombineXYZ', X=n.m('ADD', X, Y), Y=Z), Scale=1., Mortar_Size=.03, Brick_Width=1.9, Row_Height=.62, Color1=(.42, .35, .27, 1), Color2=(.30, .25, .20, 1), Mortar=(.14, .12, .10, 1)); b = n.last.outputs[0]; a = n('TexNoise', Vector=g, Scale=.3, Detail=9., Roughness=.7); c = n.mix(n.map(a, .35, .65, .55, 0.), b, (.13, .11, .085)); c = n.mix(n.map(Z, -4.6, -6.3), c, (.045, .055, .03)); return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.9), *hz))
glass = uni('vitres', (.05, .055, .07), .12, .3); warm, n = material('lumiere'); finish(warm, haze(n, n('Emission', Color=(1, .62, .26, 1), Strength=2.2), *hz)); B = Bati([iron, glass, uni('pierre', (.46, .37, .27), .85, .25, .5), uni('zinc', (.17, .19, .22), .45, .25, .3), warm, uni('grille', (.03, .035, .03), .5), quai(), uni('tuyau', (.36, .14, .08), .9)])
for z, hw, h, ov in ((55.5, 34.2, 5.6, 1.6), (113, 19.6, 4.6, 1.3), (274, 5.4, 3.6, 2.6)):
    for k in range(4):
        a = k * 90; o = {0: (0, -hw), 90: (hw, 0), 180: (0, hw), 270: (-hw, 0)}[a]; B.frame((*o, z), a); B.box(-hw - ov, hw + ov, -ov, 3, 0, .7); B.box(-hw - ov, hw + ov, -ov, -ov + .12, h - .5, h - .3); B.box(-hw, hw, .3, .6, .7, h - .6, 1); B.box(-hw - ov * .6, hw + ov * .6, -ov * .6, 3, h - .5, h); m_ = max(8, int(hw * 1.6))
        for i in range(m_ + 1): x = -hw + 2 * hw * i / m_; B.box(x - .12, x + .12, -.1, .7, .7, h - .5)
        for i in range(int(hw * 5)): x = -hw - ov + (2 * hw + 2 * ov) * i / int(hw * 5); B.box(x - .03, x + .03, -ov, -ov + .06, h, h + 1.2)
        B.box(-hw - ov, hw + ov, -ov, -ov + .1, h + 1.15, h + 1.28)
B.frame(); B.lathe(0, 0, [(4.6, 278), (4.6, 283), (3.4, 285.5), (2.4, 287), (2.4, 291), (1.5, 293), (.9, 296), (.9, 304), (.5, 305), (.45, 318), (.12, 326)], 0, 16)
for sx in (-1, 1):
    for sy in (-1, 1): B.box(*sorted((sx * 36.5, sx * 63.5)), *sorted((sy * 36.5, sy * 63.5)), -1, 3.6, 2)
# ——— Le quai et les immeubles
QY = -205.; B.box(-900, 900, QY, QY + 1.2, -9, 1.0, 6); B.box(-900, 900, QY - .3, QY + 1.4, 1.0, 1.3, 6); B.box(-900, 900, QY - 9, QY, -9, -7.4, 6)
B.box(-900, 900, -417, -415.5, -9, .8, 6); B.box(-900, 900, -417.2, -415.3, .8, 1.1, 6)
for a_, xx in ((90, 17.5), (270, -17.5)):   # pont d'Iéna
    B.frame((xx, -310.5, 0), a_)
    for i in range(5): c = (i - 2) * 42; A = B.arch(c, -8, 17.6, -5.8, -.9, 16, 'rond'); B.panel(c - 21, c + 21, -8, 1.2, A, 0, 6); B.reveal(A, A, 0, 17.6, 6); B.box(c + 19.2, c + 22.8, -1.6, 0, -9, -3.4, 6)
    B.box(-106, 106, -.5, .2, .1, .5, 6); B.box(-106, 106, -.2, .3, .5, 1.5, 6)
    for i in range(9): x = -96 + i * 24; B.lathe(x, .1, [(.28, 1.5), (.14, 2.4), (.09, 6), (.3, 6.1), (.34, 6.9), (.06, 7.2)], 5, 10)
B.frame(); B.box(-17.5, 17.5, -416, -205, .6, 1.0, 6)
def immeuble(x, y, wd, dp, fl, ang):
    B.frame((x, y, 0), ang); h = 4.4 + fl * 3.3; B.box(-wd / 2, wd / 2, 0, dp, 0, h, 2); nb = max(3, int(wd / 2.7)); s_ = wd / nb
    for f in range(fl + 1):
        z = 0 if f == 0 else 4.4 + (f - 1) * 3.3; B.box(-wd / 2, wd / 2, -.16, 0, z - .14 if f else 3.95, z + .06 if f else 4.2, 2)
        if f in (2, fl): B.box(-wd / 2, wd / 2, -.8, 0, z - .1, z + .05, 2); B.box(-wd / 2, wd / 2, -.8, -.74, z + .9, z + .98, 5); [B.box(-wd / 2 + j * .24, -wd / 2 + j * .24 + .03, -.8, -.76, z, z + .9, 5) for j in range(int(wd / .24))] if wd * dp < 0 else None
        for k in range(nb): c = -wd / 2 + s_ * (k + .5); hh = 2.3 if f else 3.2; B.box(c - .78, c + .78, -.07, 0, z + .32, z + hh + .55, 2); B.rect(c - .55, c + .55, z + .35, z + hh + .3, -.09, 4 if G.random() < .13 else 1); B.box(c - .03, c + .03, -.12, -.08, z + .35, z + hh + .3, 2)
    B.box(-wd / 2 - .2, wd / 2 + .2, -.5, .3, h - .1, h + .35, 2); r = 4.6; q = [[-wd / 2, 0, h + .3], [wd / 2, 0, h + .3], [wd / 2, 1.7, h + r], [-wd / 2, 1.7, h + r], [wd / 2, dp, h + .3], [-wd / 2, dp, h + .3], [wd / 2, dp - 1.7, h + r], [-wd / 2, dp - 1.7, h + r], [wd / 2, dp / 2, h + r + 1.3], [-wd / 2, dp / 2, h + r + 1.3]]
    B.add(q, [0, 1, 2, 3, 4, 5, 7, 6, 3, 2, 8, 9, 7, 9, 8, 6, 1, 4, 6, 2, 5, 0, 3, 7, 2, 6, 8, 8 - 6, 3, 9, 7, 3][:24], 3)
    for k in range(nb): c = -wd / 2 + s_ * (k + .5); B.box(c - .62, c + .62, .25, 1.6, h + .7, h + 2.9, 2); B.rect(c - .42, c + .42, h + .9, h + 2.6, .22, 4 if G.random() < .1 else 1); B.box(c - .75, c + .75, .1, 1.7, h + 2.9, h + 3.1, 3)
    for e in (-wd / 2 + .5, wd / 2 - .5): B.box(e - .45, e + .45, 2, dp - 2, h, h + r + 3, 2); [B.box(e - .16, e + .16, 2.3 + j * .7, 2.6 + j * .7, h + r + 3, h + r + 3.9, 7) for j in range(int((dp - 4.4) / .7))]
for s_ in (-1, 1):
    for row, y in enumerate((-70, 40, 150, 260, 370, 500, 640, 800, 980)):
        x = 105 + G.uniform(0, 12) + (20 if row == 0 else 0)
        while x < 330 + (y + 900) * .55: wd = G.uniform(13, 24); immeuble(s_ * (x + wd / 2), y + G.uniform(-3, 3), wd, 13, int(G.integers(4, 7)), 0); x += wd + (0 if G.random() < .85 else 14)
for y in (1050, 1250, 1450):   # au bout du Champ-de-Mars
    x = -120
    while x < 120: wd = G.uniform(14, 24); immeuble(x + wd / 2, y, wd, 13, 5, 0); x += wd
B.build(); log('ville', B.n)
m, n = material('sol'); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=.08, Detail=8.); finish(m, haze(n, n('BsdfDiffuse', Color=n.mix(n.map(a, .35, .65), (.09, .085, .05), (.22, .18, .12))), *hz)); mesh('sol', [(-9000, QY + 1, 0), (9000, QY + 1, 0), (9000, 12000, 0), (-9000, 12000, 0), (-9000, -2000, 0), (9000, -2000, 0), (9000, -416.5, 0), (-9000, -416.5, 0)], [(0, 1, 2, 3), (4, 5, 6, 7)], m)
# ——— Les arbres d'automne
bark = uni('ecorce', (.07, .05, .04), .9); TR = [broad(f'ar{i}', [leafmat(f'la{i}', c1, c2, hz, .4, .4), bark], 20 + i, 30000, .019, puff=.026, dense=True) for i, (c1, c2) in enumerate([((.42, .17, .025), (.68, .38, .06)), ((.30, .09, .02), (.52, .20, .04)), ((.16, .15, .03), (.40, .32, .06)), ((.50, .28, .04), (.75, .50, .10))])]
P = [(x + G.uniform(-1.5, 1.5), QY + 8 + r_ * 9 + G.uniform(-1.5, 1.5), 0) for r_ in range(3) for x in np.arange(-420, 420, 8.2) if abs(x) > 24]; P += [(s_ * G.uniform(48, 100), G.uniform(-150, 60), 0) for s_ in (-1, 1) for _ in range(60)]; P += [(s_ * G.uniform(45, 95), G.uniform(80, 900), 0) for s_ in (-1, 1) for _ in range(150)]
P += [(x + G.uniform(-2, 2), -422 - r_ * 10 + G.uniform(-2, 2), 0) for r_ in range(5) for x in np.arange(-460, -230, 8.6)]; P = np.array(P); scatter('arbres', P, np.where(P[:, 1] < -170, G.uniform(11, 16, len(P)), G.uniform(12, 17, len(P))), TR, 6, .05)
# ——— La Seine, une péniche
wt = water('seine', -900, 900, -416, QY - .1, -6.5, (.028, .040, .034), hz, (.42, .075), .03)
P_ = Bati([uni('coque', (.03, .07, .10), .35, .2), uni('blanc', (.62, .57, .48), .5, .12), glass, uni('bois', (.22, .10, .05), .6), warm]); P_.frame((-105, -290, -6.5), 0)
t = np.linspace(0, 1, 40); L_ = 38; hw = 2.9 * np.minimum(1, (np.sin(np.pi * np.clip(t, .02, .98)) * 2.2)) ** .6
for a, b in ((-1, 0), (1, 0)): P_.add(np.r_[np.c_[-L_ / 2 + L_ * t, a * hw * .8, 0 * t - .6], np.c_[-L_ / 2 + L_ * t * 1.0, a * hw, 1.5 + .7 * (2 * t - 1) ** 4]], np.stack([np.arange(39), np.arange(1, 40), np.arange(41, 80), np.arange(40, 79)], 1), 0, True)
P_.add(np.r_[np.c_[-L_ / 2 + L_ * t, -hw, 1.3 + 0 * t], np.c_[-L_ / 2 + L_ * t, hw, 1.3 + 0 * t]], np.stack([np.arange(39), np.arange(1, 40), np.arange(41, 80), np.arange(40, 79)], 1), 3); P_.box(-11, 9, -2, 2, 1.3, 3.5, 1); P_.box(-11.4, 9.4, -2.3, 2.3, 3.5, 3.65, 3); P_.box(-16, -12, -1.7, 1.7, 1.3, 4.3, 1); P_.box(-16.3, -11.7, -2, 2, 4.3, 4.45, 3)
for i in range(11): P_.rect(-10.4 + i * 1.75, -9.2 + i * 1.75, 1.9, 3.1, -2.03, 4 if i % 3 == 1 else 2)
P_.rect(-15.6, -12.4, 2.7, 3.9, -1.74, 2); pe = P_.build('peniche'); p2 = bpy.data.objects.new('p2', pe.data); bpy.context.scene.collection.objects.link(p2); p2.location = (178, -58, 0); p2.rotation_euler = (0, 0, .03)
az, el = 247, 9; sun(az, el, 7.5, (1, .60, .34), .7); sky(az, el, rgb('#2c4c8c'), rgb('#8ba2cf'), rgb('#f6cfac'), rgb('#ffc283'), .66, (.56, .75, rgb('#ffdcc0'), rgb('#8a87ae'), .9), 31.)
camera((118, -560, 30), (4, 0, 30), 57.5, (0, .168)); render(out)
