"""Modelling kit for the v2 art (pure numpy; Blender is only used by bake.py).

Everything is built in GODOT space: metres, +Y up, -Z forward. Geometry is
made from swept profiles, lathes, arches and flat strips whose UVs land on
trim-sheet bands (see painter.TrimSheet / cr_trim.json) or on tiling
materials, so a few textures give dense detail without unique unwraps.

A Kit holds two meshes: "main" (opaque, baked) and "decal" (alpha quads that
float 4 mm off a surface; baked too, but invisible to bake shadows).
Each vertex has position, normal, uv, colour (rgb tint, a = emission gain).
Faces are grouped per material name; Godot maps names to shader materials
(scripts/art/art2.gd).
"""
import json, math, os
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
UP = np.array([0.0, 1.0, 0.0])
THEMES = {"cr": "crusader", "hn": "hunter", "od": "order", "bio": "creature"}     # material prefix -> texture folder


def v3(*a):
    return np.array(a[0] if len(a) == 1 else a, dtype=np.float64)


def unit(v):
    v = np.asarray(v, np.float64)
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-12)


def arch_pts(span, rise, n=10, pointed=True):
    """Points (x, y) of a two-centred arch from the left springing (-span/2, 0)
    over the apex (0, rise) to the right springing. rise == span/2 is a round
    arch. Same formula the layout side uses:
        c = (rise^2 - (span/2)^2) / span, R = span/2 + c,
        y(x) = sqrt(R^2 - (|x| + c)^2)
    """
    hw = span / 2.0
    c = max((rise * rise - hw * hw) / span, 0.0)
    R = hw + c
    a0 = 0.0
    a1 = math.acos(c / R)          # angle at the apex, measured at the arc centre
    left = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        left.append((c - R * math.cos(a), R * math.sin(a)))   # centre at (+c, 0), sweeping up from (-hw, 0)
    right = [(-x, y) for x, y in reversed(left[:-1])]
    return left + right


class Profile:
    """Cross-section for sweep(): nodes (x, y) in the section plane (x along the
    binormal, y along the frame normal), one spec per segment and a smooth flag
    per interior node. Spec: {"band": name} (trim sheet band, V across the
    segment) or {"mat": name, "vs": v metres->uv scale}; optional "v": (f0, f1)
    to use part of a band, "col": (r, g, b, a)."""

    def __init__(self, nodes, segs, smooth=None, closed=False):
        self.nodes = [tuple(map(float, n)) for n in nodes]
        nseg = len(self.nodes) if closed else len(self.nodes) - 1
        self.segs = [segs] * nseg if isinstance(segs, dict) else list(segs)
        assert len(self.segs) == nseg, (len(self.segs), nseg)
        self.closed = closed
        nint = len(self.nodes) if closed else max(len(self.nodes) - 2, 0)
        self.smooth = [bool(smooth)] * nint if isinstance(smooth, (bool, type(None))) else list(smooth)

    @staticmethod
    def circle(r, n=8, spec=None):
        nodes = [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]
        return Profile(nodes, spec or {"band": "pipe_iron"}, smooth=True, closed=True)


class Mesh:
    def __init__(self):
        self.P, self.N, self.UV, self.COL = [], [], [], []
        self.F = {}          # material -> list of (a, b, c)
        self.n = 0

    def add(self, P, N, UV, COL, faces, mat):
        P = np.asarray(P, np.float64).reshape(-1, 3)
        base = self.n
        self.P.append(P)
        self.N.append(np.asarray(N, np.float64).reshape(-1, 3))
        self.UV.append(np.asarray(UV, np.float64).reshape(-1, 2))
        self.COL.append(np.asarray(COL, np.float64).reshape(-1, 4))
        self.n += len(P)
        self.F.setdefault(mat, []).extend([(a + base, b + base, c + base) for a, b, c in faces])

    def arrays(self):
        if not self.P:
            return None
        mats = [m for m in self.F if self.F[m]]
        idx = np.concatenate([np.asarray(self.F[m], np.int64) for m in mats])
        mid = np.concatenate([np.full(len(self.F[m]), i, np.int32) for i, m in enumerate(mats)])
        return dict(P=np.concatenate(self.P), N=unit(np.concatenate(self.N)), UV=np.concatenate(self.UV),
                    COL=np.concatenate(self.COL), F=idx, MID=mid, mats=mats)

    def tri_count(self):
        return sum(len(f) for f in self.F.values())


