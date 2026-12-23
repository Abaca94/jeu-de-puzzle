from archi import *
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; reset(w, spp, .55, 'AgX - High Contrast'); hz = (2600, tuple(v * .66 for v in rgb('#e6cfc6')), 1.2, (0, 9, 420, .38))
def marbre(name, tint=(.80, .755, .70), ink=None, sc=1., dens=.5):
    m, n = material(name); g = n('NewGeometry', 0); v = n('TexNoise', Vector=g, Scale=.35, Detail=9., Roughness=.65, Distortion=1.2); f = n('TexNoise', Vector=g, Scale=2.4, Detail=6.); c = n.mix(n.map(v, .35, .65), tuple(t * .86 for t in tint), tint); c = n.mix(n.map(f, .3, .7, .22, 0.), c, (.50, .43, .38))
    n('SeparateXYZ', Vector=g); X, Y, Z = n.last.outputs; H = n.m('ADD', X, Y); n('TexBrick', Vector=n('CombineXYZ', X=H, Y=Z), Scale=1., Mortar_Size=.012, Brick_Width=2.1, Row_Height=.95, Color1=(1, 1, 1, 1), Color2=(.90, .89, .88, 1), Mortar=(.55, .5, .47, 1)); br = n.last.outputs[0]; n('Mix', props=dict(data_type='RGBA', blend_type='MULTIPLY')); q = n.last; q.inputs[0].default_value = .7; n.l.new(c, q.inputs[6]); n.l.new(br, q.inputs[7]); c = q.outputs[2]
    if ink:   # incrustations de pierres dures : rinceaux
        p = n('CombineXYZ', X=H, Y=Z); a = n('TexVoronoi', 0, dict(feature='DISTANCE_TO_EDGE', voronoi_dimensions='2D'), Vector=p, Scale=1.1 * sc); b = n('TexNoise', Vector=p, Scale=3.4 * sc, Detail=2., Distortion=2.2); k = n.m('MAXIMUM', n.map(a, .05 * dens * 2, .02 * dens), n.map(n.m('ABSOLUTE', n.m('SUBTRACT', b, .5)), .035 * dens * 2, .01)); c = n.mix(n.m('MULTIPLY', k, .8), c, ink)
    return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.42, Specular_IOR_Level=.35, Subsurface_Weight=0.), *hz))
def uni(name, col, rough=.7, var=.35, sc=.8, metal=0., bump=.02):
    m, n = material(name); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=sc, Detail=9., Roughness=.68); c = n.mix(n.map(a, .3, .7), tuple(v * (1 - var) for v in col), tuple(min(1, v * (1 + var * .6)) for v in col)); n('Bump', Height=a, Strength=.4, Distance=bump); return finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=rough, Metallic=metal, Normal=n.last.outputs[0]), *hz))
def jali(name):
    m, n = material(name); g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); X, Y, Z = n.last.outputs; H = n.m('ADD', X, Y); a = n.m('ABSOLUTE', n.m('SINE', n.m('MULTIPLY', n.m('ADD', H, Z), 9.))); b = n.m('ABSOLUTE', n.m('SINE', n.m('MULTIPLY', n.m('SUBTRACT', H, Z), 9.))); k = n.map(n.m('MINIMUM', a, b), .25, .45); return finish(m, haze(n, n('BsdfPrincipled', Base_Color=n.mix(k, (.50, .43, .39), (.035, .028, .035)), Roughness=.8), *hz))
