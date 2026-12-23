import sys; from studio import *; from relief import Relief, loc
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; q = w / 4096
s = reset(w, spp, 1.0, 'AgX - High Contrast')
lat, lon = 36.0665, -112.117   # Yavapai Point
R = Relief(lat, lon, 14, -14000, 16000, -3000, 26000); AZ, FOV = 14, 52
ground = float(R.h([0.], [0.])[0]); cam = (0, 0, ground + 70); log('sol', ground)
X, Y, r = polar(cam, AZ, FOV, 260, 25000, int(3900 * max(q, .35)), int(3000 * max(q, .35)))
H = R.h(X, Y).astype(np.float64); log('relief', H.shape)
# Détail plus fin que les mesures : ravines puis bancs rocheux
n0 = slope(X, Y, H); st = 1 - n0[..., 2]; k = smooth(.04, .45, st)
H += (fbm(X / 170, Y / 170, 6, 1, True, .55) - .55) * 46 * k + (fbm(X / 60, Y / 60, 5, 5) - .5) * 9
wob = (fbm(X / 420, Y / 420, 4, 9) - .5) * 26; E = H + wob
for P, a in ((46, .72), (17, .6), (6.3, .5)):
    f = (E / P) % 1; H += (smooth(.18, .82, f) - f) * P * a * k; E = H + wob
