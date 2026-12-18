"""A room's own textures: one extra trim sheet and one extra decal atlas per room.

The theme's trim sheet (tex_crusader.py) and decal atlas (tex_decals.py) are shared
by every room and append-only. What only one room needs (berth glass, a shroud, a
reliquary's enamel panel, frost, that room's stencils) goes in the room's own files
instead, written by the room's own script tools/art2/tex_<room>.py:

    from roomtex import save_sheet, save_decals
    save_sheet("nave", [("shroud", band_shroud), ("berth", band_berth)])
        -> assets/art2/crusader/cr_nave_{albedo,normal,mask}.png + cr_nave.json
        each band_x() returns (Canvas, finish_kwargs) exactly like the band_* functions
        of tex_crusader.py (Canvas(1024, height_px, ...), 256 px per metre, tiles in U).
        In the room script: k.sheet("nave"), then {"band": "nave:shroud"} wherever a
        band is accepted (quad, wall stacks, Profile segments, lathe, pipe, box).
    save_decals("nave", [("frost_glass", 512, 256, (2.0, 1.0), paint_frost), ...])
        -> assets/art2/crusader/cr_decal_nave.png + cr_decal_nave.json
        each painter is fn(w_px, h_px, seed) -> (rgb float (h, w, 3), alpha float (h, w)),
        straight alpha, like the painters of tex_decals.py (import its helpers: N, flat,
        over, cover, seg, poly, edge_window, spray, stencil, text_cover, leak, rust...).
        In the room script: k.decal_named("nave:frost_glass", centre, normal, up, w=..).

Cost: one more draw call per room for the sheet and one for the atlas. Keep both
small (a sheet of a few bands, a 1024 atlas). A room atlas is repacked on every run,
so re-run the room script after changing it (decal UVs are baked into the meshes).
"""
import json, os, sys, zlib
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from painter import TrimSheet, save

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")


def _dir(theme):
    d = os.path.join(ROOT, "assets", "art2", theme)
    os.makedirs(d, exist_ok=True)
    return d


def save_sheet(name, bands, theme="crusader", prefix="cr", width=1024, height=None):
    ts = TrimSheet(width, 256, pad=8)
    for bname, fn in bands:
        c, fin = fn()
        ts.add(bname, c, wrap_v=c.wrap_y, **fin)
    maps, meta = ts.build(height)
    base = os.path.join(_dir(theme), "%s_%s" % (prefix, name))
    save(base, maps)
    json.dump(meta, open(base + ".json", "w"), indent=1)
    print("%s_%s" % (prefix, name), maps[0].shape, "used", meta["used_px"], "bands", list(meta["bands"]))
    return meta


def save_decals(name, entries, size=1024, theme="crusader", prefix="cr", ppm=256, pad=8, preview=None):
    from tex_decals import bleed
    rects = {}
    x, y, shelf = pad, pad, 0
    for dname, w, h, m, fn in sorted(entries, key=lambda e: (-e[2], -e[1], e[0])):
        if x + w + pad > size:
            x, y, shelf = pad, y + shelf + pad, 0
        assert y + h + pad <= size, "room decal atlas overflow at %s" % dname
        rects[dname] = (x, y)
        x += w + pad
        shelf = max(shelf, h)
    atlas = np.zeros((size, size, 4), np.float32)
    info = {}
    for dname, w, h, m, fn in entries:
        c, a = fn(w, h, zlib.crc32(dname.encode()) & 0xFFFF)
        assert c.shape == (h, w, 3) and a.shape == (h, w), (dname, c.shape, a.shape)
        x, y = rects[dname]
        atlas[y:y + h, x:x + w, :3] = bleed(np.clip(c, 0, 1), a)
        atlas[y:y + h, x:x + w, 3] = np.clip(a, 0, 1)
        info[dname] = {"uv": [x / size, y / size, (x + w) / size, (y + h) / size],
                       "m": [round(v, 4) for v in (m or (w / ppm, h / ppm))], "px": [x, y, w, h]}
    atlas[..., :3] = bleed(atlas[..., :3], atlas[..., 3], 0.004)
    base = os.path.join(_dir(theme), "%s_decal_%s" % (prefix, name))
    Image.fromarray((np.clip(atlas, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(base + ".png", optimize=True)
    json.dump({"size": [size, size], "px_per_m": ppm, "decals": info}, open(base + ".json", "w"), indent=1)
    print("%s_decal_%s: %d decals" % (prefix, name, len(info)))
    if preview:
        os.makedirs(preview, exist_ok=True)
        bg = np.array([0.17, 0.21, 0.27], np.float32)
        comp = atlas[..., :3] * atlas[..., 3:] + bg * (1 - atlas[..., 3:])
        Image.fromarray((comp * 255 + 0.5).astype(np.uint8)).save(os.path.join(preview, "decal_%s.png" % name))
    return info