M = [marbre('marbre'), marbre('rinceaux', ink=(.20, .15, .12), sc=1.3, dens=.55), marbre('calligraphie', ink=(.05, .045, .05), sc=2.6, dens=1.1), jali('jali'), uni('or', (.75, .50, .18), .3, .2, 2., 1.), uni('gres', (.36, .125, .075), .85), uni('gres clair', (.56, .33, .22), .85), marbre('ombre', (.70, .64, .60))]
B = Bati(M); PL = 7.
def niche(cx, z0, wd, ht, dp, x0, x1, z1, y=0., m=0, border=.55, back=3, orn=1, in_=.62):
    """Travée : cadre, écoinçons décorés, niche voûtée, porte ajourée."""
    A = B.arch(cx, z0, wd / 2, z0 + ht * .60, z0 + ht); fx0, fx1, fz1 = cx - wd / 2 - border * 1.1, cx + wd / 2 + border * 1.1, z0 + ht + border * 1.8
    B.rect(x0, fx0, z0, z1, y, m); B.rect(fx1, x1, z0, z1, y, m); B.rect(fx0, fx1, fz1, z1, y, m); B.panel(fx0, fx1, z0, fz1, A, y + .12, orn); b = border * .18
    for a, c, d, e in ((fx0 - b, fx0, z0, fz1 + b), (fx1, fx1 + b, z0, fz1 + b), (fx0, fx1, fz1, fz1 + b)): B.box(a, c, y - .08, y + .14, d, e, m)
    P = A; s_ = 7
    for i in range(1, s_ + 1):
        t = i / s_; k = 1 - (1 - in_) * t ** 1.8; kh = 1 - .20 * t ** 2; Q = np.c_[cx + (A[:, 0] - cx) * k, z0 + (A[:, 1] - z0) * kh]; B.reveal(P, Q, y + .12 + dp * (i - 1) / s_, y + .12 + dp * t, 7 if m == 0 else m, True); P = Q
    yb = y + .12 + dp; hw = wd / 2 * in_; C = B.arch(cx, z0, hw * .62, z0 + ht * .34, z0 + ht * .5); top = P[:, 1].max(); B.fill(P, yb, 7 if m == 0 else m); B.fill(C, yb - .06, back); B.reveal(C, C, yb - .06, yb - .3, m)
    D = B.arch(cx, z0 + ht * .55, hw * .4, z0 + ht * .63, z0 + ht * .71); B.fill(D, yb - .06, back)
def frieze(x0, x1, z, y, m=0, h=.7): B.box(x0, x1, y - .35, y + .3, z, z + h * .35, m); B.box(x0, x1, y - .18, y + .3, z + h * .35, z + h, 1 if m == 0 else m)
def fut(x, y, z0, z1, r=.42, m=0): B.lathe(x, y, [(r * 1.5, z0), (r * 1.5, z0 + .8), (r, z0 + 1), (r, z1 - 1.6), (r * 1.7, z1 - 1.1), (r * 1.2, z1 - .8), (r * 1.9, z1 - .2), (r * 1.5, z1 + .5), (r * .3, z1 + 1.2)], m, 12); B.lathe(x, y, [(r * .3, z1 + 1.2), (r * .45, z1 + 1.5), (r * .12, z1 + 1.9), (r * .05, z1 + 3)], 4, 8)
def fleuron(x, y, z, h, r): B.lathe(x, y, [(r, z), (r * .5, z + h * .1), (r * 1.1, z + h * .2), (r * .35, z + h * .32), (r * .75, z + h * .44), (r * .25, z + h * .56), (r * .4, z + h * .66), (r * .08, z + h * .76), (r * .02, z + h)], 4, 14)
def dome(x, y, r, z, h, m=0): p = bulbe(r, z, h); B.lathe(x, y, p, m, 72); B.lathe(x, y, [(r * .20, z + h * .955), (r * .24, z + h * .965), (r * .12, z + h * 1.0), (r * .05, z + h * 1.03)], m, 24, rib=12, amp=.12); B.lathe(x, y, [(r * 1.02, z - .02 * h), (r * 1.06, z), (r * 1.02, z + .02 * h)], 1, 72); fleuron(x, y, z + h * 1.0, h * .42, r * .075)
def chattri(x, y, z, r, hc, m=0):
    B.lathe(x, y, [(r * 1.08, z), (r * 1.08, z + .35), (0.01, z + .36)], m, 8, False)
    for k in range(8): a = (k + .5) / 8 * 2 * np.pi; B.lathe(x + r * .94 * np.cos(a), y + r * .94 * np.sin(a), [(r * .085, z), (r * .07, z + .5), (r * .06, z + hc)], m, 8)
    for k in range(8):
        a = (k + 1) / 8 * 2 * np.pi; hw = r * .94 * math.sin(np.pi / 8); d = r * .94 * math.cos(np.pi / 8); B0, A0 = B.o.copy(), B.A.copy(); c, s_ = np.cos(a), np.sin(a); B.o = np.array([x + d * c, y + d * s_, 0]) @ A0 + B0; B.A = np.array([[-s_, c, 0], [-c, -s_, 0], [0, 0, 1]]) @ A0; B.panel(-hw, hw, z + hc * .45, z + hc + .5, B.arch(0, z + hc * .45, hw * .86, z + hc * .6, z + hc * .92, 8), 0, m); B.o, B.A = B0, A0
    B.lathe(x, y, [(r * .9, z + hc + .3), (r * 1.38, z + hc + .12), (r * 1.38, z + hc + .24), (r * 1.02, z + hc + .75), (r * 1.02, z + hc + 1.3)], m, 8, False); dome(x, y, r * .98, z + hc + 1.3, r * 1.75, 0)
