# Light versions of the models, for phones and for very big crowds: the same pieces, joints and colours with about a quarter of the triangles.
#   pip install bpy   (once; this is Blender itself, as a Python module)
#   python3 tools/lite.py [name name ...]      no names: all in the list below. Run it again after a model was remade
# Reads src/shared/Mesh, writes src/shared/MeshLite. Meshes.luau picks one of the two. `lune run test/load` says when one is out of date
import base64, glob, os, re, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
CLEAN = dict(os.environ)  # before Blender changes it
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = os.path.join(HERE, '../src/shared/Mesh'), os.path.join(HERE, '../src/shared/MeshLite')
ROW = re.compile(r'\{ roll.*?data = "([^"]*)" \}')
BOSS = set('foreman tyreking frost ringmaster dj captain queen professor mayor gong purl suds oak slobber'.split())
HOUSE = re.compile(r'^(shop\d|tower|car|van|bus|boat|carousel|wheel|gazebo|tree|pine|palm|balloons|planter|container|fountain|stand)$')
CROWD, LARGE, STREET = 1600, 3000, 0.36  # triangles of a zombie, of a boss, and the share that is left of a thing on the street


def read(data):
    b = base64.b64decode(data)
    nv, nf, nc = struct.unpack_from('<3H', b, 0)
    pal = np.frombuffer(b, np.uint8, nc * 3, 6).reshape(-1, 3)
    rec = np.frombuffer(b, np.dtype([('v', '<i2', 3), ('n', 'i1', 3), ('c', '<u2')]), nv, 6 + nc * 3)
    f = np.frombuffer(b, '<u2', nf * 3, 6 + nc * 3 + nv * 11).reshape(-1, 3)
    return rec['v'].astype(float), rec['n'].astype(float), pal[rec['c']].astype(float), f.astype(int)


def hued(C):  # the baked shade is not a border, another colour is
    return C / np.maximum(C.max(-1, keepdims=True), 1) * 255 * 0.7 + C * 0.3


def thin(P, N, C, F, want):
    """Fewer triangles. Corners between two colours and on sharp outlines go last. Then every new corner gets the colour and
    direction of the old surface right below it, so eyes, mouths and stripes stay where they were."""
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    key, idx = np.unique(np.round(P), axis=0, return_inverse=True)
    idx = idx.reshape(-1)
    T = idx[F]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    _, once = np.unique(np.sort(T, 1), axis=0, return_index=True)
    T = T[np.sort(once)]
    lo, hi = np.full((len(key), 3), 1e9), np.full((len(key), 3), -1e9)
    hue = hued(C)
    np.minimum.at(lo, idx, hue)
    np.maximum.at(hi, idx, hue)
    for a, b in ((0, 1), (1, 2), (2, 0)):  # what the corners around it look like
        for x, y in ((a, b), (b, a)):
            np.minimum.at(lo, T[:, x], lo[T[:, y]].copy())
            np.maximum.at(hi, T[:, x], hi[T[:, y]].copy())
    edge = np.clip(((hi - lo).max(1) - 70) / 110, 0, 1)
    m = bpy.data.meshes.new('m')
    m.from_pydata((key / 32000).tolist(), [], T.tolist())
    o = bpy.data.objects.new('o', m)
    bpy.context.scene.collection.objects.link(o)
    g = o.vertex_groups.new(name='w')
    for i, w in enumerate(edge):
        g.add([i], 1 - 0.7 * float(w), 'REPLACE')
    d = o.modifiers.new('d', 'DECIMATE')
    d.ratio, d.vertex_group, d.vertex_group_factor, d.use_collapse_triangulate = min(1, want / len(T)), 'w', 0.5, True
    q = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    q.calc_loop_triangles()
    V = np.array([v.co[:] for v in q.vertices], float) * 32000
    K = np.array([t.vertices[:] for t in q.loop_triangles], int)
    o.to_mesh_clear()
    bpy.data.objects.remove(o)
    tree = BVHTree.FromPolygons([tuple(p / 32000) for p in P], F.tolist(), epsilon=0)
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    def under(at, n):  # colour and direction of the old surface at a spot, seen from the side n
        best, far = None, 1e9
        hit, _, f, dist = tree.ray_cast(Vector(at + n * 0.1), Vector(-n), 0.16)  # what you would see from outside, not what lies under it
        if f is not None and fn[f] @ n > 0.3:
            best, at = f, np.array(hit)
        for _, _, f, dist in [] if best is not None else tree.find_nearest_range(Vector(at), 0.05) or [tree.find_nearest(Vector(at))]:
            if f is not None:
                cost = dist + max(0, 0.5 - fn[f] @ n) * 0.1  # the near surface that looks the same way, not the back of a thin sheet
                if cost < far:
                    best, far = f, cost
        A, B, D = P[F[best]]
        e1, e2, w = B - A, D - A, at * 32000 - A
        m_ = np.array([[e1 @ e1, e1 @ e2], [e1 @ e2, e2 @ e2]]) + np.eye(2) * 1e-6
        u, v = np.clip(np.linalg.solve(m_, [w @ e1, w @ e2]), 0, 1)
        if u + v > 1:
            u, v = u / (u + v), v / (u + v)
        k = np.array([1 - u - v, u, v])
        c = C[F[best]]
        nn = k @ N[F[best]]
        return nn / max(np.linalg.norm(nn), 1e-6), c[np.argmax(k)] if np.ptp(hued(c), axis=0).max() > 60 else k @ c
    corners, out, tris = {}, [], []
    for t in K:
        p = V[t]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        size = np.linalg.norm(n)
        if size < 1e-3:
            continue
        n /= size
        mid, tri = p.mean(0), []
        own = under(mid / 32000, n)[1]
        for i in range(3):
            nn, c = under((p[i] + (mid - p[i]) * 0.12) / 32000, n)
            if np.abs(hued(c) - hued(own)).max() > 45:  # a triangle has one colour: a mixed one looks like spilled paint
                c = own
            if nn @ n < 0.1:
                nn = n
            for r in range(len(corners.setdefault(t[i], []))):  # corners that look nearly the same are one corner
                j = corners[t[i]][r]
                if out[j][1] @ nn > 0.9 and np.abs(out[j][2] - c).max() < 26:
                    tri.append(j)
                    break
            else:
                corners[t[i]].append(len(out))
                tri.append(len(out))
                out.append((p[i], nn, c))
        tris.append(tri)
    return np.array([x[0] for x in out]), np.array([x[1] for x in out]), np.array([x[2] for x in out]), np.array(tris)


