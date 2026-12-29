# Finishes the models in Blender. Run after tools/export-models.js:
#   pip install bpy   (once; this is Blender itself, as a Python module)
#   python tools/blender-models.py [name name ...]      no names: all of them
# What it does to every piece of a model:
#   1. soft shapes of one colour that touch (a nose and a head, a sleeve and a shoulder) melt into one smooth skin
#   2. round things that are too coarse are subdivided, so their outline is round too
#   3. the shade where things meet is baked into the colours, so nothing looks pasted on
# The files in src/shared/Mesh keep their format and joints; only the shape and colours get better.
import base64, glob, math, os, re, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
CLEAN = dict(os.environ)  # before Blender changes it
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
import blender_things as things
import blender_ground as ground
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.environ.get('MESH') or os.path.join(HERE, '../src/shared/Mesh')  # MESH: a folder with a copy, to try things
import blender_people as people  # zombies and bosses are made there
GROUND = re.compile(r'^(road|pave|yard|corner)')  # floors and houses: only the shade
CROWD = set('walker walker2 walker3 walker4 runner runner2 runner3 brute spitter bomber lid mole coach trench nurse gran cook frog sheet'.split())  # there are dozens of these at a time
PLAIN = {'crate', 'piano', 'bus', 'boat'}
MARK = '-- Finished in Blender by tools/blender-models.py.'


def read(data):
    b = base64.b64decode(data)
    nv, nf, nc = struct.unpack_from('<3H', b, 0)
    pal = np.frombuffer(b, np.uint8, nc * 3, 6).reshape(-1, 3)
    p = 6 + nc * 3
    rec = np.frombuffer(b, np.dtype([('v', '<i2', 3), ('n', 'i1', 3), ('c', '<u2')]), nv, p)
    f = np.frombuffer(b, '<u2', nf * 3, p + nv * 11).reshape(-1, 3)
    return rec['v'].astype(float), rec['n'].astype(float), rec['c'].astype(int), f.astype(int), pal


def shells(P, F):
    """Connected shapes, joined by position."""
    key, idx = np.unique(np.round(P, 3), axis=0, return_inverse=True)
    idx = idx.reshape(-1)
    up = list(range(len(key)))
    def find(a):
        while up[a] != a:
            up[a] = up[up[a]]
            a = up[a]
        return a
    for t in idx[F]:
        a, b, c = map(find, t)
        up[b] = a
        up[find(c)] = a
    out = {}
    for i, t in enumerate(F):
        out.setdefault(find(idx[t[0]]), []).append(i)
    return [np.array(q) for q in out.values()]


def soft(P, N, F, tris):
    """A shape is soft when corners at the same place agree about their direction."""
    use = np.unique(F[tris])
    seen, bad = {}, 0
    for i in use:
        k = tuple(np.round(P[i], 3))
        if k in seen:
            bad += np.dot(N[i], N[seen[k]]) < 0.6 * np.linalg.norm(N[i]) * np.linalg.norm(N[seen[k]])
        else:
            seen[k] = i
    return bad <= len(seen) * 0.08


def make(P, F):
    m = bpy.data.meshes.new('m')
    m.from_pydata([tuple(v) for v in P], [], [tuple(map(int, t)) for t in F])
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-3)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new('o', m)
    bpy.context.scene.collection.objects.link(o)
    return o


def result(o):
    dg = bpy.context.evaluated_depsgraph_get()
    m = o.evaluated_get(dg).to_mesh()
    m.calc_loop_triangles()
    V = np.array([v.co[:] for v in m.vertices]).reshape(-1, 3)
    N = np.array([v.normal[:] for v in m.vertices]).reshape(-1, 3)
    T = np.array([t.vertices[:] for t in m.loop_triangles], int).reshape(-1, 3)
    o.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(o, do_unlink=True)
    return V, N, T


def closed(o):
    count = {}
    for f in o.data.polygons:
        for e in f.edge_keys:
            count[e] = count.get(e, 0) + 1
    return all(v == 2 for v in count.values())


