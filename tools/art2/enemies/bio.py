"""Shared pieces for living things (theme `bio`, tools/art2/tex_creature.py).

    from bio import bio_kit, tube, shell
tube(): a tapered limb or body through a list of points, a radius at each.
shell(): an armour plate or wing from rows of cross-sections.
"""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from kit import Kit, v3, UP, unit


def bio_kit():
    return Kit(theme="creature", prefix="bio")


def tube(k, pts, radii, band, n=4, vrep=1, col=None, u0=0.0, N0=None, flat=(1.0, 1.0), us=1.0):
    """A limb through pts with a radius at each point (0 closes it to a point).
    The band runs along the limb (U) and vrep times round it. n sides, smooth.
    col: one colour, or one per point (r, g, b, a). flat = (a, b) squashes the
    section along its two frame axes (N0 is the first). Returns the length."""
    pts = np.asarray(pts, np.float64)
    m = len(pts)
    T = unit(np.gradient(pts, axis=0))
    up = unit(v3(N0)) if N0 is not None else (UP if abs(T[0][1]) < 0.9 else v3(1.0, 0.0, 0.0))
    Nn = unit(up - T[0] * np.dot(up, T[0]))
    frames = []
    for i in range(m):
        if i > 0:
            axis = np.cross(T[i - 1], T[i])
            s = np.linalg.norm(axis)
            if s > 1e-9:
                ang = math.atan2(s, np.dot(T[i - 1], T[i]))
                kx = axis / s
                Nn = Nn * math.cos(ang) + np.cross(kx, Nn) * math.sin(ang) + kx * np.dot(kx, Nn) * (1 - math.cos(ang))
        Nn = unit(Nn - T[i] * np.dot(Nn, T[i]))
        frames.append((Nn.copy(), np.cross(T[i], Nn)))
    va, vb = k.band_v(band)
    cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(pts[1:] - pts[:-1], axis=1))])
    per = n // vrep                          # sides per repeat of the band
    assert per * vrep == n, "n must be a multiple of vrep"
    cols = None
    if col is not None and np.ndim(col) == 2:
        cols = np.asarray(col, np.float64)
    P, N, UV, C, faces = [], [], [], [], []
    for s in range(vrep):
        base = len(P)
        for i in range(m):
            a_, b_ = frames[i]
            for j in range(per + 1):
                ang = 2 * math.pi * (s * per + j) / n
                d = a_ * math.cos(ang) * flat[0] + b_ * math.sin(ang) * flat[1]
                nd = unit(a_ * math.cos(ang) * flat[1] + b_ * math.sin(ang) * flat[0])
                r = radii[i]
                P.append(pts[i] + d * r)
                if r < 1e-6:
                    nd = T[i] * (1.0 if i == m - 1 else -1.0)
                N.append(nd)
                UV.append((u0 + cum[i] * us / k.u_m, va + (vb - va) * j / per))
                if cols is not None:
                    C.append(cols[i])
        for i in range(m - 1):
            for j in range(per):
                a = base + i * (per + 1) + j
                faces.append((a, a + 1, a + per + 2, a + per + 1))
    k.emit(P, UV, faces, k._band_mat(band), N=N, col=(np.array(C) if cols is not None else col))
    return float(cum[-1])


def shell(k, rows, band, away, u0=0.0, col=None, v=(0.0, 1.0), us=1.0):
    """A plate from rows of points (rows run front to rear = the band's v0 to
    v1; every row has the same number of points, left to right = U).
    away: a point inside the body, the plate faces away from it."""
    P = np.asarray(rows, np.float64)
    R, Cn = P.shape[:2]
    va, vb = k.band_v(band, *v)
    mid = P[R // 2]
    du = np.concatenate([[0.0], np.cumsum(np.linalg.norm(mid[1:] - mid[:-1], axis=1))])
    UV = np.zeros((R, Cn, 2))
    for r in range(R):
        UV[r, :, 0] = u0 + du * us / k.u_m
        UV[r, :, 1] = va + (vb - va) * r / (R - 1)
    k.grid(P, k._band_mat(band), uv=UV, col=col, face_away=away)


def since(k, i0, fn):
    """Apply fn(points array) in place to everything added to kit k since chunk index i0."""
    for arr in k.main.P[i0:]:
        fn(arr)
