# lv_nave (Sleepers' Nave) art notes

Files: tools/art2/rooms/lv_nave.py (room), tools/art2/tex_nave.py (own sheet `cr_nave`, own decal atlas
`cr_decal_nave`). Build: `python3 tools/art2/tex_nave.py` then `python3 tools/art2/rooms/lv_nave.py
[--alarm] [--nobake | --samples 24 --size 1024]`. Pictures in /tmp/nave_*.

## Plan (CLAUDE PROPOSAL)
- Big read: steel cathedral nave, 7 m wide and 14 m to the ridge, arcades of pointed arches on compound
  piers; in every arch a rack of three tiers of berths (glass at x 4.03), the second register seen through
  the arch heads (x 5.1); starboard: stairs (bays 0-2), gallery (z -14..-40.4), cold plant under the bridge.
- Frames: PORT / STAR wall frames, a = distance to the viewer's right, d = into the nave from the pier
  face plane (x = 3.5). Collision truth: scripts/prologue/rooms/lv_nave.gd.
- Berth module (143 berths: 93 lower, 50 upper): band rails (always-on blue status lens in the texture),
  interior box whose light is PAINTED (emission mask on cr_nave@bus, vertex alpha = gain), a lofted
  sleeper (blanket to the shoulders, head on a pillow: asleep, not laid out), frost glass + brass bezel
  as a decal, number plate decal. Scan berth: port, tier 0, z -11.45: clearer glass, its own small light.
- Two light layers. Base: blue point lights set back behind the pier plane in every bay (rack-foot
  glow, piers stay silhouettes), soft blue down-lights on the runner, amber pool at the dais, stair
  guide strip, cold plant blue, cold light on the bulkhead, the red seal, the rose over the hatch
  (the hangar's planet-shine coming through the wall). Bus: lanterns (spot down + weak point),
  corona, pier sconces, floor strips, berth interiors, cool spill from the racks, jamb strips.
- Alarm (lv_nave_alarm): shutters, three lanterns gone, ribs down, broken bridge, fires, red lamps,
  the escape route marked by the only cold-white light (gallery, stairs, the way to DL1).

## Log
- (start) read guide, kit, lv_bay, proof, layout scripts; greybox pictures in /tmp/nave_grey1.

## log: textures
- done: tex_nave.py builds sheet cr_nave (berth_rail, berth_back x2, berth_pad, shroud x2, head x4, linen, shutter, rime, rime_pipe, runner, board) and decal atlas cr_decal_nave (52 decals: frost, ice, rime, icicles, seal_rows, tape, cards, cup ring, 8 stencils, 32 berth plates).
- next: shell and structure, preview bake.
- known problems: atlas was overflowing; dropped frost_b, st_quiet, st_sealed and shrank stencil caps.

## log: shell, berths, set pieces (first full build)
- done: vault + ribs, piers, arcades, floors, 143 berths with sleepers, hatch wall, bulkhead with red seal slab, stairs, gallery, starboard wall + DL8 portal, port arm + DL2 portal, cold plant, dais, corona, desk, lanterns, sconces, floor strips, decals, fx anchors, both light layers. 32,579 + 672 tris, 16 materials, 123 lights, 169 anchors. Viewer rounds v1..v4.
- next: lighting rebalance (lit state too blue/bright, dark state flat blue), stair/gallery lamps, in-game run + COLL=1, alarm state.
- known problems: lightmap density about 3.5 texels/m at 1024; stairs/gallery nearly black; sleeper head small; alarm functions are stubs.

## log: light, first rounds in the game (rounds 1-3)
- done: both layers rebalanced (base: every rack washes its own face and drops a pool at its foot from behind the pier plane, so piers read black against blue; bus: warm lantern pools, cool berths). Sleeper heads rebuilt (profile on a pillow, new head band). Seal slab: straps across only + iron frame (the strap down the seam made a cross); seam stiles removed for the same reason. Desk front no longer the twin-gauge cell (read as a face). Pier-back sconces for stairs/gallery/bridge, hatch sconces at DL8, guide line in the gallery deck and from the hatch to the stair foot, brass stair nosings. In game: dark (g1), lit (g2), COLL=1 (c1): racks, piers, stairs ramp, rails, desk, lock blocker sit on the wires.
- next: alarm state, review rounds, final bakes.
- known problems: in-game draw calls 31..86 (art alone 19 in the viewer; the dais props, doors and weapon add the rest; removing all my fx anchors changed 86 to 83). The backs of the console/log-terminal props show the twin-gauge greeble cell and read as two faces from the desk side (not my files).

## log: alarm state, first pass
- done: shutters (nave:shutter courses, ribs, posts, a blue lamp per berth), torn ribs in the vault at z -15 and -40 with hanging stubs, three fallen ribs on the layout's boxes, two fallen lanterns, bridge break (torn teeth, hanging panel, fallen span on the layout's box, rail piece), burning heaps, status board with stencilled lines + screen anchor, beacons, fire/smoke/sparks anchors, red lamps, cold-white way out (gallery line, stair strip, deck line to the hatch, hatch wash). 23.5k tris, 11 materials.
- next: view, tune, COLL=1 on the alarm.
- known problems: the fx screen is dim red under the alarm (shader), so the board carries its words as stencils.

## log: review rounds 4 and 5 (in the game, all three states)
- done: heads with 7 points round (the 5-point head read as a roof ridge); cards at the foot end of the glass (they hid the head at the scan berth); an inspection lamp inside the scan berth so its sleeper shows in the dark; wall greeble runs start off the twin-gauge cell; cold plant work lamps (one by the pump, one behind the tanks); alarm: debris as crumpled lumps instead of boxes, sconces capped (they blew the bone panels pink), DL8 wash narrower, status board words as stencils under a hooded lamp, HANGAR arrows on the gallery wall and deck. In game: dark g5, lit g6, alarm ga3 (16 to 18 pictures each, every one looked at). COLL=1: normal c1, alarm ca1 + ca2 (fallen ribs, fallen span, bridge break, tanks all on the wires).
- next: final bakes (2048 / 128) for both states, final pictures, report.
- known problems: brief's bridge camera (6,5,-30 looking port) stands 1.5 m behind the pier at z -30, so that view is mostly pier back and one glaring sconce. Under the bridge the cold plant stays dim on purpose. Crates on the gallery are still grey stand-ins (scripted, not mine).