# Mausolée
RT = 20.5; W2 = 28.5; ch = 10.
for k in range(4):
    a = k * 90; o = {0: (0, -W2), 90: (W2, 0), 180: (0, W2), 270: (-W2, 0)}[a]; B.frame((*o, PL), a); L = W2 - ch; pw = 10.6
    for s_ in (-1, 1):
        x0, x1 = sorted((s_ * pw, s_ * L)); c = (x0 + x1) / 2; niche(c, .9, 4.7, 7.2, 2.4, x0, x1, 10.2); niche(c, 10.7, 4.7, 7.2, 2.4, x0, x1, RT); B.rect(x0, x1, 0, .9, 0, 1); B.rect(x0, x1, 10.2, 10.7, 0, 1); frieze(x0, x1, RT - .4, 0, 0, 1.6); fut(s_ * L, 0, 0, RT + 3.2)
    PH = 27.5; y = -1.6; niche(0, .4, 12.6, 19.6, 6.5, -8.1, 8.1, 22.6, y, 0, .8, 3, 1, .56); B.rect(-8.1, 8.1, 0, .4, y)
    for x0, x1, z0, z1 in ((-9.9, -8.1, 0, 24.4), (8.1, 9.9, 0, 24.4), (-8.1, 8.1, 22.6, 24.4)): B.rect(x0, x1, z0, z1, y - .05, 2)
    B.box(-pw, -9.9, y - .15, 0, 0, PH, 0); B.box(9.9, pw, y - .15, 0, 0, PH, 0); B.box(-9.9, 9.9, y, 1.2, 24.4, PH, 1); B.box(-pw, pw, 0, 2.2, RT, PH, 0); frieze(-pw, pw, PH, y, 0, 1.); [fut(s_ * (pw + .1), y + .3, 0, PH + 3.4, .5) for s_ in (-1, 1)]
    c = W2 - ch / 2; d = {0: (c, -c), 90: (c, c), 180: (-c, c), 270: (-c, -c)}[a]; B.frame((*d, PL), a + 45); L = ch / 2 * 2 ** .5; niche(0, .9, 5.6, 7.4, 2.8, -L, L, 10.2); niche(0, 10.7, 5.6, 7.4, 2.8, -L, L, RT); B.rect(-L, L, 0, .9, 0, 1); B.rect(-L, L, 10.2, 10.7, 0, 1); frieze(-L, L, RT - .4, 0, 0, 1.6)
B.frame((0, 0, PL)); B.box(-W2 + 1, W2 - 1, -W2 + ch, W2 - ch, RT - .6, RT, 0); B.box(-W2 + ch, W2 - ch, -W2 + 1, W2 - 1, RT - .6, RT - .01, 0)
B.lathe(0, 0, [(12.2, RT), (12.2, RT + 1.4), (11.3, RT + 1.8), (11.3, RT + 9.4), (11.9, RT + 9.9), (11.9, RT + 10.7), (11.2, RT + 11.2)], 0, 96); B.lathe(0, 0, [(11.36, RT + 7.4), (11.36, RT + 9.2)], 1, 96); dome(0, 0, 11.1, RT + 11.2, 22.8)
for sx in (-1, 1):
    for sy in (-1, 1): chattri(sx * 17.2, sy * 17.2, RT + .3, 5.0, 5.6)
