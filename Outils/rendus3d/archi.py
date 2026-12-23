"""Architecture : panneaux percés d'arcs, niches, tours tournées, dômes, clochetons."""
from studio import *
class Bati:
    def __init__(s, mats): s.mats = mats; s.V = []; s.F = []; s.M = []; s.S = []; s.n = 0; s.frame()
    def frame(s, o=(0, 0, 0), ang=0.):
        """Repère local : x le long du mur, y vers l'intérieur (profondeur), z en haut."""
        a = math.radians(ang); s.o = np.array(o, float); s.A = np.array([[math.cos(a), math.sin(a), 0], [-math.sin(a), math.cos(a), 0], [0, 0, 1]]); return s
    def add(s, V, F, m, smooth=False):
        V = np.asarray(V, float) @ s.A + s.o; F = np.asarray(F, int).reshape(-1, 4); s.V.append(V); s.F.append(F + s.n); s.M.append(np.full(len(F), m)); s.S.append(np.full(len(F), smooth)); s.n += len(V)
    def quads(s, Q, m, smooth=False): Q = np.asarray(Q, float).reshape(-1, 3); s.add(Q, np.arange(len(Q)), m, smooth)
    def rect(s, x0, x1, z0, z1, y=0., m=0):
        if x1 - x0 > 1e-4 and z1 - z0 > 1e-4: s.quads([[x0, y, z0], [x1, y, z0], [x1, y, z1], [x0, y, z1]], m)
    def box(s, x0, x1, y0, y1, z0, z1, m=0):
        v = [[x, y, z] for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]; s.add(v, [0, 3, 2, 1, 4, 5, 6, 7, 0, 1, 5, 4, 1, 2, 6, 5, 2, 3, 7, 6, 3, 0, 4, 7], m)
    def arch(s, cx, z0, hw, zs, za, n=20, kind='persan'):
        u = -np.cos(np.linspace(0, np.pi, 2 * n + 1)); u[n] = 0; a = abs(u)
        f = {'persan': .86 * np.sqrt(1 - a ** 2.1) + .14 * (1 - a) ** .8, 'rond': np.sqrt(1 - a * a), 'ogive': np.sqrt(np.maximum(0, 4 - (1 + a) ** 2)) / 3 ** .5}[kind]
        return np.r_[[[cx - hw, z0]], np.c_[cx + u * hw, zs + (za - zs) * f], [[cx + hw, z0]]]
    def panel(s, x0, x1, z0, z1, A, y=0., m=0):
        """Mur [x0,x1]×[z0,z1] percé de l'arc A."""
        s.rect(x0, A[0, 0], z0, z1, y, m); s.rect(A[-1, 0], x1, z0, z1, y, m); C = A[1:-1]
        s.quads(np.stack([np.c_[C[:-1, 0], 0 * C[1:, 0] + y, C[:-1, 1]], np.c_[C[1:, 0], 0 * C[1:, 0] + y, C[1:, 1]], np.c_[C[1:, 0], 0 * C[1:, 0] + y, 0 * C[1:, 0] + z1], np.c_[C[:-1, 0], 0 * C[1:, 0] + y, 0 * C[1:, 0] + z1]], 1), m)
    def reveal(s, A, B, y0, y1, m=0, smooth=False):
        n = len(A); s.add(np.r_[np.c_[A[:, 0], np.full(n, y0), A[:, 1]], np.c_[B[:, 0], np.full(n, y1), B[:, 1]]], np.stack([np.arange(n - 1), np.arange(1, n), np.arange(1, n) + n, np.arange(n - 1) + n], 1), m, smooth)
    def fill(s, A, y, m):
        C = A[1:-1]; k = len(C) // 2; L, R_ = C[:k + 1], C[::-1][:k + 1]; z0 = A[0, 1]; s.rect(A[0, 0], A[-1, 0], z0, C[0, 1], y, m)
        for i in range(k - 1): s.quads([[L[i, 0], y, L[i, 1]], [R_[i, 0], y, R_[i, 1]], [R_[i + 1, 0], y, R_[i + 1, 1]], [L[i + 1, 0], y, L[i + 1, 1]]], m)
        i = k - 1; s.quads([[L[i, 0], y, L[i, 1]], [cx_(L, R_, i), y, L[i, 1]], [R_[i, 0], y, R_[i, 1]], [L[k, 0], y, L[k, 1]]], m)
    def lathe(s, x, y, prof, m=0, n=48, smooth=True, rib=0, amp=0.):
        P = np.asarray(prof, float); t = np.arange(n) / n * 2 * np.pi + np.pi / n; k = 1 + amp * np.abs(np.cos(t * rib / 2)) if rib else 1 + 0 * t
        V = np.stack([x + P[:, :1] * np.cos(t) * k, y + P[:, :1] * np.sin(t) * k, np.repeat(P[:, 1:], n, 1)], -1).reshape(-1, 3); i = np.arange(len(P) - 1)[:, None] * n + np.arange(n); j = np.arange(len(P) - 1)[:, None] * n + (np.arange(n) + 1) % n; s.add(V, np.stack([i, j, j + n, i + n], -1), m, smooth)
    def build(s, name='bati'):
        o = mesh(name, np.vstack(s.V), np.vstack(s.F), s.mats, None, np.concatenate(s.M)); return o if not hasattr(s, 'S') else _sm(o, np.concatenate(s.S))
def cx_(L, R, i): return (L[i, 0] + R[i, 0]) / 2
def _sm(o, S):
    if len(S) == len(o.data.polygons): o.data.polygons.foreach_set('use_smooth', S)
    o.data.update(); return o
def bulbe(r, z, h, n=40):
    """Profil de dôme bulbeux."""
    t = np.linspace(0, 1, n); q = np.where(t < .28, 1 + .115 * np.sin(np.clip(t / .28, 0, 1) * np.pi / 2), 0); u = np.clip((t - .28) / .72, 0, 1); q = np.where(t < .28, q, 1.115 * (np.cos(u * np.pi / 2) ** .82 * (1 - .10 * u) + .02 * np.sin(u * np.pi) * 0)); return np.c_[np.maximum(r * q, .02 * r), z + h * t]
