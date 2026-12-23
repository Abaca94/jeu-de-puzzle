"""Outils communs aux rendus 3D (Blender/Cycles)."""
import bpy, math, sys, time
import numpy as np
T0 = time.time()
def log(*a): print(f'[{time.time()-T0:.0f}s]', *a, flush=True)
_r = np.random.default_rng(7); _P = _r.random((512, 512)).astype(np.float32)
def vn(x, y, s=0):
    """Bruit de valeur lissé, 0..1"""
    x = np.asarray(x, np.float64) + s * 37.7; y = np.asarray(y, np.float64) + s * 91.3
    i = np.floor(x); j = np.floor(y); u = (x - i).astype(np.float32); v = (y - j).astype(np.float32); i = i.astype(np.int64) & 511; j = j.astype(np.int64) & 511
    u = u * u * u * (u * (u * 6 - 15) + 10); v = v * v * v * (v * (v * 6 - 15) + 10); I = (i + 1) & 511; J = (j + 1) & 511
    return (_P[j, i] * (1 - u) + _P[j, I] * u) * (1 - v) + (_P[J, i] * (1 - u) + _P[J, I] * u) * v
def fbm(x, y, o=5, s=0, ridge=False, g=.5):
    t = 0; a = 1; n = 0
    for k in range(o):
        v = vn(x * 2.03 ** k, y * 2.03 ** k, s + k * 3); t = t + a * ((1 - abs(2 * v - 1)) if ridge else v); n += a; a *= g
    return t / n
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def lin(h):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]); return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def mix(a, b, t): t = np.asarray(t)[..., None]; return a * (1 - t) + b * t
def reset(w, spp, exposure=0, look='AgX - Medium High Contrast'):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; r = s.render; r.engine = 'CYCLES'
    r.resolution_x = w; r.resolution_y = round(w * 2731 / 4096); r.resolution_percentage = 100; c = s.cycles; c.samples = spp; c.use_adaptive_sampling = True; c.adaptive_threshold = .02
    c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.max_bounces = 6; c.diffuse_bounces = 3; c.glossy_bounces = 4; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 6
    s.view_settings.view_transform = 'AgX'; s.view_settings.look = look; s.view_settings.exposure = exposure; r.image_settings.file_format = 'PNG'; r.use_persistent_data = False
    s.world = bpy.data.worlds.new('w'); return s
def camera(pos, look, fov, shift=(0, 0)):
    from mathutils import Vector
    d = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', d); bpy.context.scene.collection.objects.link(o); o.location = pos
    o.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat('-Z', 'Y').to_euler(); d.angle = math.radians(fov); d.clip_start = .1; d.clip_end = 5e5; d.shift_x, d.shift_y = shift; bpy.context.scene.camera = o; return o
def sundir(az, el): a, e = math.radians(az), math.radians(el); return (math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))
def sun(az, el, power, color, size=.55):
    from mathutils import Vector
    l = bpy.data.lights.new('s', 'SUN'); l.energy = power; l.color = color; l.angle = math.radians(size); o = bpy.data.objects.new('s', l); bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = (-Vector(sundir(az, el))).to_track_quat('-Z', 'Y').to_euler(); return o
class N:
    """Petit assembleur de nœuds."""
    def __init__(s, tree): s.t = tree; s.l = tree.links
    def __call__(s, type_, out=0, props={}, **k):
        n = s.t.nodes.new('ShaderNode' + type_)
        for a, b in props.items(): setattr(n, a, b)
        for a, b in k.items():
            a = int(a[1:]) if a[0] == '_' else a.replace('_', ' ')
            i = n.inputs[a]
            if hasattr(b, 'links') : s.l.new(b, i)
            else: i.default_value = b
        s.last = n; return n.outputs[out]
    def m(s, op, a, b=0., c=0.): return s('Math', props=dict(operation=op), _0=a, _1=b, _2=c)
    def ramp(s, f, stops, interp='EASE'):
        o = s('ValToRGB', Fac=f); r = s.last.color_ramp; r.interpolation = interp
        while len(r.elements) < len(stops): r.elements.new(.5)
        for e, (p, c) in zip(r.elements, stops): e.position = p; e.color = (*c, 1) if len(c) == 3 else c
        return o
    def map(s, x, a, b, c=0., d=1.): return s('MapRange', props=dict(interpolation_type='SMOOTHSTEP'), Value=x, From_Min=a, From_Max=b, To_Min=c, To_Max=d)
    def mix(s, f, a, b): s('Mix', props=dict(data_type='RGBA')); n = s.last; [(s.l.new(v, n.inputs[i]) if hasattr(v, 'links') else setattr(n.inputs[i], 'default_value', v if i == 0 else (*v, 1) if len(v) == 3 else v)) for i, v in ((0, f), (6, a), (7, b))]; return n.outputs[2]
