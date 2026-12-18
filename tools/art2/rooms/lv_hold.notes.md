# lv_hold (RELIQUARY HOLD) art notes

Files: tools/art2/rooms/lv_hold.py (room), tools/art2/tex_hold.py (own sheet cr_hold + atlas cr_decal_hold).
Build: `python3 tools/art2/tex_hold.py` then `python3 tools/art2/rooms/lv_hold.py [--alarm] [--nobake | --samples 24 --size 1024]`.
Pictures: /tmp/hold_* (viewer: view.sh, game: pro.sh, see /home/user/vt/GUIDE.md).

## Layout facts (local frame, ship origin world (-400,0,0); +x starboard, -z forward)
- Pit floor y -6, x -32..-10, z -47..-15. Walls: inner faces x=-32 (port), x=-10 (starboard, DL2 hole z -33..-27 y 0..6),
  z=-47 (forward, DL3 hole x -24..-18 y -6..0), z=-15 (aft).
- Vaults spring at y 4.5, run along x; bays in z: [-47,-41 r3.8] [-41,-35 r3.8] [-35,-25 r5.2] [-25,-20 r3.4] [-20,-15 r3.4].
  Girders (collision 0.8 x 0.8, y 3.8..4.6) at z -41,-35,-25,-20; port pilasters x -32..-31.3 (floor to girder),
  starboard pilasters on the gantry x -10.6..-10.
- Gantry y 0: x -14..-10, z -42..-15 (0.4 thick). Kick plates (collision, 0.5 high) at x=-14.05: z -41.95..-40.8, -35.6..-32.6,
  -27.4..-17.85, and across the forward end z=-41.95. Loading gap z -32.6..-27.4 (posts with collision at both ends).
  Step-off z -38.2..-35.6 onto step 1. Arcade piers 0.8 x 0.8 at x -14..-13.2, z -41.6,-40,-36,-32,-28,-24,-18.2.
- Stairs: ramp collision from (-25,-6) to (-14,0), z -17.8..-15.2, closed underneath.
- Stacks (2.6 x 2.6 modules): see `STACKS` in lv_hold.py (copied from the layout's k.container calls).
  Step 1 top y -0.8 (x -20..-14, z -38.2..-35.6), step 2 top y -3.4 (x -25..-20).
- Opened crate: x -24.6..-22, z -33..-27, y -6..-3.4, open side +x. Slung load: same footprint, y -1..1.6 (yaw 0.05).
  Alarm: load fallen at (-18.4,-6,-31.6) yaw 0.5 (collision), a loose sheet at (-20.6,-5.5,-28.6).
- KEEP CLEAR (scripted): WorkLamp node (-20.9,-2.75,-30.6) [sprite + beam only; the fitting is static = mine],
  HatchLid0..3 on the four small white crates, SentryStandby0/1 on the plinths (-30.2,-30) and (-16.6,-25.4),
  Th.crate x12, arms locker at (-20.6,-6,-24.4) facing -z, log terminals (-10.7,0,-23.6) and (-10.7,-6,-31.4), doors.
- Thurifers circle (-23.3,-30) at r 4.1 (y -4.7) and r 4.8 (y -2.2), starting at y 1.0/1.6: nothing may hang into
  r 3.5..5.4 around the crate below y 2.5.

## Plan (CLAUDE PROPOSAL)
- Big read from DL2: slung white crate dead ahead with its top at eye level, the opened crate under it in the one
  hard white pool, the white cliff of WEIGHT LOGGED either side of the sentry alcove, the two-storey emblem above,
  painted out (a white relief on a slab, still dutifully lit by its two floods).
- Cold: lamp strips on the girders washing the vaults. Warm: bulkhead lamps under the gantry (seen through the
  arcade), runway floods on the white wall, amber rings of the sentry plinths, lashing-rail markers.
- Own sheet `hold`: crate face (vents, stencil, tag), bale side / bale top, lashing rail, felt.
  Own atlas `hold`: stencils (SENTRY: STANDBY, HOLD 02, SWL...), burned handprint, ash and gilt.

## Log
- M1 done: tex_hold.py (sheet + atlas; vent plate and weight tag moved to their own band "tag", the crate band is stencil only); lv_hold.py shell builds and bakes (floor grid, wall courses, vaults + ribs, girders, pilasters, knee braces): 6.6k tris.
  next: gantry + arcade + stairs, then stacks/crates, crane, opened crate, emblem, lights, fx, decals.
  problems: none yet. Unlit surfaces are pure black in the bake (closed room, the world light does nothing): fill must come from lamps.
- M2 done: gantry, arcade, stairs, stacks (Order crates + Crusader containers), small crates, plinths, crane + slung load + work lamp, opened crate (bales, cradle, empty fitted space, torn sheets, snapped seal), emblem relief, lamp fittings, deck gear, decals, fx anchors: 25k tris, 12 materials. First in-game round (/tmp/hold_g1) and COLL=1 round (/tmp/hold_c1): wires sit on the art.
  next: lighting balance (key was blown out, emblem too dark from the door, step-row faces and stairs too dark), then alarm state.
  problems: the scripted WorkLamp node draws its own beam + bloom, so the art must NOT add a shaft/halo there (removed). Baked point lights inside closed lathes light nothing (plinth ring lights moved outside the drum).
- M3 done: lighting balanced over five in-game rounds (/tmp/hold_g1..g5) and two alarm rounds (/tmp/hold_a1, a2): key 360 W, floods on both runways, cold girder strips up + a weak cold fill down, emblem floods square on, pale lamp at the step-off, cold strips on the stairs. Alarm: floods on a red emergency circuit at a third, ways out stay cold, one real-time fire light. Fixed: wool cradle UV bug, fitted space moved into the lamp light, gap fillers that covered taller neighbours, crane end trucks split so the emblem shows through the slot between the bridge girders from the hatch. Added: tagged crate end (vent, tag, seal), fan housings, painters' ladder on stack F.
  next: COLL=1 close-ups both states, final bakes (2048 / 128), final pictures, report.
  problems: from the exact hatch axis the crane bridge (layout collision) covers most of the emblem; only the strip between the two girders shows. Lightmap is coarse (about 8.6 texels/m at 2048).

## M4 hole hunt (ray casts from 75 standing points x 500 rays, both states) and last look before the final bakes
done: every hole the hunt and the viewer found is closed (kit wall lips turned the wrong way: worked around in wall_on; deck under stack edges; walls behind stacks; girder ends into the walls; crate tier joints; stair stringer parallel to the pitch and the aft wall behind the treads; pilaster panel ends; soffit over the pocket behind the stairs; container door seal). Hunt now: 0 void rays in both states. Bounce fill in front of the opened crate so the packing reads. In-game rounds g6 (normal) and a3 (alarm) looked at, 16 shots each.
next: final bakes 2048 / 128 (normal, then alarm), final in-game pictures for the four flag sets, COLL=1 confirmation, copy 4-6 pictures to /mnt/project-files/art/v2, report.
known problems: kit.py Kit.wall lip faces the wrong way (diff in the report); emblem is mostly behind the crane bridge from the exact hatch axis; lightmap about 8.6 texels/m at 2048, soft on the big white faces.