# Terrasse de marbre et minarets
T = 47.5
for k in range(4):
    a = k * 90; o = {0: (0, -T), 90: (T, 0), 180: (0, T), 270: (-T, 0)}[a]; B.frame((*o, 0), a); nb = 22; d = 2 * T / nb
    for i in range(nb): c = -T + d * (i + .5); A = B.arch(c, .7, d * .34, 3.6, 5.3, 8); B.panel(c - d / 2, c + d / 2, .7, PL - .7, A, 0, 0); B.reveal(A, A, 0, .4, 7); B.fill(A, .4, 7)
    B.box(-T, T, -.3, .3, 0, .7, 0); B.box(-T - .3, T + .3, -.5, .3, PL - .7, PL - .25, 0); B.box(-T, T, -.1, .2, PL - .25, PL + .75, 1)
B.frame(); B.box(-T, T, -T, T, PL - .5, PL, 0)
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * 43.5, sy * 43.5; z = PL; B.lathe(x, y, [(3.5, z), (3.5, z + 1.2)], 0, 8, False); H = 33.; r = lambda t: 2.75 - .85 * t
        for i in range(3):
            a, b = i / 3, (i + 1) / 3; za, zb = z + 1.2 + H * a, z + 1.2 + H * b; B.lathe(x, y, [(r(a), za), (r(b), zb - 1.4), (r(b) * 1.12, zb - 1.1), (r(b) * 1.5, zb - .35), (r(b) * 1.62, zb - .2), (r(b) * 1.62, zb + .05), (r(b) * 1.55, zb + .05), (r(b) * 1.55, zb + .95), (r(b) * 1.48, zb + .95), (r(b) * 1.48, zb + .05), (r(b), zb + .05)], 0, 40)
        chattri(x, y, z + 1.2 + H + .05, 1.95, 3.1)
# Mosquée et pavillon jumeau, en grès rouge
for s_ in (-1, 1):
    B.frame((s_ * 118, 12, 0), 0); B.box(-24, 24, -14, 14, 0, 2, 5)
    for x0, x1, h, wd in ((-22, -8, 13, 7.5), (8, 22, 13, 7.5), (-8, 8, 17.5, 9.5)): niche((x0 + x1) / 2, 2, wd, h * .72, 4, x0, x1, 2 + h, -12 - (h > 15) * 1.2, 5, .7, 7, 6); B.box(x0, x1, -11.8 - (h > 15) * 1.1 + 5, 12, 2, 2 + h, 5); frieze(x0, x1, 2 + h, -12 - (h > 15) * 1.2, 0, .8); B.box(x0, x1, -12 - (h > 15) * 1.2, -6, 1.8 + h, 2 + h, 5)
    for x, r_, z in ((-14.5, 5.4, 15), (14.5, 5.4, 15), (0, 6.8, 19.4)): B.lathe(x, 0, [(r_, z - 1), (r_, z + 2.4)], 6, 40); dome(x, 0, r_, z + 2.4, r_ * 1.95)
    for x in (-23, 23): B.lathe(x, -12.6, [(1.3, 0), (1.1, 17)], 5, 8, False); chattri(x, -12.6, 17, 1.6, 2.4, 5)
B.frame(); B.box(-170, 170, -62, 70, -1.2, 0, 6); B.box(-170, 170, -62.4, -62, -1.5, .7, 5); B.build()
# Jardin
cam = (0, -292, 4.4); y0, y1 = -300., -78.
G2 = Bati([M[0], M[6], M[5]]); 
for s_ in (-1, 1):
    a, b = sorted((s_ * 5.2, s_ * 6.3)); G2.box(a, b, y0, y1, -1.4, .18, 0); a, b = sorted((s_ * 6.3, s_ * 8.6)); G2.box(a, b, y0, y1, -1, .02, 2); a, b = sorted((s_ * 15, s_ * 19)); G2.box(a, b, y0, y1, -1, .05, 1)
    for x in (15, 19): G2.box(s_ * x - .2, s_ * x + .2, y0, y1, -1, .2, 1)