def melt(P, F, budget, size):
    o = make(P, F)
    r = o.modifiers.new('r', 'REMESH')
    r.mode, r.voxel_size = 'VOXEL', max(size / 90, 0.012)
    s = o.modifiers.new('s', 'SMOOTH')
    s.factor, s.iterations = 0.5, 5
    # a first look, to know how much has to go
    dg = bpy.context.evaluated_depsgraph_get()
    n = sum(len(f.vertices) - 2 for f in o.evaluated_get(dg).data.polygons)
    if n > budget:
        d = o.modifiers.new('d', 'DECIMATE')
        d.ratio = budget / n
    return result(o)


def edges(P, F, rich):
    """A box or a board gets round edges."""
    o = make(P, F)
    size = np.sort(P.max(0) - P.min(0))
    b = o.modifiers.new('b', 'BEVEL')
    b.width, b.segments, b.limit_method, b.angle_limit = max(size[0] * 0.3, size[1] * 0.07), 2 if rich else 1, 'ANGLE', 0.7
    b.use_clamp_overlap = True
    w = o.modifiers.new('w', 'WEIGHTED_NORMAL')
    w.keep_sharp = False
    o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons))
    return result(o)


def rounder(P, F, ratio=0.55, levels=1, crisp=False):
    o = make(P, F)
    if crisp:  # a tin or a wheel: a rounder outline, but its rims stay sharp
        m, bm = o.data, bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.dissolve_limit(bm, angle_limit=0.03, verts=bm.verts, edges=bm.edges)
        lay = bm.edges.layers.float.get('crease_edge') or bm.edges.layers.float.new('crease_edge')
        for e in bm.edges:
            e[lay] = 1.0 if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.95 else 0.0
        bm.to_mesh(m)
        bm.free()
    s = o.modifiers.new('s', 'SUBSURF')
    s.levels, s.subdivision_type = levels, 'CATMULL_CLARK'
    if ratio < 1:
        d = o.modifiers.new('d', 'DECIMATE')
        d.ratio = ratio
    V, N, T = result(o)
    if len(V):  # subdividing shrinks: grow it back to its size
        lo, hi, a, b = P.min(0), P.max(0), V.min(0), V.max(0)
        k = (hi - lo) / np.maximum(b - a, 1e-6)
        V = (V - (a + b) / 2) * k + (lo + hi) / 2
    return V, N, T


def split(V, T, limit=0.95):
    """Corners of their own on both sides of a sharp rim."""
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    u = n / np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))
    at = {}
    for k, t in enumerate(T):
        for i in t:
            at.setdefault(int(i), []).append(k)
    NV, NN, NT, seen = [], [], np.zeros_like(T), {}
    for k, t in enumerate(T):
        for c, i in enumerate(t):
            q = sum(n[j] for j in at[int(i)] if np.dot(u[j], u[k]) > math.cos(limit))
            q = q / max(1e-9, np.linalg.norm(q))
            key = (int(i), *np.round(q, 1))
            if key not in seen:
                seen[key] = len(NV)
                NV.append(V[i]), NN.append(q)
            NT[k, c] = seen[key]
    return np.array(NV), np.array(NN), NT


def paint(V, p, f, col):
    """The colour of the nearest spot on the old shape."""
    tree = BVHTree.FromPolygons([Vector(v) for v in p], [tuple(map(int, t)) for t in f])
    out = np.zeros((len(V), 3))
    for i, v in enumerate(V):
        at, _, k, _ = tree.find_nearest(Vector(v))
        w = np.array([1 / (1e-4 + (Vector(p[j]) - at).length_squared) for j in f[k]])
        out[i] = (col[f[k]] * w[:, None]).sum(0) / w.sum()
    return out


