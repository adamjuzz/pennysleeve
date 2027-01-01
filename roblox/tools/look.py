"""Draws the screens that test/look wrote down, and says what is wrong with them.
  lune run test/look OUTDIR 844x390,1920x1080 mid        (first ./build.sh)
  python3 tools/look.py OUTDIR [NAME ...]                one PNG for each screen, and sheet-SIZE.png with all of them
It warns about: text that does not fit, touch areas under 44 pixels, weak contrast, buttons under Roblox's own buttons or the notch.
BACK=folder: pictures of the street to put behind, as world-844x390.png (tools/blender-scene.py makes them). Needs numpy and Pillow.
It is not Roblox: fonts and line breaks can differ a little. Gotham is drawn as Inter."""
import json, math, os, re, sys
from glob import glob
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
HEAD = HERE + '/font/FredokaOne.ttf'
BODY = next((f for f in ('/usr/share/fonts/opentype/inter/Inter-Bold.otf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf') if os.path.exists(f)), HEAD)
K = 2  # drawn bigger, then made smaller: clean edges
fonts, rgb = {}, lambda c: tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def font(name, px):  # px: the height of a line, which is what Roblox calls TextSize
    path = HEAD if name == 'FredokaOne' else BODY
    px = max(4, round(px * 2) / 2)
    if (path, px) not in fonts:
        f = ImageFont.truetype(path, 100)
        fonts[path, px] = ImageFont.truetype(path, px * 100 / sum(f.getmetrics()))
    return fonts[path, px]


# ---------- Little 3D pictures ----------
def solid(kind):  # triangles of a simple shape of size 1
    if kind in ('ball', 'Ball'):
        g = [[(math.sin(a) * math.cos(b) / 2, math.cos(a) / 2, math.sin(a) * math.sin(b) / 2) for b in np.linspace(0, math.tau, 13)] for a in np.linspace(0, math.pi, 8)]
        return np.array([t for i in range(7) for j in range(12) for t in ((g[i][j], g[i][j + 1], g[i + 1][j]), (g[i + 1][j], g[i][j + 1], g[i + 1][j + 1]))])
    if kind == 'Cylinder':
        c = [(math.cos(a) / 2, math.sin(a) / 2) for a in np.linspace(0, math.tau, 17)]
        out = []
        for (a, b), (x, y) in zip(c, c[1:]):
            out += [((-.5, a, b), (.5, a, b), (-.5, x, y)), ((-.5, x, y), (.5, a, b), (.5, x, y)), ((.5, 0, 0), (.5, a, b), (.5, x, y)), ((-.5, 0, 0), (-.5, x, y), (-.5, a, b))]
        return np.array(out)
    out = []
    for ax in range(3):
        for s in (-.5, .5):
            q = []
            for a, b in ((-.5, -.5), (-.5, .5), (.5, .5), (.5, -.5)):
                v = [0, 0, 0]
                v[ax], v[(ax + 1) % 3], v[(ax + 2) % 3] = s, a, b
                q.append(v)
            out += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    return np.array(out)