def rgb(h): return tuple(float(v) for v in lin(h))
def sky(az, el, zen, mid, hor, glow, gain=1., cloud=None, seed=0.):
    """Ciel dégradé + halo solaire + nuages projetés sur un plan, éclairés depuis le soleil. cloud = (couverture, échelle, clair, ombre, opacité)"""
    w = bpy.context.scene.world; w.use_nodes = True; t = w.node_tree; t.nodes.clear(); n = N(t)
    d = n('TexCoord', 0); d = n.last.outputs['Generated']; n('SeparateXYZ', Vector=d); X, Y, Z = n.last.outputs; z = n.m('MAXIMUM', Z, 0.)
    c = n.ramp(n.m('POWER', z, .5), [(0, hor), (.33, mid), (.95, zen)])
    S = sundir(az, el); dot = n('VectorMath', 1, dict(operation='DOT_PRODUCT'), _0=d, _1=S); g = n.m('POWER', n.m('MAXIMUM', dot, 0.), 6.); c = n.mix(n.m('MULTIPLY', g, .75), c, glow)
    if cloud:
        cov, sc, lit, sha, op = cloud; k = n.m('DIVIDE', 1., n.m('ADD', z, .045)); u, v = n.m('MULTIPLY', X, k), n.m('MULTIPLY', Y, k)
        def dens(du, dv):
            p = n('CombineXYZ', X=n.m('ADD', u, du), Y=n.m('ADD', v, dv), Z=seed)
            return n('TexNoise', 0, dict(noise_dimensions='3D'), Vector=p, Scale=sc, Detail=11., Roughness=.56, Distortion=.25)
        a = dens(0., 0.); b = dens(S[0] * .16 / sc, S[1] * .16 / sc); al = n.map(a, 1 - cov, 1 - cov + .2)
        lt = n.map(n.m('SUBTRACT', a, b), -.05, .06); th = n.map(a, 1 - cov + .06, 1 - cov + .32); L = n.m('MULTIPLY', n.m('ADD', .25, n.m('MULTIPLY', lt, .75)), n.m('SUBTRACT', 1., n.m('MULTIPLY', th, .55)))
        cc = n.mix(n.m('MINIMUM', n.m('ADD', L, n.m('MULTIPLY', g, .4)), 1.), sha, lit); fade = n.map(z, .0, .09); c = n.mix(n.m('MULTIPLY', n.m('MULTIPLY', al, op), fade), c, cc)
    n('Background', Color=c, Strength=gain); o = t.nodes.new('ShaderNodeOutputWorld'); t.links.new(n.last.outputs[0], o.inputs[0])
def haze(n, bsdf, L, col, power=1., mist=None):
    """Perspective atmosphérique, seulement pour l'œil"""
    n('CameraData'); d = n.last.outputs['View Distance']; f = n.m('SUBTRACT', 1., n.m('EXPONENT', n.m('MULTIPLY', n.m('POWER', n.m('DIVIDE', d, L), power), -1.)))
    if mist:   # nappe de brume : (altitude, épaisseur, distance, force)
        n('SeparateXYZ', Vector=n('NewGeometry', 0)); k = n.m('EXPONENT', n.m('MULTIPLY', n.m('MAXIMUM', n.m('SUBTRACT', n.last.outputs[2], mist[0]), 0.), -1 / mist[1])); k = n.m('MULTIPLY', n.m('MULTIPLY', k, mist[3]), n.m('SUBTRACT', 1., n.m('EXPONENT', n.m('DIVIDE', d, -mist[2])))); f = n.m('SUBTRACT', 1., n.m('MULTIPLY', n.m('SUBTRACT', 1., f), n.m('SUBTRACT', 1., k)))
    n('LightPath'); f = n.m('MULTIPLY', f, n.m('MAXIMUM', n.last.outputs['Is Camera Ray'], n.last.outputs['Is Glossy Ray'])); e = n('Emission', Color=(*col, 1), Strength=1.); return n('MixShader', _0=f, _1=bsdf, _2=e)
