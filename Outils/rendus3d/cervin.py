from studio import *; from relief2 import Cop, loc
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; q = max(w / 4096, .3)
reset(w, spp, .9, 'AgX - High Contrast'); lat, lon = 45.9832, 7.7602; R = Cop(lat, lon); fx, fy = loc(lat, lon, 45.9764, 7.6586); AZ = math.degrees(math.atan2(fx, fy)); FOV = 37; lake = 2757.; cam = (0, 0, lake + 1.7); log('azimut', AZ)
def relief(X, Y):
    H = R.h(X, Y).astype(float); dx, dy = X - fx, Y - fy; r = np.hypot(dx, dy); m = r < 2600
    # La pointe manque dans les mesures satellite : pyramide reconstruite sur ses quatre arêtes (Hörnli, Furggen, Lion, Zmutt)
    x = dx[m] + (fbm(dx[m] / 260, dy[m] / 260, 5, 41) - .5) * 150; y = dy[m] + (fbm(dx[m] / 260, dy[m] / 260, 5, 47) - .5) * 150; A = [(64, .80), (150, .98), (236, .92), (306, .76)]; d = np.zeros(x.shape)
    for (a, p), (b, q_) in zip(A, A[1:] + A[:1]):
        M = np.array([[math.sin(math.radians(a)), math.cos(math.radians(a))], [math.sin(math.radians(b)), math.cos(math.radians(b))]]); g = np.linalg.solve(M, [p, q_]); al = np.linalg.solve(M.T, np.stack([x, y])); k = (al[0] >= 0) & (al[1] >= 0); d[k] = (x * g[0] + y * g[1])[k]
    top = 4478 - d - 70 * (1 - np.exp(-d / 260)) + 38 * np.sin(d / 95) * smooth(60, 300, d); D0 = H[m]; t = 40.; H[m] = np.where(top > D0 + t, top, np.where(top < D0 - t, D0, D0 + (top - D0 + t) ** 2 / (4 * t))); return H, r
