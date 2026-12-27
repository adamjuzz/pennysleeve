# Everything that is not a zombie, a boss or a floor. tools/blender-models.py hands the pieces of such a model to `finish`.
#   1. animals and other soft things are sculpted from scratch (tools/buddies.py, tools/sculpt.py) and take the place of the old piece
#   2. the rest comes from the finer building blocks of tools/fine.js; soft shapes of one colour that touch melt into one skin
import math, os, re, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sculpt, buddies, toys, gear, blender_friends as friends

ROUGH = re.compile(r'^(walker|runner|brute|spitter|bomber|foreman|tyreking|lid|mole|coach|frost|ringmaster|trench|nurse|dj|gran|cook|frog|sheet|captain|queen|professor|mayor|courier|trolley|paster|washer|ladder|hush|gong|purl|suds)\d?$')
GROUND = re.compile(r'^(road|pave|yard|corner)')
SHAPES, SCALE = {**buddies.SHAPES, **toys.SHAPES, **gear.SHAPES, **friends.SHAPES}, {**buddies.SCALE, **toys.SCALE, **gear.SCALE, **friends.SCALE}
LIFT, BUDGET = {**toys.LIFT, **friends.LIFT}, {'tortoise': 3500, **toys.BUDGET, **gear.BUDGET, **friends.BUDGET}
SEEN = {}


def ours(name):
    return name in SHAPES or not ROUGH.match(name) and not GROUND.match(name)


def sculpted(name, joint):
    """The new shape of one joint, in studs around the model's own middle, or None."""
    if name not in SHAPES:
        return None
    if name not in SEEN:
        SEEN[name] = SHAPES[name]()
    all_, k = SEEN[name], SCALE[name]
    extra = all_.get('extra', {})
    left = BUDGET.get(name, 3900) - sum(len(q[2]) for l in extra.values() for q in l)
    left = max(left, 75 * sum(len(s) for j, s in all_.items() if j != 'extra'))
    weight = {j: sum((float(np.prod(np.sort(f.hi - f.lo)[1:])) ** 0.55) * (w[0] if w else 1) for f, _, *w in s) for j, s in all_.items() if j != 'extra'}
    if all_.get(joint):
        V, N, T, C = sculpt.build(all_[joint], left * weight[joint] / sum(weight.values()))
    else:
        V, N, T, C = np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3), int), np.zeros((0, 3))
    for v, n, t, c in extra.get(joint, []):
        T = np.vstack([T, t + len(V)])
        V, N, C = np.vstack([V, v]), np.vstack([N, n]), np.vstack([C, c])
    return V * k + [0, LIFT.get(name, 0), 0], N, T, C


RAYS = [(math.sqrt(1 - y * y) * math.cos(i * 2.39996), y, math.sqrt(1 - y * y) * math.sin(i * 2.39996)) for i in range(40) for y in (1 - (i + 0.5) / 40,)]
STAND = re.compile(r'^(shop|mark|tower|gazebo|fountain|stall|stand|container|carousel|bench|lamp|hydrant|planter|barrier|umbrella|tree|palm|pine|snowman)')  # never leave the ground

NET = [np.array([(i, j, n - i - j) for i in range(n + 1) for j in range(n + 1 - i)], float) / n for n in (3, 5, 12)]  # spots spread over a triangle


