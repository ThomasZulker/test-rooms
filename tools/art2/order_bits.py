"""Order (Iconoclast) dressing for rooms and props. CLAUDE PROPOSAL.

The Order's things are white, blank and lettered: no pictures, no symbols.
Everything here is built on the od_trim sheet (tools/art2/tex_order.py) and
can be dropped into a room of ANY theme: the helpers build with an Order kit
and merge the result into the room's kit under the material name "od_trim"
(scripts/art/art2.gd finds the Order folder from the "od_" prefix).

    from order_bits import banner, notice
    banner(k, top_centre=(x, y, z), normal=(1, 0, 0), w=1.6, h=4.5, seed=3)
    notice(k, centre=(x, y, z), normal=(0, 0, 1), w=0.9, h=1.2, seed=1)

banner  a hanging white cloth banner printed with a block of black lettering,
        on an iron rod held off the wall by two brackets. Static and baked:
        the cloth has a slight sag and a few soft folds.
normal  the direction the front faces (into the room). The banner hangs
        `off` metres in front of the wall point top_centre.
notice  a white glazed ceramic plaque of lettering, bolted to the wall with
        four square-headed iron bolts.

Also used by the Order props: od_kit(), disc(), sq_bolt(), merge().
"""
import json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Kit, Profile, v3, UP, unit

TEXT_COLS = 4          # lettering bands hold four 1 m columns
COL_U = 0.25           # each column is a quarter of U
TEXT_PAD = 16.0 / 256  # blank margin (metres of texture) at each side of a column


def od_kit():
    return Kit(theme="order", prefix="od")


def merge(dst, src):
    """Append everything built in kit `src` to kit `dst` keeping material names
    (so od_ materials survive inside a Crusader room)."""
    for sm, dm in ((src.main, dst.main), (src.decal, dst.decal)):
        a = sm.arrays()
        if a is None:
            continue
        for i, mat in enumerate(a["mats"]):
            F = a["F"][a["MID"] == i]
            used = np.unique(F)
            remap = np.full(len(a["P"]), -1, np.int64)
            remap[used] = np.arange(len(used))
            dm.add(a["P"][used], a["N"][used], a["UV"][used], a["COL"][used], [tuple(t) for t in remap[F]], mat)
    dst.lights.extend(src.lights)
    dst.fx.extend(src.fx)
    dst.colliders.extend(src.colliders)


def _frame(normal, up=UP):
    """(right, up, normal) for a surface facing `normal`. right x up = normal."""
    n = unit(v3(normal))
    u = v3(up)
    if abs(float(np.dot(n, u))) > 0.95:
        u = v3(0, 0, -1)
    u = unit(u - n * np.dot(u, n))
    r = unit(np.cross(u, n))
    return r, u, n


_META = {}


def _meta():
    if not _META:
        from kit import ROOT
        _META.update(json.load(open(os.path.join(ROOT, "assets", "art2", "order", "od_trim.json"))))
    return _META


def disc_rect(k, name):
    """(u0, v0, u1, v1) of a square picture in the "discs" band: seal, ember, boss, bolt."""
    u0, u1 = _meta()["discs"][name]
    v0, v1 = k.band_v("discs")
    if name == "bolt":                       # 64 px picture in the top-left of its cell
        v1 = v0 + (v1 - v0) * (64.0 / 192.0)
    return u0, v0, u1, v1