def shade(pieces, floor, deep=False):
    """How much sky each corner sees, from 24 directions, with everything else of the model in the way."""
    allV, allT, n = [], [], 0
    for q in pieces:
        allV += [Vector(v) for v in q['V'] + q['at']]
        allT += [tuple(int(i) + n for i in t) for t in q['T']]
        n += len(q['V'])
    tree = BVHTree.FromPolygons(allV, allT, epsilon=0)
    box = np.array([v[:] for v in allV])
    span = float(np.max(box.max(0) - box.min(0)))
    far, low = min(span * 0.3, 3.2), float(box[:, 1].min())
    dirs = []
    for i in range(24):
        y = 1 - (i + 0.5) / 24
        a = i * 2.39996
        r = math.sqrt(1 - y * y)
        dirs.append((r * math.cos(a), y, r * math.sin(a)))
    dirs = np.array(dirs)
    for q in pieces:
        out, stuck = np.ones(len(q['V'])), np.zeros(len(q['V']), bool)
        for i, (v, nn) in enumerate(zip(q['V'] + q['at'], q['N'])):
            nn = nn / (np.linalg.norm(nn) or 1) if np.any(nn) else np.array([0, 1.0, 0])
            t = np.cross(nn, (1, 0, 0) if abs(nn[0]) < 0.8 else (0, 0, 1))
            t /= np.linalg.norm(t)
            b = np.cross(nn, t)
            start, lost, all_, inside = Vector(v + nn * span * 0.006), 0.0, 0.0, 0
            for d in dirs:
                w = d[1]
                hit = tree.ray_cast(start, Vector(t * d[0] + nn * d[1] + b * d[2]), far)
                all_ += w
                if hit[0] is not None:
                    lost += w * (1 - hit[3] / far * 0.7)
                    inside += hit[1].dot(t * d[0] + nn * d[1] + b * d[2]) > 0
            open_ = 1 - lost / all_
            down = 0.93 + 0.07 * min(1, max(0, (v[1] - low) / (span * 0.35))) if floor else 1
            out[i] = (0.5 + 0.5 * open_ ** 0.8) * down * (0.97 + 0.05 * max(-0.6, nn[1]))
            stuck[i] = deep and inside > 13
        for _ in range(4):  # a corner that sits inside another part is black: it takes the shade of its neighbours, or the visible end goes dark
            if not stuck.any():
                break
            add, num = np.zeros(len(out)), np.zeros(len(out))
            for a, b in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
                a, b = q['T'][:, a], q['T'][:, b]
                good = stuck[a] & ~stuck[b]
                np.add.at(add, a[good], out[b[good]])
                np.add.at(num, a[good], 1)
            got = num > 0
            out[got] = add[got] / num[got]
            stuck &= ~got
        q['ao'] = np.clip(out, q.get('least', 0), 1)