class Kit:
    def __init__(self, theme="crusader", prefix="cr"):
        self.theme, self.prefix = theme, prefix
        meta = json.load(open(os.path.join(ROOT, "assets", "art2", theme, prefix + "_trim.json")))
        self.bands = meta["bands"]
        self.u_m = meta["u_metres"]
        self.trim = prefix + "_trim"
        self.suffix = ""     # "@bus" while circuit(True): lamps that belong to the room's switched circuit
        self.main, self.decal = Mesh(), Mesh()
        self.lights = []     # dicts for bake.py: kind, pos, color, energy, size, dir, spot
        self.fx = []         # anchors passed through to Godot (json): kind, pos, dir, params
        self.colliders = []  # extra collision boxes for chunky art: (centre, size)
        self.tint = (1.0, 1.0, 1.0, 1.0)

    # ------------------------------------------------------------------ low level
    def m(self, name):
        """Material name: 'enamel' -> 'cr_enamel'; names with ':' or '_' prefix pass through."""
        if name == "trim":
            return self.trim + self.suffix
        if "@" in name:
            return name
        if name.startswith("decal"):
            return name
        if name.startswith(("glow", "glass", "fx") + tuple(p + "_" for p in THEMES)):
            return name + self.suffix            # already a full name (another theme's material: {"mat": "od_whitewash"})
        return self.prefix + "_" + name + self.suffix

    def sheet(self, name, prefix=None, alias=None):
        """Add another trim sheet next to the theme's own.
        A room's own sheet: k.sheet("nave") loads assets/art2/<theme>/<prefix>_nave.json
        + _albedo/_normal/_mask.png (a painter.TrimSheet, 1024 px wide, made by the
        room's tools/art2/tex_nave.py with roomtex.save_sheet). Its bands are then used
        like any band under the name "nave:<band>" ({"band": "nave:shroud"}).
        Another faction's sheet: k.sheet("trim", prefix="od", alias="od") gives the
        Order's bands as "od:ceramic", "od:text"... (their crates in a Crusader hold).
        Each sheet in use is one more material, so one more draw call."""
        prefix = prefix or self.prefix
        meta = json.load(open(os.path.join(ROOT, "assets", "art2", THEMES[prefix], "%s_%s.json" % (prefix, name))))
        assert abs(meta["u_metres"] - self.u_m) < 1e-6, "sheets must be as wide as the theme's trim sheet"
        for b, d in meta["bands"].items():
            self.bands["%s:%s" % (alias or name, b)] = dict(d, sheet="%s_%s" % (prefix, name))

    def _band_mat(self, band):
        return self.bands[band].get("sheet", "trim")

    def circuit(self, on=True):
        """Lamps on the room's switched circuit (a nave's main bus, say). Geometry
        emitted between circuit(True) and circuit(False) gets "@bus" materials: its
        glow and its texture's lamp texels follow the circuit's level in the game
        (Art2.set_zone), dark when the circuit is dead. Use it for lamp glass and
        lit fittings only: every "@bus" material is one more draw call. Lights added
        in between are tagged layer="bus": bake them as the "bus" layer (bake.py)."""
        self.suffix = "@bus" if on else ""

    def _col(self, col):
        c = self.tint if col is None else col
        return tuple(c) + (1.0,) * (4 - len(c))

    def emit(self, P, UV, faces, mat, N=None, col=None, target=None, face_to=None, face_away=None):
        """Add vertices + triangles/quads. Without N, normals are averaged from
        the faces (shared vertices shade smooth). face_to / face_away: a point
        the surface should face / face away from (flips the winding if needed)."""
        P = np.asarray(P, np.float64).reshape(-1, 3)
        tris = []
        for f in faces:
            if len(f) == 3:
                tris.append(tuple(f))
            else:
                tris.append((f[0], f[1], f[2]))
                tris.append((f[0], f[2], f[3]))
        T = np.asarray(tris, np.int64)
        fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        keep = np.linalg.norm(fn, axis=1) > 1e-10
        T, fn = T[keep], fn[keep]
        if len(T) == 0:
            return
        flip = False
        if N is not None:
            N = np.asarray(N, np.float64).reshape(-1, 3)
            flip = float(np.sum(fn * N[T[:, 0]])) < 0.0
        elif face_to is not None or face_away is not None:
            ref = v3(face_to if face_to is not None else face_away)
            cen = (P[T[:, 0]] + P[T[:, 1]] + P[T[:, 2]]) / 3.0
            s = float(np.sum(fn * (ref - cen)))
            flip = (s < 0.0) if face_to is not None else (s > 0.0)
        if flip:
            T = T[:, [0, 2, 1]]
            fn = -fn
        if N is None:
            N = np.zeros_like(P)
            for k in range(3):
                np.add.at(N, T[:, k], fn)
            bad = np.linalg.norm(N, axis=1) < 1e-12
            N[bad] = (0, 1, 0)
        c = np.tile(np.asarray(self._col(col), np.float64), (len(P), 1)) if col is None or np.ndim(col) == 1 else np.asarray(col)
        (target or self.main).add(P, unit(N), UV, c, [tuple(t) for t in T], self.m(mat))

    def band_v(self, name, f0=0.0, f1=1.0):
        b = self.bands[name]
        return b["v0"] + (b["v1"] - b["v0"]) * f0, b["v0"] + (b["v1"] - b["v0"]) * f1

    # ------------------------------------------------------------------ flat pieces
    def quad(self, p0, p1, p2, p3, spec, u0=0.0, col=None, target=None, face_to=None, uv=None):
        """Quad p0 -> p1 (along U), p1 -> p2 (across), p3 above p0. spec is a band
        name or {"band"...} / {"mat": name, "vs": scale}."""
        spec = {"band": spec} if isinstance(spec, str) else spec
        P = np.array([p0, p1, p2, p3], np.float64)
        L = np.linalg.norm(P[1] - P[0])
        Hh = np.linalg.norm(P[3] - P[0])
        if uv is not None:
            UV = uv
            mat = spec.get("mat", "trim")
        elif "band" in spec:
            va, vb = self.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
            us = spec.get("us", 1.0) / self.u_m
            UV = [(u0, vb), (u0 + L * us, vb), (u0 + L * us, va), (u0, va)]
            mat = self._band_mat(spec["band"])
        else:
            s = spec.get("vs", 0.5)
            o = spec.get("o", (0.0, 0.0))
            UV = [(u0 * 1.0 + o[0], o[1]), (u0 + L * s + o[0], o[1]), (u0 + L * s + o[0], o[1] - Hh * s), (u0 + o[0], o[1] - Hh * s)]
            mat = spec["mat"]
        self.emit(P, UV, [(0, 1, 2, 3)], mat, col=col if col is not None else spec.get("col"), target=target, face_to=face_to)

    def wall(self, a, b, y0, stack, inward, u0=0.0, lip="steel_dark", cap=True):
        """A wall elevation from a to b (plan points (x, z) or 3D), starting at
        height y0, built as a stack of horizontal courses. stack: list of
        (spec, height, depth): depth is how far the course stands off the wall
        plane toward `inward` (the room side). Lips between courses of different
        depth are closed with the `lip` band, so every course edge has a real
        shadow line. Returns the top height."""
        a = v3(a[0], 0.0, a[-1])
        b = v3(b[0], 0.0, b[-1])
        d = unit(b - a)
        n = unit(np.cross(UP, d))
        if np.dot(n, v3(inward[0], 0.0, inward[-1]) - (a + b) / 2.0) < 0:
            n = -n
        y = y0
        prev_depth = None
        room = (a + b) / 2.0 + n * 5.0
        for spec, h, depth in stack:
            o = n * depth
            p0, p1 = a + o + UP * y, b + o + UP * y
            p2, p3 = b + o + UP * (y + h), a + o + UP * (y + h)
            self.quad(p0, p1, p2, p3, spec, u0=u0, face_to=room + UP * (y + h / 2))
            if prev_depth is not None and abs(prev_depth - depth) > 1e-4:
                q0, q1 = a + n * prev_depth + UP * y, b + n * prev_depth + UP * y
                mid = (p0 + p1 + q0 + q1) / 4.0
                # a course that stands further out than the one below shows its underside; one set back shows the ledge top
                self.quad(p0, p1, q1, q0, {"band": lip}, u0=u0, face_to=mid + UP * (-1.0 if depth > prev_depth else 1.0))
            prev_depth = depth
            y += h
        if cap and prev_depth:
            p0, p1 = a + n * prev_depth + UP * y, b + n * prev_depth + UP * y
            self.quad(p0, p1, b + UP * y, a + UP * y, {"band": lip}, u0=u0, face_to=(p0 + p1) / 2 + UP)
        return y

    def plane(self, corners, mat, scale=0.5, col=None, face_to=None, uv_axes=None, target=None):
        """Flat polygon (convex, >= 3 corners) with world-projected tiling UVs."""
        P = np.asarray(corners, np.float64)
        n = unit(np.cross(P[1] - P[0], P[2] - P[0]))
        UV = self.tile_uv(P, n, scale, uv_axes)
        faces = [(0, i, i + 1) for i in range(1, len(P) - 1)]
        self.emit(P, UV, faces, mat, col=col, face_to=face_to, target=target)

    @staticmethod
    def tile_uv(P, n, scale=0.5, axes=None):
        P = np.asarray(P, np.float64)
        if axes is not None:
            return np.stack([P @ v3(axes[0]) * scale, P @ v3(axes[1]) * scale], -1)
        ax = int(np.argmax(np.abs(n)))
        if ax == 1:
            return np.stack([P[:, 0] * scale, P[:, 2] * scale], -1)
        if ax == 0:
            return np.stack([-np.sign(n[0]) * P[:, 2] * scale, -P[:, 1] * scale], -1)
        return np.stack([np.sign(n[2]) * P[:, 0] * scale, -P[:, 1] * scale], -1)

    def box(self, c, s, spec="steel", skip=(), col=None, basis=None, bevel=0.0, edge="steel_bare"):
        """Box with per-face band or tiling material. spec: one spec or a dict
        face -> spec for '+x','-x','+y','-y','+z','-z'. bevel > 0 chamfers the
        edges (chamfer faces take the `edge` band: worn bright corners)."""
        c = v3(c)
        hx, hy, hz = s[0] / 2.0, s[1] / 2.0, s[2] / 2.0
        Bm = np.eye(3) if basis is None else np.asarray(basis, np.float64)
        faces = {
            "+x": ((1, 0, 0), [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)]),
            "-x": ((-1, 0, 0), [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)]),
            "+z": ((0, 0, 1), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
            "-z": ((0, 0, -1), [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)]),
            "+y": ((0, 1, 0), [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)]),
            "-y": ((0, -1, 0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
        }
        for k, (nrm, q) in faces.items():
            if k in skip:
                continue
            sp = spec[k] if isinstance(spec, dict) and k in spec else (spec.get("*", "steel") if isinstance(spec, dict) and "band" not in spec and "mat" not in spec else spec)
            nrm = np.array(nrm, np.float64)
            q = np.array(q, np.float64)
            if bevel > 0:
                cen = q.mean(0)
                ax = int(np.argmax(np.abs(nrm)))
                inner = q.copy()
                for i in range(4):
                    dlt = q[i] - cen
                    for j in range(3):
                        if j != ax:
                            inner[i, j] -= np.sign(dlt[j]) * min(bevel, abs(dlt[j]) * 0.45)
                outer = q - nrm * min(bevel, s[ax] * 0.45)
                wq = [c + Bm @ p for p in inner]
                self._face(wq, sp, col, c + Bm @ (nrm * 100.0))
                for i in range(4):
                    j = (i + 1) % 4
                    ch = [c + Bm @ outer[i], c + Bm @ outer[j], c + Bm @ inner[j], c + Bm @ inner[i]]
                    self.quad(ch[0], ch[1], ch[2], ch[3], {"band": edge}, col=col, face_to=np.mean(ch, 0) + Bm @ nrm + (np.mean(ch, 0) - c) * 0.5)
            else:
                self._face([c + Bm @ p for p in q], sp, col, c + Bm @ (nrm * 100.0))

    def _face(self, wq, sp, col, face_to):
        sp = {"band": sp} if isinstance(sp, str) and sp in self.bands else ({"mat": sp} if isinstance(sp, str) else sp)
        if "band" in sp:
            self.quad(wq[0], wq[1], wq[2], wq[3], sp, col=col, face_to=face_to)
        else:
            self.plane(wq, sp["mat"], sp.get("vs", 0.5), col=col if col is not None else sp.get("col"), face_to=face_to)

    # ------------------------------------------------------------------ sweeps
    def sweep(self, path, prof, B=None, closed=False, u0=0.0, col=None, N0=None, flip=False, target=None, caps=None, us=1.0, toward=None):
        """Sweep a Profile along a polyline with mitred joints.
        B: constant binormal for planar paths (profile x runs along B, profile y
        along N = B x T). Without B the frame is parallel-transported from N0.
        toward: a point the profile's +y should grow toward (e.g. the room
        centre for a rib standing proud of a vault); picks the sign of B.
        Returns the path length."""
        path = np.asarray(path, np.float64)
        n = len(path)
        nseg = n if closed else n - 1
        T = unit(np.roll(path, -1, 0)[:nseg] - path[:nseg])
        if B is not None:
            Bv = np.tile(unit(v3(B)), (nseg, 1))
            Nv = unit(np.cross(Bv, T))
            if toward is not None:
                mid = nseg // 2
                pm = (path[mid] + path[(mid + 1) % n]) / 2.0
                if np.dot(Nv[mid], v3(toward) - pm) < 0:
                    Bv, Nv = -Bv, -Nv
        else:
            N_ = unit(v3(N0) if N0 is not None else (UP if abs(T[0][1]) < 0.9 else v3(1, 0, 0)))
            N_ = unit(N_ - T[0] * np.dot(N_, T[0]))
            Nv = [N_]
            for i in range(1, nseg):
                axis = np.cross(T[i - 1], T[i])
                s = np.linalg.norm(axis)
                if s > 1e-9:
                    ang = math.atan2(s, np.dot(T[i - 1], T[i]))
                    k = axis / s
                    N_ = N_ * math.cos(ang) + np.cross(k, N_) * math.sin(ang) + k * np.dot(k, N_) * (1 - math.cos(ang))
                Nv.append(unit(N_))
            Nv = np.array(Nv)
            Bv = unit(np.cross(T, Nv))
        seglen = np.linalg.norm(np.roll(path, -1, 0)[:nseg] - path[:nseg], axis=1)
        cum = np.concatenate([[0.0], np.cumsum(seglen)])
        nodes = np.array(prof.nodes)
        nn = len(nodes)
        npseg = len(prof.segs)
        # 2D segment normals (left of travel a -> b), flipped on request
        seg_d = np.array([nodes[(k + 1) % nn] - nodes[k] for k in range(npseg)])
        seg_n = unit(np.stack([-seg_d[:, 1], seg_d[:, 0]], -1)) * (-1.0 if flip else 1.0)
        rings = n + (1 if closed else 0)

        def ring_frame(j):
            i_prev = (j - 1) % nseg if (closed or j > 0) else 0
            i_next = j % nseg if (closed or j < n - 1) else nseg - 1
            if not closed and j == 0:
                i_prev = 0
            if not closed and j == n - 1:
                i_next = nseg - 1
            return i_prev, i_next

        def ring_pts(j, q):
            """World positions of profile points q (k, 2) at path node j, mitred."""
            jj = j % n
            ip, inx = ring_frame(j if j < n else 0)
            off = np.outer(q[:, 0], Bv[ip]) + np.outer(q[:, 1], Nv[ip])
            p = path[jj] + off
            mvec = T[ip] + T[inx]
            if np.linalg.norm(mvec) > 1e-9 and ip != inx:
                mvec = unit(mvec)
                t = -(off @ mvec) / max(np.dot(T[ip], mvec), 1e-6)
                p = p + np.outer(t, T[ip])
            return p

        def ring_dir(j, d2):
            ip, inx = ring_frame(j if j < n else 0)
            b = unit(Bv[ip] + Bv[inx])
            nv = unit(Nv[ip] + Nv[inx])
            return np.outer(d2[:, 0], b) + np.outer(d2[:, 1], nv)

        # runs of profile segments that share smooth normals but may differ in UV: emit per segment with analytic normals
        for k in range(npseg):
            spec = prof.segs[k]
            if spec is None:
                continue
            a_i, b_i = k, (k + 1) % nn
            q = nodes[[a_i, b_i]]

            def node_normal(node_idx, this_seg):
                # interior-node smooth flag index
                if prof.closed:
                    sm = prof.smooth[node_idx]
                    prev_seg, next_seg = (node_idx - 1) % npseg, node_idx % npseg
                else:
                    if node_idx == 0 or node_idx == nn - 1:
                        return seg_n[this_seg]
                    sm = prof.smooth[node_idx - 1]
                    prev_seg, next_seg = node_idx - 1, node_idx
                if sm and prof.segs[prev_seg] is not None and prof.segs[next_seg] is not None:
                    return unit(seg_n[prev_seg] + seg_n[next_seg])
                return seg_n[this_seg]

            n2 = np.array([node_normal(a_i, k), node_normal(b_i, k)])
            P = np.zeros((rings, 2, 3))
            Nn = np.zeros((rings, 2, 3))
            for j in range(rings):
                P[j] = ring_pts(j, q)
                Nn[j] = ring_dir(j, n2)
            wlen = float(np.linalg.norm(seg_d[k]))
            if "band" in spec:
                va, vb = self.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
                usc = spec.get("us", us) / self.u_m
                mat = self._band_mat(spec["band"])
                v_a, v_b = va, vb
            else:
                s = spec.get("vs", 0.5)
                usc = s
                mat = spec["mat"]
                v_a = spec.get("v0", 0.0)
                v_b = v_a + wlen * s
            UV = np.zeros((rings, 2, 2))
            for j in range(rings):
                u = u0 + cum[min(j, len(cum) - 1)] * usc
                UV[j, 0] = (u, v_a)
                UV[j, 1] = (u, v_b)
            faces = []
            for j in range(rings - 1):
                a0, a1, b0, b1 = j * 2, j * 2 + 1, (j + 1) * 2, (j + 1) * 2 + 1
                faces.append((a0, b0, b1, a1))
            self.emit(P.reshape(-1, 3), UV.reshape(-1, 2), faces, mat, N=Nn.reshape(-1, 3), col=col if col is not None else spec.get("col"), target=target)
        if caps and not closed and prof.closed:
            for j, sgn in ((0, -1.0), (n - 1, 1.0)):
                ring = ring_pts(j, nodes)
                cen = ring.mean(0)
                Pc = np.vstack([ring, cen])
                ip = 0 if j == 0 else nseg - 1
                self.emit(Pc, self.tile_uv(Pc, T[ip], 0.5) * 0 + np.array(self._band_mid(caps)), [(i, (i + 1) % nn, nn) for i in range(nn)], self._band_mat(caps), face_to=cen + T[ip] * sgn, col=col, target=target)
        return float(cum[-1])

    def _band_mid(self, name):
        va, vb = self.band_v(name)
        return (0.5, (va + vb) / 2.0)

    def pipe(self, pts, r=0.08, band="pipe_iron", n=8, bend=0.25, col=None, caps="steel_dark", u0=0.0):
        """Round pipe through pts with rounded bends. The band wraps once around."""
        pts = [v3(p) for p in pts]
        path = [pts[0]]
        for i in range(1, len(pts) - 1):
            a, b, c = pts[i - 1], pts[i], pts[i + 1]
            d0, d1 = unit(b - a), unit(c - b)
            ang = math.acos(float(np.clip(np.dot(d0, d1), -1, 1)))
            if ang < 1e-3:
                continue
            rr = min(bend, np.linalg.norm(b - a) * 0.45, np.linalg.norm(c - b) * 0.45)
            tlen = rr * math.tan(ang / 2.0)
            p0, p1 = b - d0 * tlen, b + d1 * tlen
            steps = max(2, int(math.ceil(ang / (math.pi / 8))))
            for s in range(steps + 1):
                t = s / steps
                # quadratic bezier is close enough to an arc for these bend angles
                path.append((1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t * t * p1)
        path.append(pts[-1])
        circ = 2 * math.pi * r
        us = self.bands[band]["m"] / circ      # keep texel aspect: flange spacing scales with pipe size
        prof = Profile.circle(r, n, {"band": band})
        return self.sweep(np.array(path), prof, col=col, caps=caps, u0=u0, us=us, flip=True)

    def lathe(self, c, nodes, segs, smooth=None, n=16, axis=UP, ref=None, arc=(0.0, 2 * math.pi), col=None, u_span=None, flip=False, target=None):
        """Revolve profile nodes (radius, height-along-axis) about an axis through c.
        Trim bands run around the circumference; u_span = fraction of the 4 m U
        tile used for the full turn (default: nearest power of two to the girth)."""
        c = v3(c)
        ax = unit(v3(axis))
        rf = unit(v3(ref) if ref is not None else (v3(1, 0, 0) if abs(ax[0]) < 0.9 else v3(0, 0, 1)))
        rf = unit(rf - ax * np.dot(rf, ax))
        tg = np.cross(ax, rf)
        nodes = np.array(nodes, np.float64)
        prof = Profile(nodes, segs, smooth)
        full = abs(arc[1] - arc[0]) > 2 * math.pi - 1e-6
        steps = n
        angs = [arc[0] + (arc[1] - arc[0]) * i / steps for i in range(steps + 1)]
        seg_d = nodes[1:] - nodes[:-1]
        seg_n = unit(np.stack([seg_d[:, 1], -seg_d[:, 0]], -1)) * (-1.0 if flip else 1.0)   # (radial, axial)
        rmax = float(np.max(nodes[:, 0]))
        girth = rmax * abs(arc[1] - arc[0])
        if u_span is None:
            u_span = 2.0 ** round(math.log2(max(girth / self.u_m, 1.0 / 32)))
        for k, spec in enumerate(prof.segs):
            if spec is None:
                continue
            def nn(idx):
                if idx == 0 or idx == len(nodes) - 1:
                    return seg_n[k]
                if prof.smooth[idx - 1] and prof.segs[idx - 1] is not None and prof.segs[idx] is not None:
                    return unit(seg_n[idx - 1] + seg_n[idx])
                return seg_n[k]
            n2 = [nn(k), nn(k + 1)]
            P, Nn, UV = [], [], []
            wlen = float(np.linalg.norm(seg_d[k]))
            if "band" in spec:
                va, vb = self.band_v(spec["band"], *spec.get("v", (0.0, 1.0)))
                mat = self._band_mat(spec["band"])
                uspan = spec.get("u_span", u_span)
            else:
                s = spec.get("vs", 0.5)
                va, vb = 0.0, wlen * s
                mat = spec["mat"]
                uspan = max(1.0, round(girth * s)) if full else girth * s
            for i, a in enumerate(angs):
                rad = rf * math.cos(a) + tg * math.sin(a)
                for e in (0, 1):
                    r_, h_ = nodes[k + e]
                    P.append(c + rad * r_ + ax * h_)
                    Nn.append(rad * n2[e][0] + ax * n2[e][1])
                    UV.append((uspan * i / steps, va if e == 0 else vb))
            faces = [(i * 2, (i + 1) * 2, (i + 1) * 2 + 1, i * 2 + 1) for i in range(steps)]
            self.emit(P, UV, faces, mat, N=Nn, col=col if col is not None else spec.get("col"), target=target)

    # ------------------------------------------------------------------ surfaces
    def grid(self, P, mat, scale=0.5, uv=None, col=None, face_to=None, face_away=None, target=None, axes=None):
        """Smooth surface from a (rows, cols, 3) point grid."""
        P = np.asarray(P, np.float64)
        R, C = P.shape[:2]
        if uv is None:
            # arc-length parametrisation: u along columns, v along rows
            du = np.concatenate([[0.0], np.cumsum(np.linalg.norm(P[0, 1:] - P[0, :-1], axis=1))])
            dv = np.concatenate([[0.0], np.cumsum(np.linalg.norm(P[1:, 0] - P[:-1, 0], axis=1))])
            uv = np.stack(np.meshgrid(du * scale, dv * scale), -1)
        faces = []
        for r in range(R - 1):
            for c in range(C - 1):
                a = r * C + c
                faces.append((a, a + 1, a + C + 1, a + C))
        self.emit(P.reshape(-1, 3), np.asarray(uv).reshape(-1, 2), faces, mat, col=col, face_to=face_to, face_away=face_away, target=target)

    # ------------------------------------------------------------------ decals, lights, fx
    def decal(self, centre, normal, up, w, h, uv_rect, col=(1, 1, 1, 1), lift=0.004, mat="decal"):
        """Alpha quad floating just off a surface. uv_rect = (u0, v0, u1, v1) in the decal atlas."""
        n = unit(v3(normal))
        upv = unit(v3(up) - n * np.dot(v3(up), n))
        rt = np.cross(upv, n)
        c = v3(centre) + n * lift
        P = [c - rt * w / 2 - upv * h / 2, c + rt * w / 2 - upv * h / 2, c + rt * w / 2 + upv * h / 2, c - rt * w / 2 + upv * h / 2]
        u0, v0, u1, v1 = uv_rect
        UV = [(u0, v1), (u1, v1), (u1, v0), (u0, v0)]
        self.emit(P, UV, [(0, 1, 2, 3)], mat, N=[n] * 4, col=col, target=self.decal)

    def light(self, pos, color=(1.0, 0.8, 0.55), energy=100.0, size=0.2, kind="point", direction=None, spot=60.0, blend=0.5, layer=None):
        """A light for the bake. layer: None = the room's own lightmap; "bus" = the
        switched circuit's layer (the default while circuit(True) is on)."""
        if layer is None and self.suffix:
            layer = self.suffix[1:]
        self.lights.append(dict(kind=kind, pos=list(map(float, pos)), color=list(color), energy=float(energy), size=float(size),
                                dir=list(map(float, direction)) if direction is not None else None, spot=float(spot), blend=float(blend), layer=layer))

    def anchor(self, kind, pos, direction=(0, 0, -1), **params):
        """An effect anchor for Fx2. zone=i ties it to zone i of the room's circuit
        (halo, blink, dust, lamp, shaft: they follow that zone's level)."""
        self.fx.append(dict(kind=kind, pos=list(map(float, pos)), dir=list(map(float, direction)), **params))

    def stats(self):
        return dict(main_tris=self.main.tri_count(), decal_tris=self.decal.tri_count(), mats={m: len(f) for m, f in self.main.F.items()})


# ---------------------------------------------------------------------- decal atlas by name
_DECALS = {}


def decal_rect(name, theme="crusader", prefix="cr"):
    """UV rect (u0, v0, u1, v1) and size in metres (w, h) of a named decal in
    assets/art2/<theme>/<prefix>_decal.json (made by tools/art2/tex_decals.py).
    "<set>:<name>" looks in a room's own atlas, <prefix>_decal_<set>.json / .png
    (same json layout, any square size; drawn with material decal_<prefix>_<set>).
    Returns None if the atlas or the name does not exist yet."""
    dset, _, dname = name.rpartition(":")
    key = (theme, prefix, dset)
    if key not in _DECALS:
        p = os.path.join(ROOT, "assets", "art2", theme, prefix + "_decal" + ("_" + dset if dset else "") + ".json")
        _DECALS[key] = json.load(open(p))["decals"] if os.path.exists(p) else {}
    return _DECALS[key].get(dname)


def _decal_named(self, name, centre, normal, up=UP, w=None, h=None, col=(1, 1, 1, 1), lift=0.004):
    """Place a named decal. w / h default to the decal's authored size in metres
    (give one to scale uniformly). Silently skipped if the atlas lacks the name."""
    d = decal_rect(name, self.theme, self.prefix)
    if d is None:
        return False
    dw, dh = d["m"]
    if w is None and h is None:
        w, h = dw, dh
    elif h is None:
        h = w * dh / dw
    elif w is None:
        w = h * dw / dh
    dset = name.rpartition(":")[0]
    Kit.decal_quad(self, centre, normal, up, w, h, tuple(d["uv"]), col=col, lift=lift,
                   mat="decal_%s_%s" % (self.prefix, dset) if dset else "decal")
    return True


Kit.decal_named = _decal_named
Kit.decal_quad = Kit.__dict__["decal"]   # the instance attribute `decal` (the decal Mesh) hides the method `decal`