H += (fbm(X / 14, Y / 14, 4, 12, True) - .5) * 3.2 * (.3 + k)
nn = slope(X, Y, H); st = 1 - nn[..., 2]; log('détail')
# Couches géologiques réelles, par altitude : calculées dans la matière, donc nettes à toute distance
L = [(600, '#3a3230'), (820, '#463a36'), (960, '#54443c'), (1000, '#80604a'), (1050, '#766c54'), (1190, '#8a7f64'), (1240, '#9c7a5a'), (1262, '#a3684a'), (1400, '#b0714f'), (1440, '#96543d'), (1475, '#b57c58'), (1560, '#a8674a'), (1600, '#bd8a64'), (1690, '#9d563f'), (1760, '#93503a'), (1790, '#cbb393'), (1905, '#e3d2b0'), (1935, '#ab8d6b'), (2020, '#c9b592'), (2060, '#b39c78'), (2120, '#dccdab'), (2600, '#cbb894')]
tal = smooth(.30, .10, st); C = np.zeros(H.shape + (3,)); V = np.zeros(H.shape)
# Genévriers et broussailles sur les replats
veg = smooth(.22, .06, st) * smooth(.45, .62, fbm(X / 9, Y / 9, 3, 30)) * (.35 + .65 * smooth(1000, 1900, H)); V = np.clip(smooth(.25, .06, st) * smooth(.38, .6, fbm(X / 60, Y / 60, 4, 30)) * (.45 + .55 * smooth(1000, 1900, H)), 0, 1)
forest = smooth(2130, 2230, H) * smooth(.3, .1, st); V = np.maximum(V, forest * smooth(.3, .5, fbm(X / 14, Y / 14, 3, 33)) * .95); C = np.stack([V, tal, wob / 60 + .5], -1); H += forest * 9 * vn(X / 8, Y / 8, 34)
hz = tuple(v * .62 for v in rgb('#a9b6d6'))
m, n = material('roche'); n('VertexColor', props=dict(layer_name='col')); n('SeparateColor', Color=n.last.outputs[0]); fv, ft, fw = n.last.outputs; g = n('NewGeometry', 0); n('SeparateXYZ', Vector=g); px, py, pz = n.last.outputs
z = n.m('ADD', pz, n.m('MULTIPLY', n.m('SUBTRACT', fw, .5), 60.)); z = n.m('ADD', z, n.m('MULTIPLY', n.m('SUBTRACT', n('TexNoise', Vector=g, Scale=.02, Detail=5.), .5), 14.))
c = n.ramp(n.m('DIVIDE', n.m('SUBTRACT', z, 600.), 2000.), [((a - 600) / 2000, rgb(h)) for a, h in L], 'LINEAR')
def bed(sc, k): return n('TexNoise', Vector=n('CombineXYZ', X=n.m('MULTIPLY', px, k), Y=n.m('MULTIPLY', py, k), Z=n.m('MULTIPLY', z, sc)), Scale=1., Detail=3., Roughness=.6)
b1, b2 = bed(.055, .0006), bed(.22, .002); bb = n.m('ADD', n.m('MULTIPLY', b1, .5), n.m('MULTIPLY', b2, .5)); steep = n.m('SUBTRACT', 1., n.m('MULTIPLY', ft, .7))
c = n.mix(n.m('MULTIPLY', n.map(bb, .53, .40), n.m('MULTIPLY', steep, .75)), c, (.10, .048, .034)); c = n.mix(n.m('MULTIPLY', n.map(bb, .52, .66), n.m('MULTIPLY', steep, .6)), c, (.78, .60, .42))
no = n('TexNoise', Vector=g, Scale=.09, Detail=10., Roughness=.68); c = n.mix(n.map(no, .32, .68, .45, 0.), c, (.10, .065, .05)); c = n.mix(n.m('MULTIPLY', ft, .45), c, (.30, .235, .165))
spk = n('TexNoise', Vector=g, Scale=.11, Detail=4., Roughness=.7); c = n.mix(n.m('MULTIPLY', fv, n.map(spk, .47, .53)), c, (.030, .042, .018))
hgt = n.m('ADD', n.m('MULTIPLY', no, 1.4), n.m('MULTIPLY', bb, 2.2)); n('Bump', Height=hgt, Strength=.8, Distance=5.); b = n.last.outputs[0]
bs = n('BsdfPrincipled', Base_Color=c, Roughness=.95, Normal=b, Specular_IOR_Level=.1); finish(m, haze(n, bs, 30000, hz, 1.35))
grid('terrain', X, Y, H, C, m)
riv, n = material('eau'); finish(riv, haze(n, n('BsdfPrincipled', Base_Color=(.10, .13, .08, 1), Roughness=.15), 26000, hz, 1.25))
# Genévriers et buissons : vrais volumes au premier plan
bark, n = material('ecorce'); finish(bark, haze(n, n('BsdfDiffuse', Color=(.06, .045, .035, 1)), 30000, hz, 1.35)); G = np.random.default_rng(2)
SH = [broad(f'g{i}', [leafmat(f'l{i}', c1, c2, (30000, hz, 1.35), .25, .1), bark], 50 + i, 2600, .06, puff=.05) for i, (c1, c2) in enumerate([((.022, .036, .014), (.055, .07, .026)), ((.05, .055, .026), (.12, .115, .055))])]
i, j = G.integers(0, H.shape[0], 900000), G.integers(0, H.shape[1], 900000); ok = (r[i, j] < 5200) & (st[i, j] < .22) & (G.random(len(i)) < np.minimum(1, (r[i, j] / 2600) ** 2) * (.25 + smooth(.42, .6, fbm(X[i, j] / 60, Y[i, j] / 60, 4, 30)))); i, j = i[ok], j[ok]; P = np.c_[X[i, j], Y[i, j], H[i, j] - .2]; log('buissons', len(P)); scatter('buissons', P, 1.2 + 3.0 * G.random(len(P)) ** 3, SH, 3, .1)
az, el = 286, 16; sun(az, el, 6.2, (1, .74, .48), .6)
sky(az, el, rgb('#2c5698'), rgb('#7fa3cc'), rgb('#e9cfb4'), rgb('#ffd9a0'), .62, (.53, .62, rgb('#fff3e2'), rgb('#7f88ab'), .95), 3.)
# Ombres de nuages
me = bpy.data.meshes.new('o'); z = 6000; D = 60000; me.from_pydata([(-D, -D, z), (D, -D, z), (D, D, z), (-D, D, z)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('o', me); s.collection.objects.link(o); m, n = material('ombre'); g = n('NewGeometry', 0)
f = n.map(n('TexNoise', Vector=g, Scale=.00022, Detail=4.), .5, .62, 0., .72); finish(m, n('MixShader', _0=f, _1=n('BsdfTransparent'), _2=n('BsdfDiffuse', Color=(0, 0, 0, 1)))); me.materials.append(m)
for a in ('visible_camera', 'visible_diffuse', 'visible_glossy', 'visible_transmission'): setattr(o, a, False)
a = math.radians(AZ); camera(cam, (cam[0] + 10000 * math.sin(a), cam[1] + 10000 * math.cos(a), cam[2] - 1250), FOV); render(out)