def one(path):
    name = os.path.basename(path)[:-5]
    import figure  # zombies and monsters are made there, from tools/figs/NAME.py. They need nothing from export-models.js
    own = name in figure.known()
    text = '-- Made by tools/figure.py. Do not edit by hand.' if own else open(path).read()
    if MARK in text:
        return name, 0, 0
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rows = [l for l in text.split('\n') if 'data = "' in l]
    pieces, before = [], 0
    flat, crowd = bool(GROUND.match(name)) and name not in things.SHAPES, name in CROWD
    folk = own or name in people.names()
    if own:
        pieces = figure.pieces(name)
    elif folk:
        before = sum(len(read(re.search(r'data = "([^"]*)"', r).group(1))[3]) for r in rows)
        pieces, _ = people.build(name, {re.search(r'joint = "(\w+)"', r).group(1): r for r in rows})
    for row in rows if not folk else []:
        num = lambda k: float(re.search(r'\b%s = (-?[\d.e-]+)' % k, row).group(1))
        P, N, C, F, pal = read(re.search(r'data = "([^"]*)"', row).group(1))
        P = P * num('half') / 32000
        before += len(F)
        out = []  # V, N, T, colour of each vertex
        if ground.ours(name) or ground.mark(name):  # streets, yards and landmarks
            out = ground.finish(sys.modules[__name__], name, P, F, np.array([num('x'), num('y'), num('z')]))
        elif flat:
            out.append((P, N, F, pal[C]))
        elif things.ours(name):  # weapons, buddies, cars, trees...
            joint = re.search(r'joint = "(\w+)"', row)
            out = things.finish(sys.modules[__name__], name, joint and joint.group(1), P, N, C, F, pal, np.array([num('x'), num('y'), num('z')]))
        else:
            size = float(np.max(P.max(0) - P.min(0)))
            groups, rest = {}, []
            for tris in shells(P, F):
                use = np.unique(F[tris])
                s, col = P[use], np.median(pal[C[use]].astype(float), 0)
                item = dict(tris=tris, lo=s.min(0), hi=s.max(0), size=float(np.max(s.max(0) - s.min(0))))
                hue = col / max(1, col.max())
                spread = np.abs(pal[C[use]] / np.maximum(1, pal[C[use]].max(1, keepdims=True)) - hue).max()
                item['soft'] = soft(P, N, F, tris)
                if spread < 0.12 and len(tris) >= 20 and len(tris) != 108:  # 108: a board with round edges
                    for k in groups:  # the same colour, give or take the shading that is already in it
                        k2 = np.array(k)
                        if np.abs(k2 / max(1, k2.max()) - hue).max() < 0.07 and 0.8 < col.max() / max(1, k2.max()) < 1.25:
                            groups[k].append(item)
                            break
                    else:
                        groups[tuple(col)] = [item]
                elif len(tris) == 12 and spread < 0.12 and item['size'] > (0.35 if crowd else 0.2) and name not in PLAIN:
                    new = np.unique(F[tris], return_inverse=True)[1].reshape(-1, 3)
                    done = edges(s, new, not crowd)
                    out.append((*done, paint(done[0], s, new, pal[C[use]].astype(float))))
                elif spread < 0.12 and 20 <= len(tris) < 140 and len(tris) != 108 and not crowd and item['size'] > 0.35 and name not in PLAIN:
                    new = np.unique(F[tris], return_inverse=True)[1].reshape(-1, 3)
                    o = make(s, new)
                    tight = closed(o)
                    bpy.data.objects.remove(o, do_unlink=True)
                    if tight:
                        v, _, t = rounder(s, new, 1, 1, True)
                        v, n, t = split(v, t)
                        out.append((v, n, t, paint(v, s, new, pal[C[use]].astype(float))))
                    else:
                        rest.append(item)
                else:
                    rest.append(item)
            for col, items in groups.items():
                while items:  # those that touch each other
                    bunch = [items.pop()]
                    grown = True
                    while grown:
                        grown = False
                        for it in items[:]:
                            if any(np.all(it['lo'] < b['hi']) and np.all(it['hi'] > b['lo']) for b in bunch):
                                bunch.append(it)
                                items[:] = [q for q in items if q is not it]
                                grown = True
                    tris = np.concatenate([b['tris'] for b in bunch])
                    big = max(b['size'] for b in bunch)
                    use, new = np.unique(F[tris], return_inverse=True)
                    p, f = P[use], new.reshape(-1, 3)
                    done = None
                    small = min(b['size'] for b in bunch)
                    o = make(p, f)
                    tight = closed(o)
                    bpy.data.objects.remove(o, do_unlink=True)
                    if tight and any(b['soft'] for b in bunch) and len(bunch) > 1 and big > size * 0.22 and small > big * 0.1:
                        P2, F2, k = [], [], 0
                        for b in bunch:  # first make each one round, then let them melt
                            u, w = np.unique(F[b['tris']], return_inverse=True)
                            v, t = P[u], w.reshape(-1, 3)
                            if b['soft']:
                                v, _, t = rounder(v, t, 1, 2)
                                v = (v - v.mean(0)) * 0.97 + v.mean(0)  # a ball is fuller than the many-sided shape it was
                            P2.append(v), F2.append(t + k)
                            k += len(v)
                        done = melt(np.concatenate(P2), np.concatenate(F2), int(max(len(tris) * (1.35 if crowd else 2), 130)), big)
                    elif name not in PLAIN and all(b['soft'] for b in bunch) and big > (0.7 if crowd else 0.3) and len(tris) < 420 * len(bunch):
                        done = rounder(p, f, 0.42 if crowd else 0.55)
                    if done and len(done[2]) >= 12:
                        out.append((*done, paint(done[0], p, f, pal[C[use]].astype(float))))
                    else:
                        rest += [dict(tris=tris)]
            if rest:
                tris = np.concatenate([r['tris'] for r in rest])
                use, new = np.unique(F[tris], return_inverse=True)
                out.append((P[use], N[use], new.reshape(-1, 3), pal[C[use]]))
        V, NN, T, CC, n = [], [], [], [], 0
        for v, nn, t, c in out:
            V.append(v), NN.append(nn), T.append(t + n), CC.append(c)
            n += len(v)
        pieces.append(dict(V=np.concatenate(V), N=np.concatenate(NN), T=np.concatenate(T), C=np.concatenate(CC).astype(float), at=np.array([num('x'), num('y'), num('z')]), row=row))
    if ground.ours(name):  # its shade is painted already
        for q in pieces:
            q['ao'] = np.ones(len(q['V']))
    else:
        shade(pieces, not flat, things.ours(name))
    after, new, fine = 0, [], 1 if ground.ours(name) else 4  # soft colours on the ground, no steps
    for q in pieces:
        n = q['N'] / np.maximum(np.linalg.norm(q['N'], axis=1, keepdims=True), 1e-6)
        # a little colder in the shade, the way light bounces outdoors
        a = q['ao'][:, None]
        rgb = np.clip(np.round(q['C'] * (a ** np.array([1.08, 1.04, 0.9])) / fine) * fine, 0, 255).astype(np.uint8)
        pal, idx = np.unique(rgb, axis=0, return_inverse=True)
        lo, hi = q['V'].min(0), q['V'].max(0)
        mid = (lo + hi) / 2
        half = max(float(np.max(hi - lo)) / 2, 1e-4)
        assert len(q['V']) < 60000 and len(q['T']) < 19500, name
        rec = np.zeros(len(q['V']), np.dtype([('v', '<i2', 3), ('n', 'i1', 3), ('c', '<u2')]))
        rec['v'], rec['n'], rec['c'] = np.round((q['V'] - mid) / half * 32000), np.round(n * 127), idx.reshape(-1)
        b = struct.pack('<3H', len(rec), len(q['T']), len(pal)) + pal.tobytes() + rec.tobytes() + q['T'].astype('<u2').tobytes()
        b += b'\0' * (-len(b) % 3)
        row, at = q['row'], q['at'] + mid
        for k, v in zip('xyz', at):
            row = re.sub(r'\b%s = -?[\d.e-]+' % k, '%s = %.3f' % (k, v), row, count=1)
        row = re.sub(r'half = [\d.e-]+', 'half = %.5f' % half, row)
        row = re.sub(r'data = "[^"]*"', lambda _: 'data = "%s"' % base64.b64encode(b).decode(), row)
        new.append(row)
        after += len(q['T'])
    text = text.split('\n')
    head = text[0]
    open(path, 'w').write('\n'.join([head, MARK, 'return {', *new, '}', '']))
    return name, before, after