def disc(k, centre, normal, r, name, n=12, up=UP, col=None, dome=0.0, rings=1, spin=0.0, flat=False,
         jitter=0.0, seed=0, target=None, scale_uv=0.985):
    """A round (n-gon) face carrying one of the square pictures; the picture's
    top points along `up`. dome > 0 bulges the middle out along the normal over
    `rings` rings; flat=True gives every triangle its own normal (poured-glass
    facets); jitter moves the inner vertices a little so the facets are uneven."""
    rt, upv, nn = _frame(normal, up)
    c = v3(centre)
    rng = np.random.default_rng(seed)
    u0, v0, u1, v1 = disc_rect(k, name)
    uc, vc, du, dv = (u0 + u1) / 2, (v0 + v1) / 2, (u1 - u0) / 2, (v1 - v0) / 2
    P, UV = [c + nn * dome], [(uc, vc)]
    for j in range(1, rings + 1):
        f = j / rings
        for i in range(n):
            a = 2 * math.pi * i / n + spin + (math.pi / n if (rings > 1 and j % 2 == 0) else 0.0)
            ff = f
            h = dome * (1.0 - f * f)
            if j < rings and jitter:
                ff = f * (1.0 + float(rng.uniform(-jitter, jitter)))
                a += float(rng.uniform(-jitter, jitter)) * 0.6
                h *= 1.0 + float(rng.uniform(-jitter, jitter)) * 2.0
            x, y = math.cos(a) * ff, math.sin(a) * ff
            P.append(c + (rt * x + upv * y) * r + nn * h)
            UV.append((uc + x * du * scale_uv, vc - y * dv * scale_uv))
    F = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for j in range(1, rings):
        a0, b0 = 1 + (j - 1) * n, 1 + j * n
        for i in range(n):
            i1 = (i + 1) % n
            if j % 2 == 1:      # the outer ring is turned half a step
                F += [(a0 + i, b0 + i, a0 + i1), (a0 + i1, b0 + i, b0 + i1)]
            else:
                F += [(a0 + i, b0 + i1, a0 + i1), (b0 + i, b0 + i1, a0 + i)]
    P, UV = np.array(P), np.array(UV)
    if flat:
        idx = np.array(F).reshape(-1)
        P, UV = P[idx], UV[idx]
        F = [(3 * t, 3 * t + 1, 3 * t + 2) for t in range(len(idx) // 3)]
    k.emit(P, UV, F, "trim", col=col, face_to=c + nn * 10.0, target=target)


def sq_bolt(k, pos, normal, size=0.08, h=0.035, ang=0.0, up=UP, col=None):
    """A square-headed iron bolt standing on a surface (10 triangles)."""
    rt, upv, nn = _frame(normal, up)
    ca, sa = math.cos(ang), math.sin(ang)
    ax, ay = rt * ca + upv * sa, upv * ca - rt * sa
    c = v3(pos)
    s = size / 2.0
    base = [c + ax * sx * s + ay * sy * s for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    top = [p + nn * h - (p - c) * 0.12 for p in base]
    u0, v0, u1, v1 = disc_rect(k, "bolt")
    k.emit(top, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], [(0, 1, 2, 3)], "trim", col=col, face_to=c + nn * 10.0)
    for i in range(4):
        j = (i + 1) % 4
        k.quad(base[i], base[j], top[j], top[i], {"band": "iron_edge", "us": 0.5}, col=col, face_to=(base[i] + base[j]) / 2 + ((base[i] + base[j]) / 2 - c) * 5.0)


# ---------------------------------------------------------------------------- lettering
def _text_strip(k, p_tl, right, down, w, hgt, band, col_index, col=None, face_to=None, grid=None):
    """One strip of a lettering band, w wide and hgt tall, top-left at p_tl,
    showing text column col_index (0..3). The strip is as wide as one column of
    texture (1 m of texture is squeezed or stretched to w)."""
    u0 = COL_U * (col_index % TEXT_COLS)
    va, vb = k.band_v(band)
    if grid is None:
        P = [p_tl + down * hgt, p_tl + down * hgt + right * w, p_tl + right * w, p_tl]
        k.emit(P, [(u0, vb), (u0 + COL_U, vb), (u0 + COL_U, va), (u0, va)], [(0, 1, 2, 3)], "trim", col=col, face_to=face_to)
        return
    grid(u0, u0 + COL_U, va, vb)


def notice(k, centre, normal, w=0.9, h=1.2, seed=0, up=UP, heading=True, fine=None, depth=0.035, bolts=True):
    """White ceramic plaque of lettering bolted to a wall. `centre` is on the wall
    surface; the plaque stands `depth` proud. w x h in metres (any size from
    about 0.4 m: the lettering scales with the width, 1 m wide is true size)."""
    kk = od_kit()
    rt, upv, n = _frame(normal, up)
    c = v3(centre)
    rng = np.random.default_rng(1000 + seed)
    front = c + n * depth
    bev = min(0.012, depth * 0.4)
    # slab: glazed front, bevelled edge showing the black iron backing plate
    hw, hh = w / 2.0, h / 2.0
    def pt(x, y, z=0.0):
        return c + rt * x + upv * y + n * z
    look = front + n * 10.0
    # iron backing plate (a knife-thin black margin all round)
    m = 0.025
    kk.quad(pt(-hw - m, -hh - m, 0.008), pt(hw + m, -hh - m, 0.008), pt(hw + m, hh + m, 0.008), pt(-hw - m, hh + m, 0.008), {"band": "iron"}, face_to=look)
    edges = [((-hw, -hh), (hw, -hh)), ((hw, -hh), (hw, hh)), ((hw, hh), (-hw, hh)), ((-hw, hh), (-hw, -hh))]
    for (ax, ay), (bx, by) in edges:
        ox, oy = np.sign(ax + bx), np.sign(ay + by)          # outward of this edge
        ia = (ax - np.sign(ax) * bev, ay - np.sign(ay) * bev)
        ib = (bx - np.sign(bx) * bev, by - np.sign(by) * bev)
        mid = pt((ax + bx) / 2, (ay + by) / 2, depth / 2)
        kk.quad(pt(ax, ay, 0.008), pt(bx, by, 0.008), pt(bx, by, depth - bev), pt(ax, ay, depth - bev), {"band": "glaze", "us": 0.5}, face_to=mid + (rt * ox + upv * oy) * 5.0)
        kk.quad(pt(ax, ay, depth - bev), pt(bx, by, depth - bev), pt(ib[0], ib[1], depth), pt(ia[0], ia[1], depth), {"band": "glaze", "us": 0.5}, face_to=mid + (rt * ox + upv * oy) * 3.0 + n * 5.0)
    # face: stacked strips of lettering between blank glaze margins
    fw, fh = w - 2 * bev, h - 2 * bev
    s = min(max((fw - 0.10) / 1.0, 0.35), 1.6)               # lettering scale: one column across the plaque
    tw = 1.0 * s
    mx = (fw - tw) / 2.0
    rows = []                                                # (band, height)
    avail = fh - 0.10
    if heading and avail > 0.25 * s + 0.375 * s:
        rows.append(("text_big", 0.25 * s))
        avail -= 0.25 * s
    use_fine = (seed % 2 == 1) if fine is None else fine
    while avail >= 0.375 * s - 1e-6:
        band = "text_fine" if (use_fine and len(rows) >= 2 and len(rows) % 3 == 2) else "text"
        rows.append((band, 0.375 * s))
        avail -= 0.375 * s
    if avail >= 0.125 * s and rows:
        rows.append(("text1", 0.125 * s))
        avail -= 0.125 * s
    used = sum(r[1] for r in rows)
    top = (fh - used) / 2.0
    x0, y0 = -fw / 2.0, fh / 2.0
    def face(xa, ya, xb, yb, spec, uv=None):
        P = [pt(xa, yb, depth), pt(xb, yb, depth), pt(xb, ya, depth), pt(xa, ya, depth)]
        if uv is None:
            kk.quad(P[0], P[1], P[2], P[3], spec, face_to=look)
        else:
            kk.emit(P, uv, [(0, 1, 2, 3)], "trim", face_to=look)
    face(x0, y0, x0 + fw, y0 - top, {"band": "glaze", "us": 0.5})                         # top margin
    face(x0, y0 - top - used, x0 + fw, y0 - fh, {"band": "glaze", "us": 0.5})             # bottom margin
    if mx > 1e-4:
        face(x0, y0 - top, x0 + mx, y0 - top - used, {"band": "glaze", "us": 0.5})
        face(x0 + mx + tw, y0 - top, x0 + fw, y0 - top - used, {"band": "glaze", "us": 0.5})
    y = y0 - top
    for i, (band, hgt) in enumerate(rows):
        ci = int(rng.integers(TEXT_COLS))
        u0 = COL_U * ci
        va, vb = kk.band_v(band)
        face(x0 + mx, y, x0 + mx + tw, y - hgt, None, uv=[(u0, vb), (u0 + COL_U, vb), (u0 + COL_U, va), (u0, va)])
        y -= hgt
    if bolts:
        bs = min(0.05, w * 0.07)
        for sx in (-1, 1):
            for sy in (-1, 1):
                sq_bolt(kk, pt(sx * (hw - bs * 0.95), sy * (hh - bs * 0.95), depth), n, bs, 0.016, ang=float(rng.uniform(-0.3, 0.3)), up=upv)
    merge(k, kk)
    return kk.main.tri_count()


def banner(k, top_centre, normal, w=1.6, h=4.5, seed=0, off=0.16, up=UP, lines=None, cols=6, rows=14):
    """Hanging white cloth banner with a block of black lettering, on an iron
    rod. top_centre: the point on the wall behind the middle of the rod.
    The cloth hangs `off` in front of the wall, sags a little between its rings
    and falls in soft folds that deepen toward the bottom; the bottom hem is
    weighted with an iron bar. Baked and static.
    lines: number of 4-line lettering strips (default fills about 55% of the cloth)."""
    kk = od_kit()
    rt, upv, n = _frame(normal, up)
    c = v3(top_centre)
    rng = np.random.default_rng(2000 + seed)
    ph = [float(rng.uniform(0, 2 * math.pi)) for _ in range(3)]
    amp = 0.035 + 0.02 * float(rng.random())
    twist = float(rng.uniform(-0.03, 0.03))
    rod_y = -0.06
    hw = w / 2.0

    def cloth(fx, fy):
        """fx 0..1 across, fy 0..1 down -> point."""
        x = (fx - 0.5) * w
        grow = 0.35 + 0.65 * fy                                # folds open toward the free end
        z = amp * grow * (math.sin(fx * 2 * math.pi * 1.5 + ph[0]) * 0.6 + math.sin(fx * 2 * math.pi * 2.5 + ph[1] + fy * 1.3) * 0.4)
        z += twist * (fx - 0.5) * 2 * fy * 3.0                 # the whole cloth hangs slightly askew
        z += 0.05 * fy * fy                                    # and swings a little off the wall at the bottom
        sag = 0.035 * math.sin(fx * math.pi * 4) ** 2 * max(0.0, 1.0 - fy * 8.0)   # scallops between the four rings
        x *= 1.0 - 0.035 * fy                                  # folds take up width
        return c + rt * x + upv * (rod_y - 0.03 - fy * h - sag) + n * (off + z)

    # layout down the cloth (metres): hem, blank, lettering strips, blank, hem
    s = min(max((w - 0.30) / 1.0, 0.5), 1.5)                   # lettering scale
    tw = 1.0 * s
    strip = 0.375 * s
    if lines is None:
        lines = max(1, int((h * 0.55) / strip))
    lines = max(0, min(lines, int((h - 0.5) / strip)))
    text_h = lines * strip
    top_blank = max(0.18, (h - text_h) * 0.32)
    segs = [("cloth_hem", 0.10)]
    segs.append(("cloth", top_blank - 0.10))
    for i in range(lines):
        segs.append(("cloth_text", strip))
    segs.append(("cloth", h - 0.10 - top_blank - text_h - 0.10))
    segs.append(("cloth_hem", 0.10))
    mxf = max((w - tw) / 2.0, 0.0) / w                         # margin as a fraction of the width
    xs = sorted(set([0.0, 1.0, mxf, 1.0 - mxf] + [i / cols for i in range(cols + 1)]))
    xs = [x for i, x in enumerate(xs) if i == 0 or x - xs[i - 1] > 1e-4]
    look = c + n * 50.0
    yacc = 0.0
    for band, hgt in segs:
        if hgt <= 1e-4:
            continue
        nr = max(1, int(round(hgt / (h / rows))))
        ys = [yacc + hgt * j / nr for j in range(nr + 1)]
        va, vb = kk.band_v(band)
        ci = int(rng.integers(TEXT_COLS))
        P, UV = [], []
        for y in ys:
            fy = y / h
            for fx in xs:
                P.append(cloth(fx, fy))
                fv = (y - yacc) / hgt
                if band == "cloth_text":
                    # the lettering column sits between the margins; outside it the cloth is blank:
                    # squeeze the column's own blank edge (TEXT_PAD) over the margin
                    if fx < mxf:
                        uu = COL_U * ci + (fx / max(mxf, 1e-6)) * (TEXT_PAD * 0.5) / 4.0
                    elif fx > 1.0 - mxf:
                        uu = COL_U * ci + COL_U - ((1.0 - fx) / max(mxf, 1e-6)) * (TEXT_PAD * 0.5) / 4.0
                    else:
                        t = (fx - mxf) / max(1.0 - 2 * mxf, 1e-6)
                        uu = COL_U * ci + (TEXT_PAD * 0.5 + t * (1.0 - TEXT_PAD)) / 4.0
                    UV.append((uu, va + (vb - va) * fv))
                elif band == "cloth":
                    # plain weave tiles: V repeats down the cloth
                    UV.append((fx * w / kk.u_m, va + (vb - va) * 0.0 + (y - yacc) / 0.25 * (vb - va)))
                else:
                    UV.append((fx * w / kk.u_m, va + (vb - va) * fv))
        C = len(xs)
        if band == "cloth":
            # a wrap_v band can only repeat through real geometry rows: split rows at each 0.25 m repeat
            P, UV, F = [], [], []
            y = 0.0
            while y < hgt - 1e-6:
                y1 = min(hgt, y + 0.25)
                sub = max(1, int(round((y1 - y) / (h / rows))))
                for j in range(sub):
                    ya, yb = y + (y1 - y) * j / sub, y + (y1 - y) * (j + 1) / sub
                    base = len(P)
                    for yy in (ya, yb):
                        for fx in xs:
                            P.append(cloth(fx, (yacc + yy) / h))
                            UV.append((fx * w / kk.u_m, va + (vb - va) * ((yy - y) / 0.25)))
                    F += [(base + i, base + i + 1, base + C + i + 1, base + C + i) for i in range(C - 1)]
                y = y1
            kk.emit(P, UV, F, "trim", face_to=look)
        else:
            F = [(r * C + i, r * C + i + 1, (r + 1) * C + i + 1, (r + 1) * C + i) for r in range(len(ys) - 1) for i in range(C - 1)]
            kk.emit(P, UV, F, "trim", face_to=look)
        yacc += hgt
    # back of the cloth (seen from the side when it hangs off a wall): two plain quads' worth
    nb = 6
    Pb, UVb = [], []
    va, vb = kk.band_v("cloth")
    for j in range(nb + 1):
        for fx in (0.0, 0.5, 1.0):
            p = cloth(fx, j / nb) - n * 0.006
            Pb.append(p)
            UVb.append((fx * w / kk.u_m, va + (vb - va) * (j % 2)))
    Fb = [(r * 3 + i, r * 3 + i + 1, (r + 1) * 3 + i + 1, (r + 1) * 3 + i) for r in range(nb) for i in range(2)]
    kk.emit(Pb, UVb, Fb, "trim", col=(0.72, 0.72, 0.74, 1.0), face_to=c - n * 50.0 + upv * (-h / 2))
    # iron rod on two wall brackets, four rings
    rod_c = c + upv * rod_y + n * off
    kk.pipe([rod_c - rt * (hw + 0.14), rod_c + rt * (hw + 0.14)], r=0.022, band="iron", n=6, caps="iron_edge")
    for sx in (-1, 1):
        e = rod_c + rt * sx * (hw + 0.14)
        kk.box(e + rt * sx * 0.015, (0.03, 0.075, 0.075), "iron", basis=np.stack([rt, upv, n], 1), bevel=0.008, edge="iron_edge")   # finial: a plain cube
        b = c + rt * sx * (hw + 0.05) + upv * rod_y
        kk.box(b + n * (off / 2), (0.04, 0.05, off), "iron", basis=np.stack([rt, upv, n], 1), bevel=0.006, edge="iron_edge")
        kk.box(b + n * 0.008, (0.11, 0.16, 0.016), "iron_dark", basis=np.stack([rt, upv, n], 1))
        sq_bolt(kk, b + n * 0.016 + upv * 0.05, n, 0.028, 0.012, up=upv)
        sq_bolt(kk, b + n * 0.016 - upv * 0.05, n, 0.028, 0.012, up=upv)
    for i in range(4):                                          # rings: short loops of cord over the rod
        fx = (i + 0.5) / 4.0 if False else i / 4.0 + 0.125
        x = (fx - 0.5) * w
        pr = rod_c + rt * x
        ring = Profile.circle(0.007, 4, {"band": "rope"})
        loop = [pr + upv * (0.03 * math.cos(a)) + n * (0.03 * math.sin(a)) - upv * 0.012 for a in np.linspace(0, 2 * math.pi, 7)[:-1]]
        kk.sweep(np.array(loop), ring, B=rt, closed=True, us=4.0)
    # weight bar in the bottom hem
    b0, b1 = cloth(0.0, 1.0), cloth(1.0, 1.0)
    d = unit(b1 - b0)
    kk.pipe([b0 - d * 0.05 - upv * 0.02, b1 + d * 0.05 - upv * 0.02], r=0.016, band="iron", n=5, caps="iron_edge")
    merge(k, kk)
    return kk.main.tri_count()