def material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear(); return m, N(m.node_tree)
def finish(m, sh): o = m.node_tree.nodes.new('ShaderNodeOutputMaterial'); m.node_tree.links.new(sh, o.inputs[0]); return m
def grid(name, X, Y, Z, col=None, mat=None, smooth=True):
    a, b = Z.shape; me = bpy.data.meshes.new(name); i = np.arange(a * b, dtype=np.int32).reshape(a, b)
    q = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4); me.vertices.add(a * b); me.vertices.foreach_set('co', np.stack([X, Y, Z], -1).astype(np.float32).ravel())
    me.loops.add(q.size); me.loops.foreach_set('vertex_index', q.ravel()); me.polygons.add(len(q)); me.polygons.foreach_set('loop_start', np.arange(0, q.size, 4, dtype=np.int32))
    if smooth: me.polygons.foreach_set('use_smooth', np.ones(len(q), bool))
    if col is not None: at = me.color_attributes.new('col', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.dstack([col, np.ones((a, b))]).astype(np.float32).ravel())
    me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def polar(cam, az, fov, r0, r1, na, nr, margin=1.12, zones=None):
    """Grille en éventail depuis la caméra : densité constante à l'écran."""
    A = np.radians(az + np.linspace(-fov / 2 * margin, fov / 2 * margin, na)); r = r0 * (r1 / r0) ** np.linspace(0, 1, nr) if zones is None else np.concatenate([np.geomspace(a, b, int(nr * p), endpoint=False) if a < b * .3 else np.linspace(a, b, int(nr * p), endpoint=False) for a, b, p in zones]); A, r = np.meshgrid(A, r); return cam[0] + r * np.sin(A), cam[1] + r * np.cos(A), r
def slope(X, Y, Z):
    P = np.stack([X, Y, Z], -1); a = np.gradient(P, axis=1); b = np.gradient(P, axis=0); nrm = np.cross(a, b); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True) + 1e-9; nrm *= np.sign(nrm[..., 2:]) + 1e-9; return nrm
def render(path):
    import os
    if os.environ.get('ZONE'):   # essai : ne calcule qu'une fenêtre x0,y0,x1,y1 (0..1, depuis le bas)
        a = bpy.context.scene.render; a.use_border = a.use_crop_to_border = True; a.border_min_x, a.border_min_y, a.border_max_x, a.border_max_y = map(float, os.environ['ZONE'].split(','))
    if os.environ.get('PASSES'):   # profondeur et orientation des surfaces, pour les croquis
        c = bpy.context.scene; v = c.view_layers[0]; v.use_pass_z = v.use_pass_normal = True; c.cycles.use_denoising = False; f = c.render.image_settings
        if hasattr(f, 'media_type'): f.media_type = 'MULTI_LAYER_IMAGE'
        f.file_format = 'OPEN_EXR_MULTILAYER'; f.color_depth = '16'
    bpy.context.scene.render.filepath = path; log('rendu…'); bpy.ops.render.render(write_still=True); log('fini', path)
def mesh(name, V, F, mats, col=None, mi=None, smooth=False, link=True):
    """Maillage quelconque : F = triangles ou quads (n, k)."""
    V = np.asarray(V, np.float32); F = np.asarray(F, np.int32); me = bpy.data.meshes.new(name); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel()); k = F.shape[1]
    me.loops.add(F.size); me.loops.foreach_set('vertex_index', F.ravel()); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start', np.arange(0, F.size, k, dtype=np.int32))
    for m in (mats if isinstance(mats, (list, tuple)) else [mats]): me.materials.append(m)
    if mi is not None: me.polygons.foreach_set('material_index', np.asarray(mi, np.int32))
    if smooth: me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    if col is not None: me.color_attributes.new('col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', np.c_[col, np.ones(len(V))].astype(np.float32).ravel())
    me.update(); me.validate(); o = bpy.data.objects.new(name, me)
    if link: bpy.context.scene.collection.objects.link(o)
    return o
def cards(rng, C, D, L, Wd, bend=0.):
    """Feuilles : losanges centrés en C, dirigés selon D, orientation aléatoire."""
    D = D / np.linalg.norm(D, axis=1, keepdims=True); S = np.cross(D, rng.normal(size=D.shape)); S /= np.linalg.norm(S, axis=1, keepdims=True); L = np.asarray(L).reshape(-1, 1); Wd = np.asarray(Wd).reshape(-1, 1)
    V = np.stack([C - D * L / 2, C + S * Wd / 2, C + D * L / 2, C - S * Wd / 2], 1).reshape(-1, 3); return V, np.arange(len(V)).reshape(-1, 4)
def tube(P, R, k=7):
    P = np.asarray(P, float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); a = np.where(np.abs(T[:, 2:]) > .9, [[1, 0, 0]], [[0, 0, 1]]); u = np.cross(T, a); u /= np.linalg.norm(u, axis=1, keepdims=True); v = np.cross(T, u)
    t = np.arange(k) / k * 2 * np.pi; V = (P[:, None] + np.asarray(R).reshape(-1, 1, 1) * (np.cos(t)[None, :, None] * u[:, None] + np.sin(t)[None, :, None] * v[:, None])).reshape(-1, 3)
    i = np.arange(len(P) - 1)[:, None] * k + np.arange(k); j = np.arange(len(P) - 1)[:, None] * k + (np.arange(k) + 1) % k; return V, np.stack([i, j, j + k, i + k], -1).reshape(-1, 4)