class Models:
    def __init__(self, path):
        d = json.load(open(path))
        self.views, self.meshes, self.shapes, self.done = d['views'], d['meshes'], {}, {}

    def picture(self, n, w, h):
        if (n, w, h) in self.done:
            return self.done[n, w, h]
        V, tris, cols = self.views[n - 1], [], []
        for p in V['parts']:
            k, c = p['k'], np.array(p['m'])
            if k in self.meshes:
                q = self.meshes[k]
                v = np.array(q['p']).reshape(-1, 3, 3) * (np.array(p['s']) / np.array(q['s']))
                col = np.array(q['c']).reshape(-1, 3, 3).mean(1) * 255
            else:
                v = self.shapes.setdefault(k, solid(k)) * np.array(p['s'])
                col = np.tile(np.array(rgb(p['c']), float), (len(v), 1))
            tris.append(v @ c[3:].reshape(3, 3).T + c[:3]), cols.append(col)
        t, col = np.concatenate(tris), np.concatenate(cols)
        nor = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        nor /= np.linalg.norm(nor, axis=1)[:, None] + 1e-9
        cam = np.array(V['cam'])
        v = (t - cam[:3]) @ cam[3:].reshape(3, 3)
        facing = np.einsum('ij,ij->i', nor, t[:, 0] - cam[:3])
        nor = np.where(facing[:, None] > 0, -nor, nor)
        light = np.clip(nor @ (np.array([1, 1.6, 1]) / 2.14), 0, 1)
        col = np.clip(col * (0.64 + 0.5 * light[:, None]), 0, 255).astype(int)
        f = h / 2 / math.tan(math.radians(V['fov']) / 2)
        z = np.maximum(-v[:, :, 2], .01)
        xy = np.stack([w / 2 + v[:, :, 0] / z * f, h / 2 - v[:, :, 1] / z * f], -1)
        im = Image.new('RGBA', (w, h))
        d = ImageDraw.Draw(im)
        for i in np.argsort(-z.mean(1)):
            d.polygon([tuple(q) for q in xy[i]], fill=(*col[i], 255))
        self.done[n, w, h] = im
        return im


