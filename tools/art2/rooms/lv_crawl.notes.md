# lv_crawl (UNDERCROFT) art notes: running log, newest at the bottom

Files: tools/art2/rooms/lv_crawl.py (room), tools/art2/tex_crawl.py (own sheet "crawl" + decal atlas "crawl").
Layout truth: $GAME/scripts/prologue/rooms/lv_crawl.gd (+ lv_crawl_bombs.gd). All numbers below are SHIP-LOCAL
(world = local + (-400, 0, 0)).

## Plan (CLAUDE PROPOSAL)
Idea: the belly of the ship. All machinery, no ceremony; the cathedral only shows in the pointed bay over the
pump (the pump stands under it like an altar nobody meant to build) and in the frames. Key = cold teal/cyan
service light; accent = warm work light / warm conduit lamps / one candle.

Collision facts I build on:
- Pump room x -27..-15, z -55..-49, floor -6. Aisles x -27..-24 and -18..-15, flat ceiling y -2.6.
  Bay x -24..-18: pointed vault spring y -2.6, apex y 0.6. Piers 0.4 x 0.45 at x = -21 +/- 2.8, z -52 (collide).
  Sump x -23..-19, z -55..-51.8, floor -7.2; rails on its three open sides. Pump = cylinder r 1.36 at (-21, -53.4), y -7.2..-1.6.
  DL3 hole x -24..-18, y -6..0 in the z -49 wall. Valve cabinet box x -16..-15, y -6..-4, z -52.3..-50.5 (collide).
  Conduit mouth in the x -27 wall: z -52.6..-51.4, y -6..-4.9. Log terminal (scripted) at (-26.98, -6, -50.3).
  Slots in the back wall (z -55..-55.4): x -25.5..-23.9 and -18.1..-16.5, y -4.7..-4.2, bars at z -55.2.
- Conduit 3 (1.2 x 1.1 m box): c1 x -31.6..-27, z -52.6..-51.4, y -6..-4.9 (grate1 slab at x -29);
  c2 x -31.6..-30.4, z -56.6..-51.4; chase window x -30.4..-29.9, z -54.6..-53.4, y -5.72..-5.22;
  pipe chase x -29.9..-27.5, z -54.9..-53.1, y -6..-2.4; c3a x -31.6..-27, z -56.6..-55.4, y -6..-4.9;
  well (head room) x -29.6..-27 up to y -3.9; step face x -27 (y -6 -> -5); c3b/c x -27..-10.4, y -5..-3.9;
  branch x -13.6..-12.4, z -55.4..-54.4 (grate2 slab at z -55.25); locker x -14.4..-11.2, z -54.4..-51.4, y -5..-2.4;
  exit x -11.6..-10.4, z -57..-56.6.
- Stair hall z -61..-57, x -32.5..-9.5. Foot floor y -5 (x -13.5..-9.5); stair x -13.5 -> -20.5 (y -5 -> 0), full
  width; landing y 0 (x -32.5..-20.5). Vault spring y 3.7, apex 5.8 (span = z). Frames at x -27.4, -20.6, -17,
  -13.5, -9.9 (columns 0.4 x 0.35 at z -59 +/- 1.83 collide). DL4 hole x -27..-21, y 0..6 in the z -61 wall.
  Valve alcove x -32.5..-28.7, y 0..3.4, z -57..-55.2.
- Camera in the conduit: 0.99 m above the tube floor, 0.8 m behind the ball, pitched -20 deg (ray from the
  ball to the wanted spot hits the tube ceiling, pulled 0.3 m back). So: NOTHING below the ceiling plane.

Order of work: textures -> shell + preview bake + COLL check -> pump -> conduit -> locker -> stair hall ->
light -> fx -> decals -> review rounds -> alarm -> final bakes -> pictures -> report.