def seen(B, name, joint, out, at):
    """Leaves away what nobody can see: the inside of a wall, the end of a pole inside a roof, the bottom of a house."""
    V, T, n = [], [], 0
    for v, _, t, _ in out:
        V.append(v), T.append(t + n)
        n += len(v)
    V, T = np.concatenate(V), np.concatenate(T)
    size = float(np.ptp(V, 0).max())
    tree = B.BVHTree.FromPolygons([B.Vector(v) for v in V], [tuple(map(int, t)) for t in T], epsilon=0)
    A = V[T]
    U = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0])
    U /= np.maximum(np.linalg.norm(U, axis=1, keepdims=True), 1e-12)
    floor = V[:, 1].min() + size * 0.004
    keep = np.ones(len(T), bool)
    for k, (tri, u) in enumerate(zip(A, U)):
        if not joint and STAND.match(name) and u[1] < -0.95 and tri[:, 1].max() < floor:
            keep[k] = False
            continue
        a = np.cross(u, (1, 0, 0) if abs(u[0]) < 0.8 else (0, 0, 1))
        a /= np.linalg.norm(a)
        b, mid, free = np.cross(u, a), tri.mean(0), False
        long_ = np.linalg.norm(tri - tri[[1, 2, 0]], axis=1).max() / size
        for p in NET[2 if long_ > 0.3 else 1 if long_ > 0.08 else 0] @ (tri * 0.96 + mid * 0.04):
            start = B.Vector(p + u * size * 0.0006)
            if any(tree.ray_cast(start, B.Vector(a * r[0] + u * r[1] + b * r[2]))[0] is None for r in RAYS):
                free = True
                break
        keep[k] = free
    new, n = [], 0
    for v, nn, t, c in out:
        t = t[keep[n:n + len(t)]]
        n += len(out[len(new)][2])
        use, t = np.unique(t, return_inverse=True)
        new.append((v[use], nn[use], t.reshape(-1, 3), c[use]))
    return [q for q in new if len(q[2])]


def finish(B, name, joint, P, N, C, F, pal, at):
    """One piece -> [(V, N, T, colours)]"""
    return seen(B, name, joint, shape(B, name, joint, P, N, C, F, pal, at), at)


def shape(B, name, joint, P, N, C, F, pal, at):
    new = sculpted(name, joint)
    if new:
        return [(new[0] - at, *new[1:])]
    col = pal[C].astype(float)
    size, groups, rest = float(np.max(np.ptp(P, 0))), {}, []
    for tris in B.shells(P, F):
        use = np.unique(F[tris])
        s, c = P[use], np.median(col[use], 0)
        n = N[F[tris]] / np.maximum(1e-6, np.linalg.norm(N[F[tris]], axis=-1, keepdims=True))
        area = np.linalg.norm(np.cross(P[F[tris][:, 1]] - P[F[tris][:, 0]], P[F[tris][:, 2]] - P[F[tris][:, 0]]), axis=1)
        flat = area[((n[:, 0] * n[:, 1]).sum(1) > 0.995) & ((n[:, 0] * n[:, 2]).sum(1) > 0.995)].sum() / max(1e-9, area.sum())
        span = np.ptp(s, 0)
        item = dict(tris=tris, lo=s.min(0), hi=s.max(0), size=float(span.max()))
        if flat < 0.12 and len(tris) > 60 and span.min() > size * 0.05 and np.ptp(col[use], 0).max() < 60:
            groups.setdefault(tuple(np.round(c / 12)), []).append(item)
        else:
            rest.append(tris)
    out = []
    for items in groups.values():
        while items:
            bunch, grown = [items.pop()], True
            while grown:
                grown = False
                for it in items[:]:
                    if any(np.all(it['lo'] < b['hi'] - 0.02 * size) and np.all(it['hi'] > b['lo'] + 0.02 * size) for b in bunch):
                        bunch.append(it)
                        items[:] = [q for q in items if q is not it]
                        grown = True
            tris = np.concatenate([b['tris'] for b in bunch])
            use, f = np.unique(F[tris], return_inverse=True)
            p, f = P[use], f.reshape(-1, 3)
            big = max(b['size'] for b in bunch)
            done = None
            if len(bunch) > 1 and min(b['size'] for b in bunch) > big * 0.12:
                o = B.make(p, f)
                tight = B.closed(o)
                B.bpy.data.objects.remove(o, do_unlink=True)
                if tight:
                    done = B.melt(p, f, max(int(len(tris) * 0.8), 200), big)
            if done and len(done[2]) > 40:
                out.append((*done, B.paint(done[0], p, f, col[use])))
            else:
                rest.append(tris)
    if rest:
        tris = np.concatenate(rest)
        use, f = np.unique(F[tris], return_inverse=True)
        out.append((P[use], N[use], f.reshape(-1, 3), col[use]))
    return out