def join(parts):
    V, F, M, n = [], [], [], 0
    for v, f, m in parts: V.append(v); F.append(f + n); M.append(np.full(len(f), m)); n += len(v)
    return np.vstack(V), np.vstack(F), np.concatenate(M)
def conifer(name, mats, seed=1, n=2600, spread=.2):
    """Sapin de hauteur 1."""
    g = np.random.default_rng(seed); h = 1 - g.random(n) ** .6 * .9; h = np.sort(h); a = np.floor(g.random(n) * 9 + h * 40) * 2.399 + g.normal(0, .12, n); rm = spread * (1 - h) ** .8 * (.75 + .35 * g.random(n)); u = g.random(n) ** .55; r = rm * u
    C = np.c_[r * np.cos(a), r * np.sin(a), h - r * .45 + .02]; D = np.c_[np.cos(a) + g.normal(0, .4, n), np.sin(a) + g.normal(0, .4, n), -.35 + g.normal(0, .25, n)]
    v, f = cards(g, C, D, .055 * (1.25 - h) * g.uniform(.7, 1.3, n), .02 * (1.3 - h)); t = tube([[0, 0, -.03], [0, 0, .5], [0, 0, .99]], [.014, .008, .001], 5); return mesh(name, *(lambda q: (q[0], q[1], mats, None, q[2]))(join([(v, f, 0), (*t, 1)])), link=False)
def broad(name, mats, seed=1, n=5000, leaf=.035, shape=(.42, .42, .36), base=.62, trunk=.03, branches=True, puff=.032, dense=False):
    """Feuillu de hauteur ~1 : branches ramifiées, feuilles aux extrémités."""
    g = np.random.default_rng(seed); P = []; tips = []
    def grow(p, d, l, r, k):
        q = [p]; 
        for _ in range(4): d = d + g.normal(0, .13, 3) + np.array([0, 0, .03]); d /= np.linalg.norm(d); p = p + d * l / 4; q.append(p)
        P.append((*tube(q, np.linspace(r, r * .68, 5), 6 if k < 3 else 4), 1))
        if k >= 5: tips.append(p); return
        if k >= 3: tips.append(q[2])
        if dense and k >= 3: tips.extend(q[1:])
        for _ in range(3 if k else 5): grow(p, d * .75 + g.normal(0, .52, 3) * np.array([1, 1, .7]), l * g.uniform(.62, .82), r * .6, k + 1)
    grow(np.zeros(3), np.array([0, 0, 1.]), .27, trunk, 0); T = np.array(tips); c = T[g.integers(0, len(T), n)] + g.normal(0, puff, (n, 3)); v, f = cards(g, c, g.normal(size=(n, 3)) + [0, 0, -.2], leaf * g.uniform(.6, 1.3, n), leaf * .55)
    q = join([(v, f, 0)] + P); return mesh(name, q[0] / T[:, 2].max(), q[1], mats, None, q[2], link=False)
def leafmat(name, c1, c2, hz=None, trans=.35, scale=.05):
    m, n = material(name); n('ObjectInfo'); r = n.last.outputs['Random']; g = n('NewGeometry', 0); t = n('TexNoise', Vector=g, Scale=scale, Detail=2.); c = n.mix(n.m('ADD', n.m('MULTIPLY', r, .6), n.m('MULTIPLY', t, .4)), c1, c2)
    b = n('MixShader', _0=trans, _1=n('BsdfDiffuse', Color=c), _2=n('BsdfTranslucent', Color=c)); return finish(m, haze(n, b, *hz) if hz else b)
