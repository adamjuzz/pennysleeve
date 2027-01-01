# The striped border around every spot that is about to hurt: a low wall in black and white, so it also says "danger" to somebody
# who cannot tell red from green, and it can be seen between many feet.   python3 tools/hazard.py
import base64, math, os, struct
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../src/shared/Mesh')
PAL = [(255, 255, 255), (42, 24, 48)]


def write(name, rim, stripes):
    """rim(u): a point on the outline, u from 0 to 1. Every second stripe is dark."""
    V, N, C, T = [], [], [], []
    for i in range(stripes):
        a, b = np.array(rim(i / stripes)), np.array(rim((i + 1) / stripes))
        for (r1, y1), (r2, y2) in (((0.9, -0.05), (0.95, 0.05)), ((0.95, 0.05), (1.0, -0.05))):  # inside, outside
            q = [(a[0] * r1, y1, a[1] * r1), (b[0] * r1, y1, b[1] * r1), (b[0] * r2, y2, b[1] * r2), (a[0] * r2, y2, a[1] * r2)]
            n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0]))
            turn = n[1] < 0
            n = -n if turn else n
            k = len(V)
            V += q
            N += [n / np.linalg.norm(n)] * 4
            C += [i % 2] * 4
            T += [(k, k + 2, k + 1), (k, k + 3, k + 2)] if turn else [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    rec = np.zeros(len(V), np.dtype([('v', '<i2', 3), ('n', 'i1', 3), ('c', '<u2')]))
    rec['v'], rec['n'], rec['c'] = np.round(np.array(V) * 32000), np.round(np.array(N) * 127), C
    b = struct.pack('<3H', len(V), len(T), 2) + np.array(PAL, np.uint8).tobytes() + rec.tobytes() + np.array(T, '<u2').tobytes()
    b += b'\0' * (-len(b) % 3)
    open(os.path.join(OUT, name + '.luau'), 'w').write('\n'.join(['-- Made by tools/hazard.py. Do not edit by hand.', '-- Finished in tools/hazard.py: nothing for Blender to do.', 'return {',
        '\t{ roll = false, x = 0.000, y = 0.000, z = 0.000, half = 1.00000, data = "%s" },' % base64.b64encode(b).decode(), '}', '']))


def square(u):
    s, t = divmod(u * 4, 1)
    return [(t * 2 - 1, -1), (1, t * 2 - 1), (1 - t * 2, 1), (-1, 1 - t * 2)][int(s) % 4]


write('hazard', lambda u: (math.cos(u * 2 * math.pi), math.sin(u * 2 * math.pi)), 32)
write('hazardbox', square, 32)