## Log
- (start) read guide, kit, lv_bay, proof, layout, bombs; GREY pictures in /tmp/crawl_grey1, /tmp/crawl_grey2.
- done: textures (tex_crawl.py): sheet "crawl" 10 bands, decal atlas "crawl" 63 decals; previews in /tmp/crawl_tex looked at; board painting seam and chalk cut-off fixed.
- next: room script: shell and structure, --nobake count, preview bake, COLL=1 check.
- known problems: decal atlas is full (1024): adding decals means removing some.
- done: shell and structure (pump room, bay vault, conduit legs, chase, locker, hall); preview bake; COLL=1 pictures /tmp/crawl_g1 (mouth and walls line up).
- next: the pump, pump room dressing.
- known problems: COLL overlay is faint; hall mouth must be checked again looking at the north wall (yaw 180).
- done: pump (lathe stack, head, lantern, motor, blower, gauge board, sight glasses, rails), pump room dressing (mains, valves, cabinet, work light, louvres).
- next: conduit dressing, locker, stair hall.
- known problems: teal sump lamps washed the barrel (lowered to 20 W); cabinet lamp was hidden (moved).
- done: conduit (lamps, cables, pipes, JB boxes, step cues, frame numbers), chase, locker (board, shelf, candle, cables), hall (stair, rails, pipes, light well, pendant, risers, alcove manifold, emblem plate).
- next: light balance, fx anchors, decals, first in-game review.
- known problems: light energies needed calibration by test bakes (conduit lamps 36-60 W, key lights 400-900 W).
- done: decals and wear, fx anchors, alarm branch (fallen tray, two fires, steam, sparks); review round 1 in game (/tmp/crawl_g2, 14 pictures) and viewer close-ups (/tmp/crawl_v6, v7).
- next: fixes from round 1, conduit pass at chase-camera height, COLL=1 check of both mouths, round 2.
- known problems (round 1): name board was pierced by the pump's main flange (T hidden); blower guard read as a cross in a ring; BERTH DECK arrow pointed down; emblem plate burnt out by the door lamp light; east leg of the conduit and the locker too dark.
- done: round 2 and 3 (in game /tmp/crawl_g3 COLL=1, /tmp/crawl_g4, /tmp/crawl_g5; viewer /tmp/crawl_v7..v10): name board, blower (quarter-mounted, louvre guard), arrows, responds re-banded, emblem plate toned down (pendant now throws most light down), east leg relit (teal ship lamp, slot spill with shafts, lamp by the locker grate), locker structure (stiffeners, battens, beams, coil, broom), jacket rebuilt as draped cloth on the discharge valve wheel with a small pendant over it, gauge lines, rag.
- next: alarm state preview bake and in-game pictures; then polish both states; final bakes.
- known problems: preview bake (24 samples) is blotchy on the hall vault: check again at 128 samples; COLL=1 confirmed both mouths line up (cyan wire on the art's edges).
- done: alarm state built and reviewed in game twice (/tmp/crawl_a1, /tmp/crawl_a2: 24 pictures): red ship lamps, fires at both layout spots, fallen tray, steam jet at the burst discharge, sparks, pump stopped, beacons; stair relit for the alarm (two ship lamps up the stair). Clearance checks by script (/tmp/crawl_tools/clear.py, doors.py): nothing deeper than 3 cm in the conduit's clear section in either state (one brass line across the leg 2/3a turn removed); nothing within 0.2 m of the door faces except the vault/lunette lines themselves.
- next: final bakes (normal, alarm), round 4 in game on the final bakes for both states, final pictures, report.
- known problems: a full bake takes about 23 minutes on the shared machine; hall vault is dark with fine grain; scripted grates and crates show grey stand-ins.
- done: final bakes of both states (2048 / 128 samples; normal 27,384 + 256 decal triangles, alarm 27,964 + 268; 29 and 33 minutes); round 4 in game on the final bakes (/tmp/crawl_f1 normal 16 pictures, /tmp/crawl_f2 alarm 16 pictures), COLL=1 on the final bake (/tmp/crawl_f3: wires on the art's edges at both mouths, stair, locker), GREY=1 draw baseline (/tmp/crawl_f4: 64-70 draws against 25-56 with the art), conduit at chase height in the viewer (/tmp/crawl_vf1, vf2, va1); six final pictures copied to /mnt/project-files/art/v2/lv_crawl_*.png.
- next: nothing open; handed back with the report.
- known problems: lunette over DL4 opens the art above the collision vault (y > 3.7); emblem plate hangs 0.3 m in front of the DL4 door block; stair art follows the greybox step tops (up to 0.25 m above the ramp collision); hall vault dark with fine grain; hull ring-port tiling repeats on the tall hall walls; conduit ribs are plain and the slot light shafts are simple quads; decal atlas (1024) is full; scripted grates, the two locker crates and the work-light / candle glints still show stand-ins.