X, Y, r = polar(cam, AZ, FOV, 3., 24000, int(3700 * q), int(3300 * q), zones=[(3, 3000, .28), (3000, 10200, .66), (10200, 24000, .06)]); H, rs = relief(X, Y); far = smooth(300, 1500, r)
st = 1 - slope(X, Y, H)[..., 2]; k = smooth(.08, .4, st) * far; dip = H + .35 * X + .2 * Y
H += (fbm(X / 210, Y / 210, 7, 1, True, .56) - .55) * 150 * k + (fbm(X / 60, Y / 60, 5, 6, True, .55) - .5) * 34 * k
for P, a in ((58, .5), (21, .5)): f = ((H + .35 * X + .2 * Y) / P) % 1; H += (smooth(.15, .85, f) - f) * P * a * k
# Premier plan : petit lac de montagne et rives
near = 1 - smooth(180, 700, r); aa = np.arctan2(X, Y) - math.radians(AZ); aa = (aa + np.pi) % (2 * np.pi) - np.pi; u = r * np.sin(aa); v = r * np.cos(aa)
sh = np.hypot((u + 4) / 74, (v - 72) / 60) + (fbm(u / 26, v / 26, 5, 3) - .5) * .5; bed = np.interp(sh, [0, .9, 1, 1.12, 1.6, 4], [-3, -.8, -.04, .35, 1.8, 6]) + (fbm(u / 7, v / 7, 6, 8) - .5) * .9 * smooth(.95, 1.25, sh)
H = H * (1 - near) + (lake + np.minimum(bed, 3.2) + (fbm(u / 40, v / 40, 5, 60) - .42) * 9 * smooth(1.25, 2.2, sh)) * near; H = np.where((r > 200) & (r < 1800), np.minimum(H, lake + 4 - (r - 200) * .02), H)
snow = smooth(2750, 3250, H + (fbm(X / 300, Y / 300, 5, 11) - .5) * 700) * far
C = np.stack([np.clip(snow, 0, 1), smooth(2900, 2550, H), near], -1); hz = (33000, tuple(v * .55 for v in rgb('#a9b9e0')), 1.3)
m, n = material('sol'); n('VertexColor', props=dict(layer_name='col')); n('SeparateColor', Color=n.last.outputs[0]); fs, fg, fn = n.last.outputs; g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=.02, Detail=12., Roughness=.68); n('Mapping', Vector=g, Rotation=(.35, -.2, 0), Scale=(.004, .004, .07)); bd = n('TexNoise', Vector=n.last.outputs[0], Scale=1., Detail=6., Roughness=.65); fi = n('TexNoise', Vector=g, Scale=2.2, Detail=9., Roughness=.7)
c = n.mix(n.map(bd, .36, .64), (.072, .062, .060), (.265, .222, .19)); c = n.mix(n.map(a, .35, .6, .6, 0.), c, (.05, .045, .05)); al = n.mix(n.map(a, .4, .6), (.045, .06, .022), (.13, .11, .045)); c = n.mix(n.m('MULTIPLY', fg, .8), c, al); nr = n.mix(n.map(fi, .35, .65), (.05, .042, .026), (.17, .145, .10)); c = n.mix(fn, c, nr)
n('NewGeometry'); n('SeparateXYZ', Vector=n.last.outputs['Normal']); nx, ny, nz = n.last.outputs; sn = n('TexNoise', Vector=g, Scale=.009, Detail=13., Roughness=.70); v = n.m('ADD', nz, n.m('ADD', n.m('MULTIPLY', n.m('SUBTRACT', sn, .5), 1.5), n.m('MULTIPLY', n.m('SUBTRACT', bd, .5), .9))); v = n.m('ADD', v, n.m('MULTIPLY', ny, .10)); fs = n.m('MULTIPLY', fs, n.map(v, .49, .61)); c = n.mix(fs, c, (.82, .86, .93)); hg = n.m('ADD', a, n.m('MULTIPLY', bd, .5)); n('Bump', Height=hg, Strength=n.m('MULTIPLY', n.m('SUBTRACT', 1., fn), n.m('SUBTRACT', .9, n.m('MULTIPLY', fs, .55))), Distance=26.); b = n.last.outputs[0]; n('Bump', Height=fi, Strength=n.m('MULTIPLY', fn, .8), Distance=.12, Normal=b); b = n.last.outputs[0]
finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.8, Normal=b, Specular_IOR_Level=.15), *hz)); grid('terrain', X, Y, H, C, m); log('relief')
a0 = math.radians(AZ); e1 = np.array([math.cos(a0), -math.sin(a0)]); e2 = np.array([math.sin(a0), math.cos(a0)]); p = [(*(e1 * i + e2 * j), lake) for i, j in ((-110, 3), (110, 3), (110, 180), (-110, 180))]
o = water('eau', -1, 1, -1, 1, 0, (.01, .028, .03), None, (1.6, .0022), .005); [setattr(o.data.vertices[i], 'co', p[i]) for i in range(4)]
rm, n = material('pierre'); g = n('NewGeometry', 0); a = n('TexNoise', Vector=g, Scale=3., Detail=12., Roughness=.7); l = n('TexNoise', Vector=g, Scale=7., Detail=5.); c = n.mix(n.map(a, .3, .7), (.06, .055, .05), (.30, .265, .22)); c = n.mix(n.map(l, .56, .64, 0., .75), c, (.30, .27, .09)); n('Bump', Height=a, Strength=.8, Distance=.08); b = n.last.outputs[0]; finish(rm, n('BsdfPrincipled', Base_Color=c, Roughness=.9, Normal=b, Specular_IOR_Level=.2))
RK = [rock(f'r{i}', rm, i) for i in range(6)]; TF = [tuft(f't{i}', leafmat(f'h{i}', c1, c2, None, .4, .6), i, 110, 1., .3, .010) for i, (c1, c2) in enumerate([((.05, .085, .018), (.13, .16, .04)), ((.09, .10, .025), (.24, .22, .07))])]
G = np.random.default_rng(5)
def place(N_, vmin, vmax, f):
    j = vmin * (vmax / vmin) ** G.random(N_); i = G.uniform(-.40, .40, N_) * j * 1.15; ij = np.stack([i, j], 1); xy = ij @ np.stack([e1, e2]); s = np.hypot((i + 4) / 74, (j - 72) / 60) + (fbm(i / 26, j / 26, 5, 3) - .5) * .5; z = np.interp(s, [0, .9, 1, 1.12, 1.6, 4], [-3, -.8, -.04, .35, 1.8, 6]) + (fbm(i / 7, j / 7, 6, 8) - .5) * .9 * smooth(.95, 1.25, s); ok = f(s, i, j); return np.c_[xy, lake + np.minimum(z, 3.2) + (fbm(i / 40, j / 40, 5, 60) - .42) * 9 * smooth(1.25, 2.2, s)][ok]
P = place(5200, 4, 190, lambda s, i, j: (s > .93) & (s < 1.9) & (fbm(i / 9, j / 9, 3, 40) > .42)); scatter('rochers', P, (.10 + .9 * G.random(len(P)) ** 5) * (.35 + .65 * smooth(6, 22, np.hypot(P[:, 0], P[:, 1]))), RK, 1, .3)
P = place(160000, 3.5, 200, lambda s, i, j: (s > 1.04) & (fbm(i / 5, j / 5, 4, 50) > .44)); scatter('herbes', P, G.uniform(.10, .26, len(P)), TF, 2, .1); log('herbes', len(P))
az, el = 138, 15; sun(az, el, 7., (1, .72, .50), .6); sky(az, el, rgb('#1f4286'), rgb('#6f94cf'), rgb('#e8c3bd'), rgb('#ffcfa6'), .62, (.535, .7, rgb('#ffdcc8'), rgb('#8388b4'), .9), 11.)
camera(cam, (1000 * math.sin(a0), 1000 * math.cos(a0), cam[2]), FOV, (0, .065)); render(out)