def scatter(name, P, S, src, seed=0, tilt=.06):
    """Répartit des copies (instances) de src aux points P, à l'échelle S."""
    P = np.asarray(P, np.float32); g = np.random.default_rng(seed); parts = src if isinstance(src, list) else [src]; w = g.integers(0, len(parts), len(P))
    for i, o in enumerate(parts):
        k = w == i; p = P[k]
        if not len(p): continue
        me = bpy.data.meshes.new(name); me.vertices.add(len(p)); me.vertices.foreach_set('co', p.ravel()); me.attributes.new('s', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', (np.asarray(S)[k][:, None] * g.uniform(.85, 1.15, (len(p), 3))).astype(np.float32).ravel())
        me.attributes.new('r', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', np.c_[g.normal(0, tilt, (len(p), 2)), g.random(len(p)) * 6.283].astype(np.float32).ravel()); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        t = bpy.data.node_groups.new(name, 'GeometryNodeTree'); t.interface.new_socket('G', in_out='INPUT', socket_type='NodeSocketGeometry'); t.interface.new_socket('G', in_out='OUTPUT', socket_type='NodeSocketGeometry'); N_ = t.nodes.new; L = t.links.new
        a, b, ip, oi = N_('NodeGroupInput'), N_('NodeGroupOutput'), N_('GeometryNodeInstanceOnPoints'), N_('GeometryNodeObjectInfo'); oi.inputs['Object'].default_value = o; L(a.outputs[0], ip.inputs['Points']); L(oi.outputs['Geometry'], ip.inputs['Instance'])
        for nm, sk in (('s', 'Scale'), ('r', 'Rotation')):
            q = N_('GeometryNodeInputNamedAttribute'); q.data_type = 'FLOAT_VECTOR'; q.inputs[0].default_value = nm; L(q.outputs[0], ip.inputs[sk])
        L(ip.outputs[0], b.inputs[0]); ob.modifiers.new('g', 'NODES').node_group = t
def water(name, X0, X1, Y0, Y1, z, col, hz, wave=(1., .02), rough=.03):
    m, n = material(name); g = n('NewGeometry', 0); n('Mapping', Vector=g, Scale=(1, 2.2, 1)); g = n.last.outputs[0]; a = n('TexNoise', Vector=g, Scale=wave[0], Detail=6., Roughness=.55); b = n('TexNoise', Vector=g, Scale=wave[0] * .07, Detail=3.)
    n('CameraData'); d = n.last.outputs['View Distance']; calm = n.map(b, .42, .6, .25, 1.); st = n.m('MULTIPLY', calm, wave[1]); n('Bump', Height=n.m('MULTIPLY', a, st), Strength=1., Distance=1.); nb = n.last.outputs[0]
    n('Fresnel', IOR=1.33, Normal=nb); f = n.last.outputs[0]; s = n('MixShader', _0=f, _1=n('BsdfDiffuse', Color=(*col, 1)), _2=n('BsdfGlossy', Color=(.95, .97, 1, 1), Roughness=rough, Normal=nb)); finish(m, haze(n, s, *hz) if hz else s)
    return mesh(name, [(X0, Y0, z), (X1, Y0, z), (X1, Y1, z), (X0, Y1, z)], [(0, 1, 2, 3)], m)
def rock(name, mat, seed=0, n=48):
    t, p = np.meshgrid(np.linspace(0, 2 * np.pi, n * 2 + 1), np.linspace(1e-3, np.pi - 1e-3, n)); d = np.stack([np.sin(p) * np.cos(t), np.sin(p) * np.sin(t), np.cos(p)], -1); g = np.random.default_rng(seed); r = np.full(t.shape, 1.)
    for _ in range(16): v = g.normal(size=3); v /= np.linalg.norm(v); r = np.minimum(r, g.uniform(.55, .9) / np.maximum(d @ v, .05))   # facettes
    r = r * (1 + .10 * (fbm(d[..., 0] * 5 + seed, d[..., 1] * 5 + d[..., 2] * 4, 5, seed) - .5)); P = d * r[..., None] * [1, .8, .6]; o = grid(name, P[..., 0], P[..., 1], P[..., 2], None, mat); bpy.context.scene.collection.objects.unlink(o); return o
def tuft(name, mat, seed=0, n=90, h=1., spread=.35, w=.012, lean=.5):
    """Touffe d'herbe : brins courbés à trois segments."""
    g = np.random.default_rng(seed); a = g.random(n) * 6.283; r = spread * np.sqrt(g.random(n)); b = np.c_[r * np.cos(a), r * np.sin(a), 0 * a]; t = g.normal(0, lean, (n, 2)); L = h * g.uniform(.5, 1, n); s = np.c_[-np.sin(a), np.cos(a), 0 * a] * w; V, F = [], []
    for k, (u, q) in enumerate(((0, 1), (.4, .8), (.75, .5), (1, .05))): c = b + np.c_[t * (L * u ** 2)[:, None], L * u * (1 - .15 * u)]; V += [c - s * q, c + s * q]
    i = np.arange(n); F = [np.stack([2 * k * n + i, (2 * k + 1) * n + i, (2 * k + 3) * n + i, (2 * k + 2) * n + i], 1) for k in range(3)]; return mesh(name, np.vstack(V), np.vstack(F), mat, link=False)
