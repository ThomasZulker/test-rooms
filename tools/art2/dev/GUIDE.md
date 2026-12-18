# Art v2 room guide (read this first, all of it)

You are dressing one room of an original first-person exploration game (Godot 4.7.2, Compatibility
renderer; target: steady 60 fps on a Snapdragon 865 handheld, which the finished hangar reaches with
room to spare: 132 fps). The owner rejected the previous art twice: "looks like shit", "a bunch of
squares cobbled together", rooms "boring, way too open and bland". The bar is the craft and atmosphere
of Metroid Prime 1 (stylized, hand-painted feel, NOT photoreal), but every design must be ORIGINAL:
nothing may resemble a Metroid ship, suit, creature, door, HUD element or logo, and no Metroid names.

The game: a bounty hunter boards the Crusader troopship PALMER (a steel cathedral in space: pointed
arches, ribbed vaults, brass, bone enamel, oxblood, night-blue vaults with brass stars) to find a man
the ORDER OF THE PLAIN WORD wants. The Order (white, blank, text only, no images) has taken over parts
of the ship and paints out the Crusaders' emblem (the Lit Door) wherever it finds it. Read
tools/art2/STYLE.md for the six style rules and the faction looks.

Look at what "done" means before you start (Read tool): /mnt/project-files/art/v2/hangar_hatch_wall.png,
hangar_launch_well.png, hangar_alarm.png, door_in_game.png, kit_proof_nave_a.png. Your room must sit
next to these without looking like the poorer cousin.

## Your folders (your brief names them)
- `$PROJ` = your own copy of the art repo (e.g. /home/user/w_nave). Work ONLY here. It is not a git
  checkout: NO git commands anywhere.
- `$GAME` = your own checkout of the game with the gameplay thread's rooms (e.g. /home/user/g_nave).
  READ it, never edit it (the helper copies your art into it for in-game pictures).
- Other folders under /home/user belong to other workers running right now: do not touch them.
- Shared machine: 4 CPU cores for everybody. One heavy job at a time, always in the foreground.