if __name__ == '__main__':
    names = sys.argv[1:]
    if names[:1] == ['--one']:  # a helper process: makes these and says so
        for n in names[1:]:
            print('made', *one(os.path.join(DIR, n + '.luau')), flush=True)
        sys.exit()
    left = names or sorted(os.path.basename(p)[:-5] for p in glob.glob(DIR + '/*.luau'))
    count, a, b = len(left), 0, 0

    def helper(batch):
        q = subprocess.run([sys.executable, os.path.abspath(__file__), '--one', *batch], env=CLEAN, capture_output=True, text=True)
        return [l.split()[1:] for l in q.stdout.split('\n') if l.startswith('made ')], q.stderr if q.returncode else ''

    for again in range(4):  # Blender sometimes falls over: whatever is missing then is made in a fresh process
        size = 6 if again == 0 else 1
        with ThreadPoolExecutor(int(os.environ.get('JOBS', min(4, os.cpu_count() or 1)))) as pool:
            for made, wrong in pool.map(helper, [left[i:i + size] for i in range(0, len(left), size)]):
                for name, x, y in made:
                    left = [n for n in left if n != name]
                    a, b = a + int(x), b + int(y)
                    if names or int(y) > 6000:
                        print(name, x, '->', y, flush=True)
                if wrong:
                    print(wrong[-600:], file=sys.stderr)
        if not left:
            break
        print('again:', *left)
    if left:
        sys.exit('not made: ' + ' '.join(left))
    print(count, 'models,', a, 'triangles before,', b, 'after')