# ---------- Drawing one screen ----------
class Screen:
    def __init__(self, path, models, back):
        self.d, self.models, self.name = json.load(open(path)), models, os.path.basename(path)[:-5]
        self.w, self.h, self.warn, self.press = self.d['w'], self.d['h'], [], []
        if back and os.path.exists(back):
            im = Image.open(back).convert('RGB').resize((self.w * K, self.h * K))
        else:
            im = Image.new('RGB', (self.w * K, self.h * K), (122, 116, 128))
        self.im = im.convert('RGBA')
        for g in sorted(self.d['roots'], key=lambda g: g['order']):
            l, t, r, b = g['inset']
            self.kids(g, (l, t, self.w - l - r, self.h - t - b), 1, 0, (0, 0, self.w, self.h), None, [])
        if self.d['phone']:
            self.roblox()
        self.touch()

    def box(self, o, area, k):  # where it is, in pixels
        x, y, w, h = area
        S, P, A, own = o['size'], o['pos'], o['anchor'], o.get('scale', 1)
        bw, bh = (S[0] * w + S[1] * k) * own, (S[2] * h + S[3] * k) * own
        if o.get('ratio'):
            bw, bh = min(bw, bh * o['ratio']), min(bh, bw / o['ratio'])
        if o['auto'] in ('Y', 'XY') and (o.get('list') or o.get('t')):
            bh = max(bh, self.tall(o, bw, k * own))
        return [x + P[0] * w + P[1] * k - A[0] * bw, y + P[2] * h + P[3] * k - A[1] * bh, bw, bh]

    def inner(self, o, b, k):
        p = o.get('pad')
        if not p:
            return b
        l, t, r, d = p[0][0] * b[2] + p[0][1] * k, p[1][0] * b[3] + p[1][1] * k, p[2][0] * b[2] + p[2][1] * k, p[3][0] * b[3] + p[3][1] * k
        return [b[0] + l, b[1] + t, b[2] - l - r, b[3] - t - d]

    def tall(self, o, w, k):
        p = o.get('pad', [[0, 0]] * 4)
        h = (p[1][1] + p[3][1]) * k
        if o.get('t'):
            f = font(o['font'], o['ts'] * k)
            return h + len(self.lines(o, f, w - (p[0][1] + p[2][1]) * k)) * o['ts'] * k
        kids = [self.box(c, (0, 0, w, 0), k)[3] for c in o['kids']]
        return h + sum(kids) + max(0, len(kids) - 1) * o['list']['pad'][1] * k

    def kids(self, o, area, k, rot, clip, under, trail):
        kids = o['kids']
        L, G = o.get('list'), o.get('grid')
        spots = {}
        if L or G:
            order = sorted(kids, key=lambda c: c['order'])
            x, y = area[0], area[1]
            if L:
                side, gap = L['dir'] == 'Horizontal', L['pad'][1] * k
                sizes = [self.box(c, area, k) for c in order]
                run = sum(s[2 if side else 3] for s in sizes) + gap * max(0, len(sizes) - 1)
                left = (area[2] if side else area[3]) - run
                at = {'Center': left / 2, 'Right': left, 'Bottom': left}.get(L['hx' if side else 'vy'], 0)
                for c, s in zip(order, sizes):
                    off = (area[3] - s[3]) if side else (area[2] - s[2])
                    off *= {'Center': .5, 'Right': 1, 'Bottom': 1}.get(L['vy' if side else 'hx'], 0)
                    spots[id(c)] = [x + at, y + off, s[2], s[3]] if side else [x + off, y + at, s[2], s[3]]
                    at += s[2 if side else 3] + gap
            else:
                C, P = G['cell'], G['pad']
                cw, ch = C[0] * area[2] + C[1] * k, C[2] * area[3] + C[3] * k
                px, py = P[0] * area[2] + P[1] * k, P[2] * area[3] + P[3] * k
                n = max(1, int((area[2] + px + .5) // (cw + px)))
                for i, c in enumerate(order):
                    spots[id(c)] = [x + i % n * (cw + px), y + i // n * (ch + py), cw, ch]
        for c in sorted(kids, key=lambda c: c['z']):
            self.draw(c, spots.get(id(c)) or self.box(c, area, k), k * c.get('scale', 1), rot, clip, under, trail + [o.get('name', '')])

    def shape(self, size, r, fill):
        m = Image.new('L', size)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), r, fill=fill)
        return m

    def colours(self, o, size, col, a):  # a colour, or what a UIGradient makes of it
        g = o.get('grad')
        if not g:
            return Image.new('RGBA', size, (*col, round(a * 255)))
        w, h = size
        if g['rot'] % 180 == 90 and w > 1:  # every column is the same
            return self.colours(o, (1, h), col, a).resize(size)
        t = math.radians(g['rot'])
        y, x = np.mgrid[0:h, 0:w]
        u, v = (x + .5) / w - .5 - g['off'][0], (y + .5) / h - .5 - g['off'][1]
        reach = abs(math.cos(t)) + abs(math.sin(t))
        q = np.clip((u * math.cos(t) + v * math.sin(t)) / reach + .5, 0, 1)
        out = np.zeros((h, w, 4))
        for i in range(3):
            out[..., i] = np.interp(q, [e[0] for e in g['c']], [rgb(e[1])[i] for e in g['c']]) * col[i] / 255
        out[..., 3] = np.interp(q, [e[0] for e in g['a']], [e[1] for e in g['a']]) * a * 255
        return Image.fromarray(out.round().astype('uint8'), 'RGBA')

    def paste(self, im, at, rot, mid, clip):
        """mid: what a turned thing turns around"""
        if rot:
            pad = int(math.hypot(*im.size) / 2) + 2
            big = Image.new('RGBA', (pad * 2, pad * 2))
            c = (pad - im.width // 2, pad - im.height // 2)
            big.paste(im, c)
            turn = (c[0] + mid[0] - at[0], c[1] + mid[1] - at[1])
            im, at = big.rotate(-rot, center=turn, resample=Image.BICUBIC), (at[0] - c[0], at[1] - c[1])
        x, y = int(round(at[0])), int(round(at[1]))
        l, t, r, b = [int(round(v * K)) for v in (clip[0], clip[1], clip[0] + clip[2], clip[1] + clip[3])]
        l, t, r, b = max(l, x, 0), max(t, y, 0), min(r, x + im.width, self.im.width), min(b, y + im.height, self.im.height)
        if r > l and b > t:
            self.im.alpha_composite(im.crop((l - x, t - y, r - x, b - y)), (l, t))

    def draw(self, o, b, k, rot, clip, under, trail):
        rot += o['rot']
        w, h = max(1, round(b[2] * K)), max(1, round(b[3] * K))
        if b[2] <= 0 or b[3] <= 0 or w > 9000 or h > 9000:  # nothing to see, but the things in it can be
            return self.kids(o, b, k, rot, clip, under, trail)
        at, mid = (b[0] * K, b[1] * K), ((b[0] + b[2] / 2) * K, (b[1] + b[3] / 2) * K)
        c = o.get('corner')
        r = min(c[0] * min(b[2], b[3]) + c[1] * k, min(b[2], b[3]) / 2) * K if c else 0
        for s in o.get('strokes', []):
            if not s['text']:
                e = round(s['w'] * k * K)
                m = self.shape((w + e * 2, h + e * 2), r + e if r else e / 2, 255)
                m.paste(0, (e, e), self.shape((w, h), r, 255))
                q = Image.new('RGBA', m.size, (*rgb(s['c']), 255))
                q.putalpha(m.point(lambda v: int(v * s['a'])))
                self.paste(q, (at[0] - e, at[1] - e), rot, mid, clip)
        if o['ba'] > 0:
            q = self.colours(o, (w, h), rgb(o['bg']), o['ba'])
            if r:
                q.putalpha(ImageChops.multiply(q.getchannel('A'), self.shape((w, h), r, 255)))
            self.paste(q, at, rot, mid, clip)
            if o['ba'] > .6 and not o.get('grad'):
                under = o['bg']
            elif o.get('grad'):
                under = None
        if o.get('view'):
            self.paste(self.models.picture(o['view'], w, h), at, rot, mid, clip)
        inside = self.inner(o, b, k)
        if o.get('t'):
            self.text(o, inside, b, k, rot, mid, clip, under, trail)
        if 'press' in o and o['press']:
            x0, y0, x1, y1 = max(b[0], clip[0]), max(b[1], clip[1]), min(b[0] + b[2], clip[0] + clip[2]), min(b[1] + b[3], clip[1] + clip[3])
            if x1 - x0 > 1 and y1 - y0 > 1:
                self.press.append((o.get('en') or o.get('t') or o['name'], (x0, y0, x1 - x0, y1 - y0), b, trail))
        inner_clip = clip
        if o['clip'] or o['class'] == 'ScrollingFrame':
            x0, y0 = max(clip[0], b[0]), max(clip[1], b[1])
            inner_clip = (x0, y0, max(0, min(clip[0] + clip[2], b[0] + b[2]) - x0), max(0, min(clip[1] + clip[3], b[1] + b[3]) - y0))
        if o['class'] == 'ScrollingFrame':
            C = o['canvas']
            full = C[2] * b[3] + C[3] * k
            if full > b[3] + 1:
                e = Image.new('RGBA', (max(1, round(o['bar'] * k * K)), max(1, round(b[3] * b[3] / full * K))), (*rgb(o['barc']), 255))
                self.paste(e, (at[0] + w - e.width, at[1] + o['down'][1] / full * h * k), 0, mid, clip)
            inside = [inside[0], inside[1] - o['down'][1] * k, inside[2], inside[3]]
        self.kids(o, inside, k, rot, inner_clip, under, trail)

    def lines(self, o, f, w):
        out = []
        for row in re.sub(r'<[^>]+>', '', o['t']).split('\n') if o['rich'] else o['t'].split('\n'):
            line = ''
            for word in row.split(' '):
                more = line + ' ' + word if line else word
                if o['wrap'] and line and f.getlength(more) > w:
                    out.append(line)
                    line = word
                else:
                    line = more
            out.append(line)
        return out

    def text(self, o, b, whole, k, rot, mid, clip, under, trail):
        size, w, h = o['ts'] * k * K, b[2] * K, b[3] * K
        if o['scaled']:
            size = h
            while size > 4:
                f = font(o['font'], size)
                l = self.lines(o, f, w)
                if len(l) * size <= h and max(f.getlength(q) for q in l) <= w:
                    break
                size *= .96
        f = font(o['font'], size)
        rows = self.lines(o, f, w)
        wide = max(f.getlength(q) for q in rows)
        seen = o['ta'] > .3 and under is not False and b[0] < clip[0] + clip[2] and b[1] < clip[1] + clip[3] and b[1] + b[3] > clip[1]
        if seen and not any(s['text'] for s in o.get('strokes', [])):
            say = o['t'].replace('\n', ' | ')
            if o['cut'] and wide > w:
                pass
            elif wide > w * 1.02 + 2:
                self.warn.append(f'too wide ({wide / w:.0%}): {say}')
            elif len(rows) * size > h * 1.12 + 2 and len(rows) > 1:
                self.warn.append(f'too high ({len(rows) * size / h:.0%}): {say}')
            if size / K < 9.5:
                self.warn.append(f'small letters ({size / K:.1f} px): {say}')
            if under and o['sa'] <= 0:
                c = self.contrast(rgb(o['tc']), rgb(under))
                if c < (3 if size / K >= 20 else 4.5):
                    self.warn.append(f'weak contrast ({c:.1f}): {say}')
        if o['cut'] and wide > w:
            q = rows[0]
            while q and f.getlength(q + '...') > w:
                q = q[:-1]
            rows = [q + '...']
        e = max([round(s['w'] * k * K) for s in o.get('strokes', []) if s['text']] + [2 if o['sa'] > 0 else 0])
        pad = e * 2 + int(size * .3)
        W, H = int(max(wide, w)) + pad * 2, int(max(len(rows) * size, h)) + pad * 2
        m = Image.new('L', (W, H))
        d = ImageDraw.Draw(m)
        y = pad + {'Top': 0, 'Center': (max(len(rows) * size, h) - len(rows) * size) / 2, 'Bottom': max(len(rows) * size, h) - len(rows) * size}[o['ay']]
        for q in rows:
            x = pad + {'Left': 0, 'Center': (max(wide, w) - f.getlength(q)) / 2, 'Right': max(wide, w) - f.getlength(q)}[o['ax']]
            d.text((x, y), q, font=f, fill=255)
            y += size
        over = (max(wide, w) - w) * {'Left': 0, 'Center': .5, 'Right': 1}[o['ax']]
        low = (max(len(rows) * size, h) - h) * {'Top': 0, 'Center': .5, 'Bottom': 1}[o['ay']]
        at = (b[0] * K - pad - over, b[1] * K - pad - low)

        def fat(by):  # the letters, this much thicker
            out = Image.new('L', (W, H))
            dd = ImageDraw.Draw(out)
            yy = y - size * len(rows)
            for q in rows:
                xx = pad + {'Left': 0, 'Center': (max(wide, w) - f.getlength(q)) / 2, 'Right': max(wide, w) - f.getlength(q)}[o['ax']]
                dd.text((xx, yy), q, font=f, fill=255, stroke_width=by)
                yy += size
            return out
        edges = [(round(s['w'] * k * K), s['c'], s['a']) for s in o.get('strokes', []) if s['text']]
        if o['sa'] > 0:
            edges.append((2, o['sc'], o['sa']))
        for by, c, a in edges:
            q = Image.new('RGBA', (W, H), (*rgb(c), 255))
            q.putalpha(fat(by).point(lambda v: int(v * a)))
            self.paste(q, at, rot, mid, clip)
        if o['ta'] > 0:
            if o.get('grad'):
                q = Image.new('RGBA', (W, H))
                q.paste(self.colours(o, (max(1, round(whole[2] * K)), max(1, round(whole[3] * K))), rgb(o['tc']), 1), (round(whole[0] * K - at[0]), round(whole[1] * K - at[1])))
            else:
                q = Image.new('RGBA', (W, H), (*rgb(o['tc']), 255))
            q.putalpha(ImageChops.multiply(q.getchannel('A'), m.point(lambda v: int(v * o['ta']))))
            self.paste(q, at, rot, mid, clip)

    @staticmethod
    def contrast(a, b):
        def lum(c):
            return sum(q * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for q, v in zip((.2126, .7152, .0722), (x / 255 for x in c)))
        x, y = sorted((lum(a), lum(b)))
        return (y + .05) / (x + .05)

    def roblox(self):  # Roblox's own two buttons and the notch of the phone, so you see what is under them
        flat = self.w > self.h
        d = Image.new('RGBA', self.im.size)
        q = ImageDraw.Draw(d)
        x, y = (47, 0) if flat else (0, 47)
        self.busy = [(x + 12 + i * 52, y + 7, 44, 44) for i in range(2)]
        for a, b, w, h in self.busy:
            q.ellipse([v * K for v in (a, b, a + w, b + h)], fill=(18, 18, 21, 200))
            q.rounded_rectangle([v * K for v in (a + 14, b + 15, a + 30, b + 29)], 4 * K, outline=(255, 255, 255, 255), width=2 * K)
        notch = (0, self.h * .27, 32, self.h * .73) if flat else (self.w * .27, 0, self.w * .73, 32)
        q.rounded_rectangle([v * K for v in notch], 14 * K, fill=(0, 0, 0, 255))
        self.im.alpha_composite(d)

    def touch(self):
        for name, seen, b, trail in self.press:
            say = ' '.join(str(name).split())
            if b[0] < -1 or b[1] < -1 or b[0] + b[2] > self.w + 1 or b[1] + b[3] > self.h + 1:
                self.warn.append(f'off the screen: {say}')
            if not self.d['phone']:
                continue
            if min(b[2], b[3]) < 43.5 and b[2] < self.w * .9:
                self.warn.append(f'hard to hit ({b[2]:.0f} x {b[3]:.0f}): {say}')
            for x, y, w, h in self.busy:
                if b[0] < x + w and x < b[0] + b[2] and b[1] < y + h and y < b[1] + b[3] and b[2] < self.w * .9:
                    self.warn.append(f'under the Roblox buttons: {say}')
                    break


def main():
    global K
    out, names = sys.argv[1], sys.argv[2:]
    models, back, groups = Models(out + '/models.json'), os.environ.get('BACK'), {}
    for path in sorted(glob(out + '/*-*x*.json'), key=os.path.getmtime):
        name, size = os.path.basename(path)[:-5].rsplit('-', 1)
        if names and name not in names:
            continue
        K = 1 if int(size.split('x')[0]) > 1400 else 2
        s = Screen(path, models, back and f'{back}/world-{size}.png')
        im = s.im.convert('RGB').resize((s.w, s.h), Image.LANCZOS)
        im.save(f'{out}/{name}-{size}.png')
        groups.setdefault(size, []).append((name, im))
        for q in dict.fromkeys(s.warn):
            print(f'{name}-{size}: {q}')
    for size, l in groups.items():
        w, h = l[0][1].size
        k = min(1, 844 / w)
        w, h, cols = int(w * k), int(h * k), 2 if w > h else 6
        sheet = Image.new('RGB', (cols * (w + 8), math.ceil(len(l) / cols) * (h + 24)), (30, 26, 36))
        for i, (name, im) in enumerate(l):
            x, y = i % cols * (w + 8), i // cols * (h + 24)
            sheet.paste(im.resize((w, h), Image.LANCZOS), (x, y + 20))
            ImageDraw.Draw(sheet).text((x + 6, y + 2), name, font=font('G', 15), fill='white')
        sheet.save(f'{out}/sheet-{size}.png')


if __name__ == '__main__':
    main()