## What you may write
Only the files your brief lists as yours, normally:
- `tools/art2/rooms/<id>.py` (the room), `tools/art2/tex_<short>.py` (the room's own textures)
- what those scripts generate: `assets/art2/rooms/<id>*`, `assets/art2/crusader/cr_<short>*`,
  `assets/art2/crusader/cr_decal_<short>*`
- `tools/art2/rooms/<id>.notes.md`: your running notes (see "Save your work")
Never edit kit.py, painter.py, bake.py, prop.py, roomtex.py, tex_crusader.py, tex_decals.py, anything in
scripts/art or assets/art2/shaders, or another room's files. If a shared file needs a change, put the
exact diff in your final report and work around it meanwhile.

## Read before writing any code
1. `tools/art2/STYLE.md`, then ALL of `tools/art2/kit.py` (it is the API), then `tools/art2/rooms/lv_bay.py`
   (the finished hangar: copy its habits: helpers, profiles, wall stacks, lamps with a light AND a halo
   anchor, decal passes, the `shift_to_world()` + `build()` ending) and `tools/art2/rooms/proof.py` (small;
   also shows a switched light circuit).
2. The layout you are dressing, in `$GAME/scripts/prologue/`: `README.md`, `rooms/<id>.gd` (every number
   in it is the truth for where walls, floors, ledges and holes are), `pro_rooms.gd` (doors, flags, room
   boxes), `kit.gd` (what each layout call builds: read the ones your room uses, e.g. `arch`, `vault`,
   `door_wall`, `portal`, `stairs`, `rail`, `floor_rect`, `oct_*`, `round_shaft`), `things.gd` (scripted
   objects), and any room-specific script your brief names.
3. Textures: `assets/art2/crusader/cr_trim.json` lists the trim bands (name, v0, v1, metres) that kit.py
   maps geometry onto ({"band": "rib_brass"}); tiling materials are {"mat": "enamel"} etc. LOOK at the PNGs
   before using them (downscale first:
   `python3 -c "from PIL import Image; im=Image.open(p); im.resize((512, 2048)).save('/tmp/x.png')"`), and
   at `cr_decal.png` / `cr_decal.json` (stencils, leaks, rust, scorch, the emblem and its paint-outs).
   Glow: a material named `glow_<hex>_<energy>` is an unlit emissive surface (vertex colour multiplies it).

## The contract with the layout (this is what makes or breaks the room)
- The gameplay thread owns layout, collision and every scripted object. Its room script builds grey
  "greybox" meshes plus collision. When your art exists, the game hides every greybox mesh that has no
  scripted node above it and shows your model instead; collision stays THEIRS. So your surfaces must sit
  where their collision is: floors at the same height, walls on the same planes (within about 5 cm; art
  may stand proud of a wall by up to 15 cm for ribs, pipes and mouldings where nobody walks), every ledge
  the player stands on exactly where the collision is, no art blocking a gap the player goes through, no
  floor drawn where there is none.
- Scripted objects keep their own look and you must NOT model them again: doors, consoles and log
  terminals, crates, arms lockers (stations), Order seals, enemies, pickups, moving set pieces (anything
  made with `Th.*` or under a scripted node). Leave their spot clear and give it light.
- Doors: the door model fills the whole 6 x 6 m hole in the wall, 1 m each side of the door plane, flush
  with the wall face. Frame the hole if you like (an arch, shafts, a lintel); leave the hole itself EMPTY
  and do not put anything within 0.2 m in front of it.
- `k.anchor(kind, pos, dir, "note")` lines in the layout script are requests to you: something hand-made
  belongs there (a lamp, a prop, an emblem that was painted over, steam, a screen). Honour every one.
- `k.lamp(...)` lines show where the layout wants light and what colour: keep that intent (pools of light
  and dark, warm against cold, one accent colour) but place your own lamps properly: every lamp is a
  modelled fitting + `k.light()` for the bake + a `halo` (and usually a `lamp`) anchor.
- Coordinates: layout scripts are in the ship's local frame; the ship origin is world (-400, 0, 0)
  (Whitewall rooms: (300, 0, -300)). Build local, shift to world at the end, as lv_bay.py does. +z is aft,
  -z the bow, +x starboard; the player's yaw 0 looks toward -z, 90 toward -x, 180 toward +z.
- Player: eye height 1.6 m, capsule 1.8 x 0.8 m. Compose for that eye.
- The alarm state (flag lv_escape) is its own model, `<id>_alarm` (`--alarm`): the layout script shows
  what changes (its `esc` / `k.alarm` branches: wreckage, shut shutters, broken bridges, fires). Red
  emergency light, damage, fire (`fire` / `smoke` / `sparks` anchors where the layout has `Th.fire`), and
  it must still read clearly: the player is running for their life through it.

## Tools
- Python 3.13 with bpy (Blender 5.3), numpy, scipy, pillow, xatlas. Godot at /usr/local/bin/godot.
- A display must be running for pictures: `pgrep Xvfb || (Xvfb :99 -screen 0 1280x720x24 >/dev/null 2>&1 &)`.
- Build: `cd $PROJ && python3 tools/art2/rooms/<id>.py --nobake` (does it build, triangle count),
  `--samples 24 --size 1024` (preview bake, 1 to 3 minutes), final `--size 2048 --samples 128` (10 to 20
  minutes: once per state, at the very end). Add `--alarm` for the alarm model.
- Viewer (free camera, your art alone; fast):
  `PROJ=$PROJ /home/user/vt/view.sh /tmp/<name>_v1 --room=<id> [--zones=1] "x,y,z,yaw,pitch[,fov]" ...`
  x,y,z = camera position in WORLD metres. Writes v_<i>.png (1280x720) and sheet_<n>.png (4 per sheet).
- In the real game (your art + their scripted objects + the real doors, HUD off; slower):
  `PROJ=$PROJ GAME=$GAME /home/user/vt/pro.sh /tmp/<name>_g1 <id>[:flag,flag] "x,y,z,yaw,pitch" ...`
  here x,y,z = where the player's FEET are (world). `GREY=1` in front shows the greybox instead of your
  art (learn the room this way first). `COLL=1` draws their collision shapes as cyan wires over the
  picture: use it to prove your floors, ledges and walls sit on the collision. Flags after the colon set
  the story state (your brief lists the useful ones; `lv_escape` = alarm).
- LOOK at every picture with the Read tool. Judge it against the hangar pictures, harshly.

## Switched lights, your own textures
- A room whose main lights come on during play bakes them as a second layer: wrap the lamp glass in
  `k.circuit(True)` ... `k.circuit(False)`, give those lights `layer="bus"`, tie their halo / lamp / dust /
  shaft anchors to a zone (`zone=i`), and pass `circuit={...}` to `bake.build` (see proof.py "proof_bus"
  and the docstrings of `Kit.circuit` and `bake.build`). View with `--zones=0` (dead), `--zones=1` (live)
  or `--zones=1,0.5,0,...` (per zone). Only rooms whose brief says so need this.
- What only your room needs in the way of texture goes in the room's OWN sheet and decal atlas, never in
  the shared ones: read `tools/art2/roomtex.py` (short). Write `tools/art2/tex_<short>.py` with band
  painters in the style of `tex_crusader.py` (read `band_strake`, `band_lampstrip`, `band_locker`,
  `band_arcade` there, and painter.py's Canvas: shapes with real relief, paint, wear, emission) and decal
  painters in the style of `tex_decals.py` (`stencil`, `leak`, `paintout`...). Use `k.sheet("<short>")`
  and bands named "<short>:<band>"; decals named "<short>:<name>". Both cost one draw call each: use
  them where the shared sheet has nothing right (the thing that makes this room THIS room), not for
  everything. Stencil font: tex_decals.py's `stencil()` helper.
- The Order's things in a Crusader room (their white crates, slabs of their text, whitewashed walls):
  `k.sheet("trim", prefix="od", alias="od")` gives the Order's bands as "od:ceramic", "od:text",
  "od:whitewash", "od:iron_strap"... (see assets/art2/order/od_trim.json and LOOK at od_trim_albedo.png),
  and `{"mat": "od_whitewash"}` / `"od_ceramic"` / `"od_iron"` are their tiling materials.
- No transparent materials exist except decals (alpha quads floating 4 mm off a surface, lit by the bake)
  and glow. "Glass" in front of something is a decal quad over modelled depth.

## Quality gate (be harsh with yourself)
- Silhouette first, then three reads: big shapes at 10 m, structure at 1 m (ribs, frames, brackets,
  pipes, panels), detail at 10 cm (rivets, labels, wear: mostly in the textures). No bare boxes. No flat
  untextured faces. No long blank wall: break it into bays with real depth.
- Something moves (steam, blinking lamps, a fan, dust in a light shaft, a screen), and every room has one
  thing you remember it by, seen from the door you come in by.
- Light: real darkness between pools of light, warm against cold, lamps the brightest things on screen;
  nothing the player must find or walk on is pure black. Put light where the route goes.
- Check every picture for: black or inside-out faces (wrong winding), z-fighting, stretched or mirrored
  textures, mirrored lettering, floating parts, gaps you can see through, light leaking through walls,
  lightmap smears, parts that cut through each other badly, anything left grey.
- Walk the whole route at eye height in the real game, both states, looking forward AND back: at least
  12 in-game pictures per state before you call it done, and at least four review rounds in which you
  fix what you see.
- Budgets: room <= 60,000 triangles, <= 40 draw calls in any view (SHOT lines print draws: the game's own
  objects add about 20 to 40 on top of yours, so keep your own under about 20 materials), <= 3 real-time
  lights from `lamp` anchors in view at once (they light moving things only).
- Label design ideas "CLAUDE PROPOSAL" in file docstrings. No real-world religious symbols or real
  scripture anywhere (no crosses, no haloed figures); the Crusaders' emblem is the Lit Door (decal
  `emblem_lit_door`). No eyes or eye-like roundels. Icons are never buttons or puzzle pieces.

## Save your work
Keep the room script on disk and runnable at all times (write early, edit often; never hold the room
only in your head). After each milestone (builds; first bake; each review round) append three lines to
`tools/art2/rooms/<id>.notes.md`: what is done, what is next, known problems. If you are cut off, the
next worker resumes from the script and those notes.

## When you finish
Run the final bakes (both states), then save 4 to 6 final in-game pictures (plain cp) to
/mnt/project-files/art/v2/<id>_<what>.png (network mount: list the folder again ten seconds later).
Your final message is your report: what you built and the idea behind it, files written, triangle and
draw-call counts per state, the story flags and camera spots that show it best, how you checked the
collision match, weak spots you know about, and any shared-file diffs you want. Do not use messaging,
memory or scheduling tools. Do not start other agents.