def one(name):
    text = open(os.path.join(SRC, name + '.luau')).read()
    rows = [(m.group(0), read(m.group(1))) for m in ROW.finditer(text)]
    assert rows and len(rows) == text.count('data = "'), name + ': cannot read it'
    before = sum(len(r[1][3]) for r in rows)
    goal = before * STREET if HOUSE.match(name) else LARGE if name in BOSS else CROWD
    share = [len(d[3]) * (1.25 if 'joint = "head"' in r or 'joint = "jaw"' in r else 1) for r, d in rows]
    new, after = [], 0
    for (row, (P, N, C, F)), s in zip(rows, share):
        want = max(24, goal * s / sum(share))
        half = float(re.search(r'half = ([\d.e-]+)', row).group(1))
        if want < len(F) * 0.95:
            V, N, C, F = thin(P, N, C, F, want)
        else:
            V = P
        lo, hi = V.min(0), V.max(0)
        mid, size = (lo + hi) / 2, max(float((hi - lo).max()) / 2, 1)
        pal, idx = np.unique(np.clip(np.round(C / 4) * 4, 0, 255).astype(np.uint8), axis=0, return_inverse=True)
        rec = np.zeros(len(V), np.dtype([('v', '<i2', 3), ('n', 'i1', 3), ('c', '<u2')]))
        rec['v'], rec['n'], rec['c'] = np.round((V - mid) / size * 32000), np.round(N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6) * 127), idx.reshape(-1)
        b = struct.pack('<3H', len(rec), len(F), len(pal)) + pal.tobytes() + rec.tobytes() + F.astype('<u2').tobytes()
        b += b'\0' * (-len(b) % 3)
        for k, v in zip('xyz', mid / 32000 * half):
            was = float(re.search(r'\b%s = (-?[\d.e-]+)' % k, row).group(1))
            row = re.sub(r'\b%s = -?[\d.e-]+' % k, '%s = %.3f' % (k, was + v), row, count=1)
        row = re.sub(r'half = [\d.e-]+', 'half = %.5f' % (half * size / 32000), row)
        new.append('\t' + re.sub(r'data = "[^"]*"', lambda _: 'data = "%s"' % base64.b64encode(b).decode(), row) + ',')
        after += len(F)
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, name + '.luau'), 'w').write('\n'.join(['-- Made by tools/lite.py. Do not edit by hand.', '-- From: %d %d' % (len(rows), before), 'return {', *new, '}', '']))
    return name, before, after


if __name__ == '__main__':
    names = sys.argv[1:]
    if names[:1] == ['--one']:
        for n in names[1:]:
            print('made', *one(n), flush=True)
        sys.exit()
    def jointed(p):
        s = open(p).read()
        return 'joint = "shinL"' in s
    left = names or sorted(n for n, p in ((os.path.basename(p)[:-5], p) for p in glob.glob(SRC + '/*.luau')) if HOUSE.match(n) or jointed(p))
    def helper(batch):
        q = subprocess.run([sys.executable, os.path.abspath(__file__), '--one', *batch], env=CLEAN, capture_output=True, text=True)
        return q.stdout, q.stderr if q.returncode else ''
    a = b = 0
    with ThreadPoolExecutor(int(os.environ.get('JOBS', 2))) as pool:
        for said, wrong in pool.map(helper, [left[i:i + 6] for i in range(0, len(left), 6)]):
            for l in said.split('\n'):
                if l.startswith('made '):
                    _, n, x, y = l.split()
                    left = [k for k in left if k != n]
                    a, b = a + int(x), b + int(y)
                    print(n, x, '->', y, flush=True)
            if wrong:
                print(wrong[-900:], file=sys.stderr)
    if left:
        sys.exit('not made: ' + ' '.join(left))
    print(a, 'triangles before,', b, 'after')
