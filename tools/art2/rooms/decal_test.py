"""Decal test (not shipped): the proof corridor, 18 m long, with a wall and a
floor of decals.   python3 tools/art2/rooms/decal_test.py [--samples 12] [--size 1024]"""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, ".."))
src = open(os.path.join(here, "proof.py")).read().split('if __name__ == "__main__":')[0]
src = src.replace("HW, LEN, BAY = 2.5, 12.0, 3.0", "HW, LEN, BAY = 2.5, 18.0, 3.0")
exec(compile(src, "proof.py", "exec"))

W = (0, 0, -1)       # the near end wall (z = 0) faces down the corridor


def wall(name, x, y, **kw):
    assert k.decal_named(name, (x, y, 0.0), W, **kw), name


def floor(name, x, z, up=(0, 0, -1), **kw):
    assert k.decal_named(name, (x, 0.0, z), (0, 1, 0), up=up, **kw), name


wall("emblem_lit_door", 1.45, 1.55)
wall("paintout_emblem", -1.45, 1.55)
wall("stencil_palmer", 0.0, 2.95)
wall("stencil_bay_01", 0.0, 2.45)
wall("order_text_1", 0.0, 1.65)
wall("arrow", 0.0, 0.85)
wall("stencil_no_step_r", 0.0, 0.5)
wall("leak_3", 0.62, 3.9 - 1.25)
wall("leak_2", -0.62, 3.9 - 0.8)
wall("scorch_1", 0.0, 3.75)
wall("scorch_3", -2.05, 0.8)
wall("bullet_pits", 0.55, 0.35)
wall("handprint_soot", -0.5, 1.0)
wall("tally_marks", 0.5, 1.05)
wall("rust_1", 2.1, 3.3)
wall("order_text_2", -1.45, 3.3)
wall("order_text_3", 2.12, 1.2, w=0.5)
wall("num_07", 1.45, 3.2)
wall("leak_4", -2.2, 3.4 - 1.0)
wall("leak_1", 2.25, 2.4)
# floor, right deck strip (x 0.6 .. 2.38) and left
floor("stencil_keep_clear_y", 1.5, -1.2)
floor("chevrons", 1.5, -1.6)
floor("oil_1", 1.45, -2.6)
floor("scuff_1", 1.5, -3.6)
floor("arrow_y", 1.5, -4.6, up=(-1, 0, 0))
floor("scorch_2", 1.4, -5.6)
floor("oil_3", 1.45, -7.0)
floor("caution_corner", 0.9, -8.2)
floor("stencil_hangar", -1.5, -1.2)
floor("chevrons_r", -1.5, -1.65)
floor("scuff_2", -1.5, -2.7)
floor("oil_2", -1.5, -3.9)
floor("stencil_deck_1", -1.5, -5.0)
floor("num_03", -1.5, -6.0)
floor("paintout_2", -1.5, -7.4)
floor("stencil_cargo", -1.5, -9.5)
floor("stencil_watch", 1.5, -9.5)
floor("stencil_fuel_r", 1.5, -12.0)
floor("stencil_keep_clear", -1.5, -12.0)
for z in (-1.0, -3.0, -5.0):
    floor("dust_edge", 2.38 - 0.25, z, up=(1, 0, 0))
# side walls: enamel band (0.5 .. 1.25 m high, 3 cm proud)
for i, z in enumerate((-1.5, -4.5, -7.5, -10.5)):
    k.decal_named("num_%02d" % (i + 1), (-2.47, 0.875, z), (1, 0, 0), h=0.36)
    k.decal_named("leak_1", (2.47, 0.9, z), (-1, 0, 0), h=0.7)
k.decal_named("stencil_fuel_y", (2.47, 0.875, -2.5), (-1, 0, 0), h=0.36)
k.decal_named("rust_3", (-2.47, 0.9, -3.0), (1, 0, 0), h=0.5)
k.decal_named("handprint_soot", (-2.47, 1.0, -0.8), (1, 0, 0))

args = sys.argv[1:]
print(k.stats())
if "--nobake" not in args:
    from bake import build
    build(k, "decal_test", size=SIZE, samples=SAMPLES, world=(0.004, 0.007, 0.016))
