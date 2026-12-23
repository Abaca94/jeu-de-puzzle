from studio import *; from relief import Relief, loc
w, spp, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]; q = max(w / 4096, .3)
reset(w, spp, .85, 'AgX - High Contrast'); lat, lon = 35.5215, 138.7530; R = Relief(lat, lon, 13, -22000, 22000, -40000, 2000)
fx, fy = loc(lat, lon, 35.3627, 138.7307); AZ = math.degrees(math.atan2(fx, fy)); FOV = 40; lake = float(R.h([fx * .05], [fy * .05])[0]); cam = (0, 0, lake + 3.2); log('lac', lake, 'azimut', AZ)
X, Y, r = polar(cam, AZ, FOV, 60, 34000, int(3700 * q), int(3300 * q), zones=[(400, 11000, .16), (11000, 21500, .78), (21500, 34000, .06)]); H = R.h(X, Y).astype(float); lk = H < lake + 2.5
n0 = slope(X, Y, H); st = 1 - n0[..., 2]; alt = H; k = smooth(.02, .3, st); hi = smooth(2000, 2700, H)
cx, cy = X - fx, Y - fy; th = np.arctan2(cx, cy); R0 = np.hypot(cx, cy)   # ravines rayonnantes du volcan
wt = (fbm(cx / 900, cy / 900, 4, 71) - .5) * .07; gul = fbm((th + wt) * 30 + 40, R0 / 5200 + wt * 3, 4, 3, True, .45); H += hi * (gul - .5) * 40 * smooth(120, 900, R0); H += (fbm(X / 150, Y / 150, 6, 1, True) - .5) * (34 * k + 6) * (1 - .8 * hi) * ~lk
st = 1 - slope(X, Y, H)[..., 2]; line = 2380 + 260 * (fbm(th * 9 + 9, R0 / 5000, 4, 7) - .5) * 2 + 420 * (gul - .55) * 1.6; snow = smooth(-70, 190, H - line) * (1 - .35 * smooth(.32, .5, st)); snow = np.clip(snow, 0, 1)
forest = smooth(2450, 2050, H + 220 * (fbm(X / 500, Y / 500, 5, 15) - .5)); clear = smooth(.56, .64, fbm(X / 700, Y / 700, 5, 17)) * smooth(1150, 950, H)
H = np.where(lk, lake - .4, np.minimum(H, lake + np.maximum(H - lake - 2.5, 0) * 1.6 + .02) + forest * (1 - clear) * 13 * fbm(X / 13, Y / 13, 3, 19) * smooth(1500, 5000, r) * smooth(lake + 5, lake + 22, H)); C = np.stack([snow, forest, clear], -1)
hz = (30000, tuple(v * .62 for v in rgb('#c3c4e2')), 1.35, (lake, 45, 5200, .62))
m, n = material('sol'); n('VertexColor', props=dict(layer_name='col')); n('SeparateColor', Color=n.last.outputs[0]); fs, ff, fc = n.last.outputs; g = n('NewGeometry', 0)
a = n('TexNoise', Vector=g, Scale=.03, Detail=10., Roughness=.66); b = n('TexNoise', Vector=g, Scale=.004, Detail=6.)
c = n.mix(n.map(a, .3, .7), (.055, .042, .046), (.17, .125, .115)); fo = n.mix(n.map(b, .35, .65), (.018, .034, .017), (.055, .066, .024)); c = n.mix(ff, c, fo); c = n.mix(n.m('MULTIPLY', fc, .8), c, (.16, .15, .07)); c = n.mix(n.m('MULTIPLY', fs, n.map(a, .28, .46, .55, 1.)), c, (.86, .89, .95))
n('Bump', Height=a, Strength=.7, Distance=9.); nb = n.last.outputs[0]; finish(m, haze(n, n('BsdfPrincipled', Base_Color=c, Roughness=.85, Normal=nb, Specular_IOR_Level=.12), *hz)); grid('terrain', X, Y, H, C, m)
water('eau', -9000, 9000, -12000, 400, lake, (.012, .035, .05), hz, (.5, .011), .01)
# Forêt des rives : vrais arbres en 3D
bark, n = material('ecorce'); finish(bark, haze(n, n('BsdfDiffuse', Color=(.05, .035, .028, 1)), *hz))
G = np.random.default_rng(3); A = [conifer(f's{i}', [leafmat(f'l{i}', (.018, .036, .016), (.04, .062, .022), hz), bark], i, 1500) for i in range(3)]; B = [broad(f'b{i}', [leafmat(f'f{i}', c1, c2, hz), bark], i, 2600, .05) for i, (c1, c2) in enumerate([((.06, .075, .022), (.12, .11, .035)), ((.03, .05, .02), (.07, .08, .03))])]
nt = int(420000); rr_ = 700 * (7500 / 700) ** G.random(nt); aa = np.radians(AZ + G.uniform(-FOV / 2 - 2, FOV / 2 + 2, nt)); x, y = rr_ * np.sin(aa), rr_ * np.cos(aa); h = R.h(x, y); keep = (h > lake + 3) & (fbm(x / 700, y / 700, 5, 17) < .6) & (fbm(x / 60, y / 60, 3, 5) > .36); P = np.c_[x, y, h][keep]; con = fbm(P[:, 0] / 400, P[:, 1] / 400, 4, 23) + G.normal(0, .08, len(P)) > .47; log('arbres', len(P))
scatter('conif', P[con], G.uniform(11, 21, con.sum()), A, 1); scatter('feuil', P[~con], G.uniform(8, 14, (~con).sum()), B, 2)
az, el = 64, 15; sun(az, el, 6.5, (1, .72, .52), .6)
sky(az, el, rgb('#23447f'), rgb('#7f9fcf'), rgb('#f0c9b8'), rgb('#ffc99a'), .70, (.555, .55, rgb('#ffe9dc'), rgb('#8a8db5'), .9), 5.)
# Cerisiers au premier plan
br, n = material('branche'); g = n('NewGeometry', 0); t = n('TexNoise', Vector=g, Scale=14., Detail=6.); n('Bump', Height=t, Strength=.6, Distance=.03); nb = n.last.outputs[0]; finish(br, n('BsdfDiffuse', Color=n.mix(t, (.03, .02, .018), (.13, .09, .075)), Normal=nb))
pet = leafmat('petale', (.80, .42, .50), (.92, .74, .78), None, .42, 1.3)
def at(d, az_, z): a_ = math.radians(AZ + az_); return (d * math.sin(a_), d * math.cos(a_), lake + z)
for i, (d, az_, z, S) in enumerate([(20, 25.5, -3, 9.5), (27, 21, -3.5, 8), (24, -26, -3, 8.5)]):
    o = broad(f'c{i}', [pet, br], 40 + i, int(260000), .0036, dense=True, puff=.011, trunk=.024); o.location = at(d, az_, z); o.scale = (S,) * 3; o.rotation_euler = (0, 0, i * 2.1); bpy.context.scene.collection.objects.link(o)
a = math.radians(AZ + 1.5); camera(cam, (cam[0] + 1000 * math.sin(a), cam[1] + 1000 * math.cos(a), cam[2]), FOV, (0, .10)); render(out)
