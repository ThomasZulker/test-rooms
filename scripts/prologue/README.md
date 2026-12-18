# The prologue (v2)

Everything the opening act needs lives in `scripts/prologue/`. The layouts, set pieces, names and
every line of text here are **Claude proposals** built on Tom's canon; Tom edits. Nothing here may
use a Metroid name on screen (say "ball form", "ball bombs", "grapple line", "thermal plating").

## What happens

Tom's canon: the hero, a bounty hunter, is hired by the Iconoclasts to find a rogue Iconoclast
aboard a Crusader transport; the prologue is a 10+ minute tutorial where every skill gets a
satisfying payoff (Prime 1's frigate is the reference); crates drop energy and missiles; then the
hunter sneaks into a ritual where the Iconoclast leaders meet the forming Moloch (fire and smoke
silhouette, a circle, the head priest), the super weapon is revealed, the hunter is nearly killed
and keeps only the beam and the scan visor.

Claude proposals on top (names from the story bible v2): the Iconoclasts call themselves the
**Order of the Plain Word**; their chaplains are **Readers**, rank and file **Hearers**, the head
priest is **Head Reader Sere**, the handler on the radio is **Warden Oss** (sincere, knows
nothing). The rogue is **Brother Cade**, a Finder, who pulled a burned tablet out of a furnace and
fled to the Crusader troopship **Palmer** (2,000 soldiers in cold sleep) to warn them. He locked
himself in the ship's sanctuary. The Readers aboard cannot get to him; the hunter's contract can.
The Crusader emblem is **the Lit Door**. The weapon is **the Last Word**, a bell the size of a
cathedral tower. The hunter never speaks; the suit's **bounty ledger** is the hunter's only voice.
Enemies aboard are the Order's machines and Readers and vermin from their crates, never Crusaders.

Route in: hangar -> sleepers' nave -> reliquary hold -> undercroft -> the wound (hull breach) ->
sanctuary (Cade; the Readers take him) -> the crossing (reactor; the Thurible, boss).
Route out, on a timer (4:00), ship burning: starboard spine -> nave gallery -> hangar -> gunship.
Then orbit (the Palmer breaks up; the sleeper hold falls away in one piece), then Whitewall, the
Order's citadel: the flue (descent) -> the furnace sanctum (ritual, the fall) -> the seabed.

## Files

| File | What |
| --- | --- |
| `pro_rooms.gd` | Doors, room info (name, area, space boxes, kill_y), story flags, fixed points `PT`. The contract between rooms and the director. |
| `kit.gd` | Architecture kit: floors, walls, door walls, pointed arches and vaults, octagonal corridors, round shafts, rings, ramps, stairs, catwalks, rails, pipes, light strips, lamps, containers. Builds visuals, collision, map boxes, and records `elements` / `anchors` for the art pass. |
| `things.gd` | Gameplay objects, one call each: seals, consoles, log terminals, scan spots, checkpoints, crates, stations, actors, enemies, heat, grapple anchors, breakables, moving set pieces, fires. |
| `rooms/<id>.gd` | One room each: `static func build(rb)`. |
| `lore.gd` | Every logbook text of the prologue, by id. |
| `order_seal.gd`, `console.gd`, `scan_spot.gd`, `checkpoint.gd`, `station.gd`, `actor.gd`, `dyn.gd`, `heat.gd`, `space.gd` | The scripted objects behind `things.gd`. |
| `script.gd` | Every word the player hears or is told: ledger cards, Warden Oss's radio, the fixed lines, the ritual, tutorial tips, notices. Edit text here and nowhere else. |
| `director.gd` | The flow, one Node the game adds from `Game.boot.director`: opening card, tips, radio, the sanctuary scene, the boss entrance, the escape clock, the orbit scene, the ritual, the fall, the waking. Rooms set their own flags; the director sets `lv_met`, `lv_taken`, `lv_escape`, `ba_seen`, `prologue_done`. |
| `screen.gd` | The director's overlay: ledger card, letterbox bars, fades, flashes, big words, the lost-kit list, and the spoken lines of scenes that hide the HUD. In play every spoken line goes on the HUD's own comms box (`director._say`). |
| `boot.gd` | `Boot.boot()` returns the `Game.boot` dictionary of a new game: start room, start point, the full kit, the director. A "New Game" button only needs `Game.boot = load("res://scripts/prologue/boot.gd").boot()`. |
| `rooms/pro_orbit.gd`, `rooms/pro_wake.gd` | Two sets the director uses: the Palmer breaking up over the planet, and a stand-in for the seabed waking room. The director switches to the world's `dc_wake` by itself once that room exists. |
| `tests/pro_*.gd` | Tests. `tests/pro_base.gd` is the harness (real input, real physics). |

## Frames and directions

Ship rooms build from `P.SHIP` and Whitewall rooms from `P.BASTION`; **every position given to the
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
ball bomb jump lifts about 1.2 m. Grapple line: lock on (LT) to an anchor **while in the air**
within 16 m; release LT to let go. Lock range 45 m, cone 0.6 rad (anchors 1.25 rad). Scan: 1 s.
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

Scenes as the director plays them (a frame at each time after the scene's trigger):

```
xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/pro_scene_shots.tscn -- --out=/tmp/sc_X --scene=intro|chapel|boss|orbit|ritual|wake [--art] --times=1,3,5
godot --headless --path . res://tests/pro_director.tscn  # the whole story in stages, scenes at 8x speed
```

The busy moments timed on the device (fights and scenes, where tests/bench.gd only stands and
turns). About five minutes, BENCH lines on stdout and in user://pro_bench.log:

```
godot res://tools/pro_bench.tscn [-- --only=hold,chapel,boss,escape,alarm,orbit,ritual] [--greybox]
```

Screenshot views are world coordinates (ship rooms: x - 400), yaw 0 faces -z, 180 faces +z,
90 faces -x; pitch up is positive. Images are 1280 x 720, `shot_N.png`.

## Things that bit once

- A room's `kill_y` is in **world** coordinates. A room far below y 0 with a small `kill_y` sends
  the player back to the checkpoint every frame.
- `Game.travel()` brings its own fades. Scenes cut under their own black screen, so they use
  `Game.place()` (instant) through the director's `_goto`.
- A grapple swing starts from a raised catwalk stub (`k.launch_stub`): the line latches at the
  length it has when you leave the floor and reels in slowly, so a swing from a level start dips
  under the far edge.
- The contract's sealed rider is not opened in the prologue (story bible: it opens in act 3).

## Code conventions

GDScript, tabs. No `class_name` in prologue scripts: `preload` by path. Typed where cheap. Lambdas
capture locals by value: keep flags in `game.taken` / `game.flag`, not in captured variables.
Room-local logic (an ambush, a lift) is a small scripted Node added to the room, not director code.
