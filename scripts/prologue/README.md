# The prologue (v3: the silent tutorial)

Everything the opening act needs lives in `scripts/prologue/`. The layouts, set pieces, names and
every line of text here are **Claude proposals** built on Tom's canon; Tom edits. Nothing here may
use a Metroid name on screen (say "ball form", "ball bombs", "grapple line", "thermal plating").

## What happens

TOM'S RULES for this build (playtest of v29 and his notes of 2026-12-18):
- Nobody talks to the player: no radio, no voice, no dialogue box, no narration, not in the boss
  fight either. Scenes are silent. You are not told why you are here.
- It is a tutorial: one idea at a time, a short prompt with the button first, and the game SHOWS
  what to do. One logbook, a few entries, story only. Very few scans.
- The story and faction redo is ON HOLD. Story scenes are kept as plain as possible. The faction
  names are loose placeholders: the text is written by a ship's crew at war, not by a church.
- The plasma walk is scrapped. The three seals of v29 are out of this build (see "Later").

Route in, one lesson a room (reference: Prime 1's frigate, /mnt/project-files/reference/):
hangar (move, scan mode, scan the one terminal, a short scene lights four locks on the hatch, lock
on and fire) -> cryo deck (scan the power console, shoot a door, first small creatures) -> cargo
hold (charged shot on wreckage) -> service crawlway (ball form, one bomb) -> hull breach (the
grapple line, one swing) -> armory (a wall gun that only missiles break, then the save station)
-> reactor (the Core Leech: an easy boss with a health bar).
Route out, on a four minute clock, no prompts: service spine (missile shutter, two creatures,
one swing, ball form, a climb) -> cryo deck gallery -> hangar -> gunship. Then the blast takes the
kit ("... LOST" lines, as Prime does it), the ship breaks up, and you wake on the sea bed with the
beam and the scan visor.

A death comes back to the save station if you used it, and otherwise to a silent checkpoint taken
at the hangar start, on first entering the hold, the breach and the armory, when the wall gun
dies, and at the start of the escape. Never into the boss fight.

## Later (asked for by Tom, not in this build)

- SEALS (Tom, 2026-12-18 03:30Z): "I don't want the seals where they are ... just remove them and
  put a note to add them into the next build for later." Bring them back in a later build,
  somewhere other than the hangar hatch, as targets nobody can miss: a glow that stands apart
  from the wall, shown by a short scene, every one lockable from the floor. (He thought the v29
  seals were part of the wall.)
- The v29 boss (`thurible.gd`, pendulum and vents) is parked for a mid-game boss room.
- The ritual, the citadel rooms and the scene with the rogue are out (in git at `b83e34b`) until
  the story is redone.
- A visible suit downgrade when the kit is lost (arm cannon look): asked of the engine thread.

## Files

| File | What |
| --- | --- |
| `pro_rooms.gd` | Doors, room info (name, area, space boxes, kill_y), story flags, fixed points `PT`. The contract between rooms and the director. |
| `kit.gd` | Architecture kit: floors, walls, door walls, pointed arches and vaults, octagonal corridors, round shafts, rings, ramps, stairs, catwalks, rails, pipes, light strips, lamps, containers. Builds visuals, collision, map boxes, and records `elements` / `anchors` for the art pass. |
| `things.gd` | Gameplay objects, one call each: consoles, log terminals, scan spots, checkpoints, crates, stations, enemies, grapple anchors, breakables, moving set pieces, fires. |
| `rooms/<id>.gd` | One room each: `static func build(rb)`. |
| `lore.gd` | Every logbook text of the prologue, by id. |
| `hatch_lock.gd`, `console.gd`, `scan_spot.gd`, `checkpoint.gd`, `station.gd`, `debris.gd`, `on_dead.gd`, `dyn.gd`, `space.gd`, `leech.gd` (the boss) | The scripted objects behind `things.gd`. |
| `script.gd` | Every word the game can show: the tutorial prompts, the visor's status notes, the list of what is lost. Edit text here and nowhere else. |
| `director.gd` | The flow, one Node the game adds from `Game.boot.director`: the silent opening, the prompts, the scene that lights the locks, the boss's entrance, the escape clock, the ending, the waking. Reads the story from the flags, so it survives a death and a loaded save. |
| `screen.gd` | The director's overlay: letterbox bars, fades, flashes, a status note, the lost-kit list. No spoken lines. |
| `boot.gd` | `Boot.boot()` returns the `Game.boot` dictionary of a new game: start room, start point, the full kit, the director. A "New Game" button only needs `Game.boot = load("res://scripts/prologue/boot.gd").boot()`. |
| `rooms/pro_orbit.gd`, `rooms/pro_wake.gd` | Two sets the director uses: the Palmer breaking up over the planet, and a stand-in for the seabed waking room. The director switches to the world's `dc_wake` by itself once that room exists. |
| `tests/pro_*.gd` | Tests. `tests/pro_base.gd` is the harness (real input, real physics). |

## Frames and directions

Ship rooms build from `P.SHIP`; **every position given to the
kit or to `things.gd` is local to that origin**. Ship: the hangar is at the stern and its mouth
opens aft, +z. The bow is -z. Starboard is +x, port is -x. Player yaw 0 faces -z.

## Doors (do not move them)

Doors are fixed in `pro_rooms.gd` and belong to two rooms each. A door sits on the boundary plane
between two rooms; its opening is 3 m wide and 3.5 m tall in a 6 x 6 m hole. Each room builds its
own wall up to the boundary, 1 m thick, with `k.door_wall(centre, size)`, which cuts the hole for
every door automatically. Example: door at local z = 0, room on the +z side: the wall slab spans
z 0..1 (`k.door_wall(Vector3(0, 4.5, 0.5), Vector3(25, 19, 1.0))`). Leave at least 3 m of clear,
level floor in front of every door and nothing that blocks a shot at it. Dress doors with
`k.portal(door_floor_point, unit_vector_into_room)`.

## Rules that came out of Tom's playtests (tests enforce them)

1. **No lockouts.** A lock flag is set from the side the player comes from and is never cleared.
   A fight may hold doors shut (`door.locked = true`) only while it is running and the player is
   inside its arena, recomputed every physics frame, so being knocked out of the room releases
   it. There is always a way back to the door you came in by (stairs as well as jumps).
2. **Scan markers at eye level.** Anything scannable has `aim_pos()` on the part you would look
   at (the screen, the face), 1.2 to 2.0 m above the floor for terminals.
3. **Nothing attacks you in a doorway.** No enemy starts, patrols or is leashed within 8 m of a
   door, and ambushes start only when the player is well inside (8 m or more from any door).
4. **Never run dry.** Wherever missiles are required, an arms locker (`Th.station`) stands within
   reach of the thing that needs them.
5. **Falls are cheap.** A fall below `kill_y` puts the player back at `player.spawn`; place a
   `Th.checkpoint` on each side of every gap.

## Rooms must not be boxes

Tom's verdict on the last version: "a bunch of squares cobbled together ... boring and way too
open and bland". So: no room is a plain rectangle with flat walls. Each room has one focal set
piece you see on entering, at least one change of level, alcoves or bays along the walls,
something that breaks the long sightline, and a ceiling with shape (vault, ribs, chamfers).
Corridors are 4 to 5 m wide and about 4 m tall. No hall wider than 20 m except the hangar and the
reactor. The ship is a **steel cathedral**: pointed arches, ribbed vaults, buttress frames,
octagonal corridors, round shafts. Light is part of the layout: pools of light and dark, warm
against cold, one strong colour accent per room.

The art pass replaces every static surface with hand-built models at the same parameters, so:

- Build with the kit pieces wherever one fits (they record `elements`). Free shapes: `k.tri`,
  `k.quad`, `k.poly`, `k.obox`, `k.lathe`.
- Cut the room into sections with `k.sec("name")` (about one per 12 to 15 m): each section and
  material becomes one mesh, and a mesh is lit by at most 8 lights. `k.lamp()` lights are baked
  later; keep to about 8 per room. Lights for fires and effects: at most 3 more.
- Leave `k.anchor(kind, pos, dir, note)` wherever something hand-made should go. Kinds: light,
  prop, vista, steam, sparks, screen, banner, emblem_scraped, emblem_painted_over, window, arch.
- Anything that moves, appears, disappears or animates goes under a scripted node (`Th.dyn`,
  `Th.glint`, `Th.fire`, actors, enemies): the art pass hides every mesh that has no scripted node
  between it and the room root.
- Collision: boxes where a box fits; `collide = true` on tris and quads otherwise. Keep walls
  closed (nothing the ball can slip behind) and no sliver triangles on floors.

## The alarm state

Once `lv_escape` is set every ship room is rebuilt with `k.alarm == true`: ship lamps
(`k.lamp(..., true)`) and `k.glow_tag()` strips turn red, and the room should show damage: fires
(`Th.fire`), fallen things to go round or over, sparks. Every room must build and be fully
walkable in both states, and no door may become unreachable.

## Player numbers (engine, unchanged for now)

Walk 7 m/s. Jump: tap about 0.75 m, full hold about 3.4 m high and about 6.4 m far. Capsule 1.8 m
tall, radius 0.4, eye 1.6. Ball form: radius 0.4, 9.5 m/s; tunnels 1.0 to 1.2 m high and wide;
ball bomb jump lifts about 1.2 m. Grapple line (engine v31): lock on (LT) to an anchor
within 25 m, standing or in the air, and the line fires; release LT to jump off. Lock range 45 m, cone 0.6 rad (anchors 1.25 rad). Scan: 1 s.
Knockback 5.5 m/s. Energy 99. Missiles: 3 damage, beam 1, charged beam 4.
Controls: A fire (hold: charge), B jump, Y ball form, X missile, LT lock, RT free aim, D-pad left
scan visor, D-pad up or A back to combat.

## Running things

```
godot --headless --path . --import                       # after adding files
xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/pro_shots.tscn -- --out=/tmp/shots_X --room=lv_bay [--art] "x,y,z,yaw_deg,pitch_deg" ...
xvfb-run -a godot ... res://tools/pro_shots.tscn -- --out=/tmp/shots_X --room=lv_bay:lv_escape "..."     # alarm state
godot --headless --path . res://tests/pro_bay.tscn       # a test (PASS / FAIL lines)
tools/run_tests.sh                                       # every engine and prologue test
```

The whole story in stages, scenes at 8x speed:

```
godot --headless --path . res://tests/pro_director.tscn
```

(v29's `tools/pro_scene_shots` and `tools/pro_bench` drove scenes that no longer exist and were
removed; they are in git at `b83e34b` if a v3 bench is wanted.)

Screenshot views are world coordinates (ship rooms: x - 400), yaw 0 faces -z, 180 faces +z,
90 faces -x; pitch up is positive. Images are 1280 x 720, `shot_N.png`.

## Things that bit once

- A room's `kill_y` is in **world** coordinates. A room far below y 0 with a small `kill_y` sends
  the player back to the checkpoint every frame.
- `Game.travel()` brings its own fades. Scenes cut under their own black screen, so they use
  `Game.place()` (instant) through the director's `_goto`.
- A grapple swing (Tom, 2026-12-18: the anchor must be in view and in reach, no jump): the anchor
  hangs 6.5 m ahead of the launch and 3 m above the eye, and the launch (`k.launch_stub`) stands
  4.6 m above the landing deck, so the whole swing passes over it. Engine v31: the line fires the
  moment the lock takes the anchor (no jump, no stepping off), and the swing is the same however
  you latch (line 6.1 m here). The layout rule is in docs/ENGINE.md, grapple row.
- A test that starts in the reactor must set `start_at`: the middle of that room is the boss.
- `tools/pro_shots.tscn` takes `--take=key,key` for `State.taken` keys (lit locks: `lv_bay:shown`).

## Code conventions

GDScript, tabs. No `class_name` in prologue scripts: `preload` by path. Typed where cheap. Lambdas
capture locals by value: keep flags in `game.taken` / `game.flag`, not in captured variables.
Room-local logic (an ambush, a lift) is a small scripted Node added to the room, not director code.