G2.box(-6.3, 6.3, y1, y1 + 1, -1.4, .18, 0); G2.box(-30, 30, y1 + 1, -61, -1, .1, 1); G2.build('jardin')
m, n = material('pelouse'); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=.25, Detail=8.); finish(m, haze(n, n('BsdfDiffuse', Color=n.mix(n.map(a, .35, .65), (.055, .095, .018), (.13, .165, .04))), *hz)); mesh('sol', [(x, y, -.05) for a, b in ((-9000, -5.5), (5.5, 9000)) for x, y in ((a, -9000), (b, -9000), (b, 9000), (a, 9000))], [(0, 1, 2, 3), (4, 5, 6, 7)], m)
wt = water('bassin', -5.2, 5.2, y0, y1, -.12, (.012, .03, .03), None, (2.2, .0012), .004)
bark = uni('ecorce', (.09, .06, .045), .9); GR = np.random.default_rng(4)
CY = [conifer(f'cy{i}', [leafmat(f'lc{i}', (.012, .032, .012), (.04, .075, .022), hz, .3, .8), bark], i, 26000, .13) for i in range(2)]
P = [(s_ * 11.8, y, 0) for s_ in (-1, 1) for y in np.arange(-268, -84, 9.2)]; scatter('cypres', P, GR.uniform(6.2, 7.6, len(P)), CY, 3, .012)
bu = broad('bu', [leafmat('lb', (.02, .05, .012), (.08, .12, .03), hz, .35, 1.), bark], 9, 9000, .07, puff=.05); P = [(s_ * x, y, 0) for s_ in (-1, 1) for x in (9.6, 14.2) for y in np.arange(-287, -80, 1.15)]; scatter('buis', P, GR.uniform(.7, .95, len(P)), bu, 5, .2)
TR = [broad(f'ar{i}', [leafmat(f'la{i}', c1, c2, hz, .35, .3), bark], 20 + i, 42000, .017, puff=.022, dense=True) for i, (c1, c2) in enumerate([((.02, .045, .012), (.07, .10, .025)), ((.03, .05, .012), (.11, .12, .03)), ((.018, .038, .016), (.05, .08, .03))])]
P = []
for s_ in (-1, 1): P += [(s_ * (31 + GR.uniform(0, 75) ** 1.0), y + GR.uniform(-5, 5), 0) for y in np.linspace(-250, -72, 60)]; P += [(s_ * GR.uniform(150, 420), GR.uniform(-60, 240), 0) for _ in range(90)]
P = np.array(P); P = P[~((abs(P[:, 0]) < 60) & (P[:, 1] < -215))]; scatter('arbres', P, GR.uniform(9, 14, len(P)), TR, 6, .05)
FL = [broad(f'fl{i}', [leafmat(f'lf{i}', c, d, None, .4, 3.), bark], 60 + i, 700, .11, puff=.07) for i, (c, d) in enumerate([((.55, .05, .07), (.8, .2, .2)), ((.8, .5, .06), (.9, .7, .2)), ((.75, .35, .45), (.9, .7, .75)), ((.05, .11, .02), (.12, .2, .04))])]
P = np.c_[np.where(GR.random(5200) < .5, -1, 1) * GR.uniform(9.9, 13.9, 5200), GR.uniform(-289, -84, 5200), np.zeros(5200)]; scatter('fleurs', P, GR.uniform(.28, .5, len(P)), FL, 7, .2)
GT = [tuft(f'g{i}', leafmat(f'lg{i}', (.05, .10, .015), (.14, .19, .04), None, .4, 1.), i, 160, 1., .9, .022, .5) for i in range(2)]; n_ = 70000; P = np.c_[np.where(GR.random(n_) < .5, -1, 1) * GR.uniform(19.4, 62, n_), -292 + 5 * (150 / 5) ** GR.random(n_), np.zeros(n_)]; scatter('gazon', P, GR.uniform(.13, .22, n_), GT, 8, .1)
az, el = 122, 17; sun(az, el, 6.2, (1, .69, .45), .7); sky(az, el, rgb('#3a62a4'), rgb('#9fb6dc'), rgb('#f6d6c0'), rgb('#ffd3a4'), .74, (.55, .75, rgb('#ffe6d2'), rgb('#9a94b8'), .85), 21.)
camera(cam, (0, 0, cam[2]), 36, (0, .085)); render(out)
