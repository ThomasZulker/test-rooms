# Engine guide

How the game is put together after the engine rework (December 2026), for
anyone adding rooms, entities, enemies, screens or story scripts. Feel values
and their sources are in `engine/tweaks.gd`; how Prime does each thing is in
`docs/PRIME_REFERENCE.md`.

## Layout

```
engine/            the runtime
  game.gd          Game: owns world, player, screens. Game.inst, Game.boot
  state.gd         autoload State: flags, counters, taken things, scans, map
  tweaks.gd        autoload T: every feel number, with its source
  save.gd          SaveGame (one slot, version 2)
  cutscene.gd      Cutscene: scripted camera, subtitles, skip
  world/           RoomDef, RoomDB, RoomBuilder, WorldLoader
  player/          Player, Targeting, shot, bomb
  entities/        Ent (registry), Hit, door, and every placeable thing
  enemies/         enemy base, AI, the enemy kinds
  ui/              hud (hud_visor, hud_plain: its two looks), pause, map, menu,
                   ui_kit (palette, button hints, the look setting)
world/<area>/<room>.gd   content: one file per room
scripts/           shared helpers (Util, Looks, Props, BeamFX, MeshGen, Arm3D,
                   BallModel, Shrine, LoreDB, Controls, Perf) and
                   other threads' code (scripts/art, scripts/prologue)
tests/             headless tests, one scene per system (tests/lib/test_base.gd)
```

Autoloads: `Controls`, `Perf`, `T`, `State`.

## Starting the game

Set `Game.boot`, then change scene to `res://game.tscn`:

```gdscript
Game.boot = {}                              # test hub ("hall"), full kit
Game.boot = {"load": true}                  # continue from the save (the director it names starts again)
Game.boot = {"room": "lv_bay", "pos": Vector3(...), "yaw": 0.0,
             "powers": {"grapple": false},  # overrides of the default kit
             "director": "res://scripts/prologue/director.gd"}
```

The title screen (`menu.tscn`, `engine/ui/menu.gd`) does exactly that:
Continue (only with a save) `{"load": true}`, New Game (only when
`res://scripts/prologue/boot.gd` exists) that script's `boot()`, Test hub `{}`.
Its build tag is the first line of `res://build.txt` when the file is in the
build (the export preset includes it); nothing is shown without it.

A director is a plain `Node` script. It is added under the game (pausable); if
it has a `game` variable it is set. It drives the scripted parts of an act
through the API below. Saves and restore points keep the running director's
script path, so Continue and a death both leave it running. That means a
director must be able to start in the middle of its act with only `State` to
go by, and should connect to `Game.restored` to put its own scene state back
after a death. When its act is over it calls `Game.inst.retire_director()`.

## Game API (`Game.inst`)

| | |
|---|---|
| `world` | the `WorldLoader` |
| `player` | the `Player` |
| `hud` | the HUD (see HUD API) |
| `flag(name)`, `set_flag(name, value := true)` | story flags (same as `State`) |
| `count(name)`, `set_count(name, v)` | story counters, e.g. `"kindling"` 0..5 |
| `travel(room, pos, yaw, label := "", keep_cutscene := false)` | fade, drop all rooms, start there. `keep_cutscene`: `player.cutscene` stays set and no area name is shown (a scene that travels in its middle) |
| `place(room, pos, yaw)` | the same room change at once, with no fade and no change to `player.cutscene` |
| `checkpoint()` | where a FALL puts you back (also done on every room entry). Nothing to do with dying |
| `mark_checkpoint(label := "CHECKPOINT")` | a clear checkpoint: dying returns here, with the world as it is now. Memory only. The label is shown on the HUD (`""` = silent). Put it before a fight, never inside one |
| `restore` | the current restore point: `{room, pos, yaw, player, state, director, kind, label}`, `kind` = `"start"`, `"save"` or `"checkpoint"` |
| `restored(point)` (signal) | after a death, once State, suit and rooms are back and before the picture returns |
| `start_director(script or path)`, `retire_director()`, `director_path()` | swap, end or name the running director |
| `shake(strength, seconds)` | screen shake, 0.1 small .. 0.5 violent |
| `fade(alpha, seconds)` | awaitable black fade |
| `save_game()` | write the save; this spot becomes the restore point |
| `scan_complete(obj)` | called by the player when a scan finishes |
| `player_died()`, `fell_out()` | handled by the engine |
| `current`, `taken`, `flags`, `scanned`, `logbook`, `visited`, `boxes` | old names, forwarded to `State` / `world` |

Dying (v30, after Tom's playtest of v29: "I died, and I'm right back in the
boss battle. I don't like that. That's what the save rooms are for, or at
least checkpoints, like some kind of clear checkpoint"): the screen goes
black, a card says ENERGY DEPLETED and where you are going, and you are put
back at the last restore point. That is the last save station used, the last
`mark_checkpoint()`, or the start of the game, whichever came last. State and
the suit go back to what they were then, every room is rebuilt, and
`restored` fires. A save gives the suit back as saved (stations refill it);
a checkpoint gives full energy and the missiles you had. The boss bar is
taken down. Source for the rule: a save station is "an area to restart from
if she is killed" (metroidwiki.org/wiki/Save_Room); checkpoints are ours,
Prime 1 and 2 have none that we found a source for.

## State (autoload)

`State.flag/set_flag`, `State.count/set_count/add_count`, `State.is_taken(key)`
/ `State.take(key)`, `State.scanned`, `State.scan_progress`, `State.logbook`,
`State.visited`, `State.map_boxes`, signals `flag_changed(name, value)` and
`count_changed(name, value)`. Nodes in group `flag_listeners` get
`on_flag(name, value)`; nodes in group `count_listeners` get
`on_count(name, value)`. Everything in `State` is saved.

## Rooms

One room is one script in `res://world/<area>/<room_id>.gd` that extends
`RoomDef`. The file name is the room id, the folder is its area. There is no
list to edit: `RoomDB` scans the folder.

```gdscript
extends RoomDef

func meta() -> Dictionary:
	return {
		"name": "Landing Hall",
		"bounds": [AABB(Vector3(-23, -1, -23), Vector3(46, 18, 46))],   # world space
		"kill_y": -20.0,
		"spawn": {"pos": Vector3(0, 0.1, 14), "yaw": 0.0},
		"env": "default",                  # preset name or a Dictionary of overrides
		"alarm_flag": "",                  # art: flag that switches the alarm lightmap
		"variants_on": ["ev_sandstorm"],   # rebuild when one of these changes
		"doors": [                         # declare each door once, in either room
			{"id": "D1", "pos": Vector3(-23, 0, 12), "axis": "x", "kind": "beam", "to": "passage"},
			{"id": "D5", "pos": Vector3(23, 0, 16), "axis": "x", "kind": "missile", "to": "descent", "lock": "some_flag"},
		],
	}

func build(b: RoomBuilder) -> void:
	b.shell(AABB(Vector3(-23, 0, -23), Vector3(46, 16, 46)), b.m.floor, b.m.rock, b.m.rock)
	b.box(Vector3(-7, 3, 4), Vector3(2, 6, 2), b.m.metal)
	b.pickup("walkway", Vector3(18, 7, -19.5))
	if b.flag("ev_sandstorm"):
		b.box(...)
```

A door with `"lock"` stays shut until that flag is set. While it is locked
(by its flag or by a lockdown) its scan is "LOCKED HATCH" and says it is
sealed, never that weapon fire opens it; `"lock_text": "..."` on the door
replaces that line with one that hints at what unlocks it.

Door `pos` is the middle of the doorway on the floor, on the shared wall
plane; `axis` is the wall normal (`"x"`: the wall is x = const). Door ids are
global. A door hole is 6 x 6 m, 4 m deep; `b.wall` cuts them out by itself.

### RoomBuilder

| call | what |
|---|---|
| `b.box(center, size, mat, on_map := true, rot_deg := Vector3.ZERO, solid := true)` | static block |
| `b.wall(center, size, mat, extra_holes := [], on_map := true)` | block with door holes cut |
| `b.trim(center, size, mat, rot_deg)` | visual only |
| `b.section(name)` | the boxes after this belong to that part of the room (until the next call; `"main"` before the first) |
| `b.shell(inside_aabb, floor_mat, wall_mat, ceil_mat := null, t := 1.0)` | floor, walls, ceiling |
| `b.light(pos, color, energy, range)` | OmniLight3D (returned) |
| `b.spawn(type, {props})` | any entity (see Entities), returned at once |
| `b.add(node)` | your own node |
| `b.mesh(mesh, material, xform, solid := false)` | your own mesh, optional trimesh collision |
| `b.flag(name)`, `b.count(name)`, `b.taken(key)` | story state for variants |
| `b.defer(func)` | runs when the whole room is in the tree |
| `b.m.rock / floor / metal / sandstone / sand / dark / edge / warm / grid` | shared looks |
| `b.boulder / rib / pipe / block` | merged set dressing (visual only) |
| `b.pickup, breakable, crate, mover, panel, lore, savepoint, gate, elevator, hazard, water, grapple, trigger, drone, crawler, swooper, turret` | short forms of `spawn` |

All `box`/`wall`/`trim` pieces of one material become ONE mesh, and all solid
ones ONE static body, so a whole room is a handful of draw calls. With
`b.section` it is one mesh per section and material: the renderer lights a
mesh with at most 8 lights, so a big room is cut into sections of 12 to 15 m
(see `world/gym/tomb.gd`). The section name is also the tag the art export
gives each box.

Rules for room files:

- `build` runs before the player arrives (neighbouring rooms are built in the
  background, hidden). Do not assume the player is inside; touch only your own
  nodes; do not read other rooms.
- Nothing is in the tree while `build` runs. Use `b.defer` for anything that
  needs the tree. Entities returned by `spawn` can be kept and wired up.
- Use world coordinates. Rooms must not overlap another room's bounds.
- Things that stay used up (pickups, broken blocks, opened seals) take a
  `key`; the builder turns it into `persist_key = "<room>:<key>"`.
- `RoomBuilder.export_spec(room_id)` returns the layout as plain data
  (`boxes` with `c, s, rot, mat, solid, section`; `doors`, `lights`, `spawns`,
  `holes`, `meta`) without creating the room: for art export and tools.

### How rooms stream (WorldLoader, `Game.inst.world`)

Prime's scheme. The current room is live. Every room behind one of its doors
(and of any room in view through an open door) is built in the background, a
few milliseconds per frame, and kept hidden and frozen (`visible = false`,
processing disabled, so no collision and no AI) until its door opens. A door
that is shot before its room is ready flickers and opens when it is. When a
door closes, rooms that are no longer the current room or a neighbour are
freed; that is also when their enemies come back.

`world.current`, `world.rooms`, `world.doors[id]`, `world.is_ready(id)`,
`world.is_active(id)`, `world.room_root(id)`, `world.room_at(pos)`,
`world.reload(id)`, `world.start(id)`, `world.enemies_in(id)`, signal
`room_entered(id, first_time)`, `world.fx` (parent for loose things: shots,
orbs, effects), `world.env`, `world.sun`, `world.set_env_override(dict)`
(temporary look on top of the room's, `{}` clears it: under water).

Rooms whose `variants_on` names a flag or counter that changes are rebuilt:
at once if out of view, otherwise when they next leave view (or call
`world.reload(id)` under a fade).

Environment: `meta.env` picks a preset from `WorldLoader.ENV_PRESETS` or gives
overrides for `ENV_DEFAULT`'s keys (`bg_color, ambient_color, ambient_energy,
fog_color, fog_density, glow_intensity, glow_bloom, glow_threshold, exposure,
sun_color, sun_energy, sun_dir`, plus optional `sky_top, sky_horizon, ground`
for a sky). If `res://scripts/art/art_env.gd` has `static func
preset(room_id) -> Dictionary`, its values win. The look blends over 0.7 s on
room entry. `ArtDress.dress(id, root, alarm)` is called once per room build.

## Entities

Rooms place things with `b.spawn("type", {props})`. `Ent.TYPES` maps type to
script; `Ent.register(type, script_or_path)` adds more, and `spawn` also takes
a script path or `Script`. Props are set on the node as given, with the
shorthands `pos`, `yaw` (radians), `yaw_deg`, `key`.

Contract (duck-typed, all optional):

- `var persist_key := ""`: set by the builder from `key`. Call
  `State.take(persist_key)` when used up; read `State.is_taken(persist_key)`
  in `_ready` to come back in the used state.
- `const ONCE := true`: the builder does not place it at all once taken.
- `var room_id := ""`: set by the builder if present.
- Lock-on and weapons: `is_lockable() -> bool`, `aim_pos() -> Vector3`,
  `hit(dmg: int, kind: String)`, group `"lockable"`. Enemies are also in group
  `"enemies"` and have `dead`. `kind` is a beam name (`pulse, arc, frost,
  ember`), `missile`, `bomb`, or an enemy's own word. During `hit`, the static
  `Hit.pos`, `Hit.dir`, `Hit.charged`, `Hit.source` describe the hit. Deal
  damage with `Hit.deal(target, dmg, kind, pos, dir, charged, source)` or
  `Hit.blast(world3d, center, radius, dmg, kind, source, skip_rids)`.
- Scanning: group `"scannable"`, `scannable: bool`, `scan_name`, `scan_text`,
  optional `lore_id` (LoreDB), `log_cat` (logbook category), `scan_slow`
  (3 s scan), `scan_done()` (called when a scan completes: panels act on it),
  and `is_lockable()` must exist (true while it can be scanned). Optional
  `scan_r` (metres): how far from the scan point a wall may be hit and the
  point still counts as seen, for a big thing whose collision belongs to the
  room (default `T.los_slack`, 0.6 m). A scan marker is only drawn while a
  scan could reach the thing from where the player stands (same test as LT).
- `on_room_active(on: bool)`: the room was shown or hidden.
- Hurting the player: `player.hurt(dmg, from_pos, push := 1.0)` (knockback and
  0.8 s of invincibility, Tom's rule) or `player.drain(per_second, delta)`
  (heat, acid: no knockback). `Util.touching(player, pos, radius)` tests
  contact with the capsule or ball.
- Loose things (shots, orbs, effects) go under `Game.inst.world.fx`
  (`Ent.loose(type, pos, props)`), not under the room.
- Entities build their own look in `_ready` from their props (`size`,
  `color`, ...). Keep meshes low-poly and share materials (static caches).
- Baked room art sits on visual layer 2; entities stay on layer 1.

Types and props (the builder's short forms use exactly these):

| type | props |
|---|---|
| `pickup` | `kind` (`missile`, `energy_tank`, `relic`, or a power name), `flag` (set when taken), `scan_name`, `scan_text`, `scannable`; ONCE |
| `orb` | `amount`, `kind` (`energy`, `missile`); loose, pulled by a charging beam, gone after 6 s |
| `breakable` | `need` (`missile`, `bomb`, `any`, or a beam name), `size`, `color`, `scannable`; ONCE; group `breakables` |
| `crate` | `look` (`crate`, `urn`), `drop` (`""` random, `energy`, `missile`, `none`) |
| `mover` | `a`, `b`, `size`, `period`, `power` (State key; dark and still until set), `scannable`; group `powered` |
| `panel` | `power` (State key it sets when scanned), `scannable`; calls `set_powered(true)` on group `powered` nodes with the same `power` |
| `lore` | `lore_id`, `look` (`stone`, `terminal`) |
| `gate` | `flag`, `open_when`, `size` |
| `elevator` | `dest_room`, `dest_pos`, `dest_yaw`, `label` |
| `savepoint` | (none) refill and save |
| `hazard` | `size`, `kind` (`heat`, `acid`, `lava`, `cold`, `dark`), `dps`, `immune` (power that cancels it; heat defaults to `varia`) |
| `water` | `size`, `current: Vector3`; sets `player.water` while the body centre is inside |
| `lockdown` | `doors: [ids]`, `until` (`"clear"`: all enemies of the room dead, or a flag name), `sets` (flag set when lifted); only holds while the player is in the room |
| `trigger` | `size`, `flag` (set on entry), `once`, `on_enter: Callable` |
| `grapple` | grapple point: `grapple_point() -> Vector3`. LT on it within `T.grapple_range` (25 m) fires the line, standing or in the air; it is only offered to lock-on while the line could fire. Layout: the line is 10 m or as much of that as fits (the swing must pass 0.4 m over everything under it, from 65 degrees before the point to 65 degrees after), so the lowest floor or ledge under the swing sets the line: `line = point height - highest thing under the swing - 2.0`, at most 10. The swing reaches `sin(50 to 65 deg) x line` beyond the point and letting go carries about 5 m more. Two shapes are tested: ledge to ledge at one height over a pit (furnace: point 7.5 m up, 9 m gap) and a walkway 4.6 m above the landing deck (`tests/rooms_ent/eg.gd`: point 6.5 m out and 3.0 m above the eye, 9.3 m gap, line 6.1 m). See `docs/PRIME_REFERENCE.md`, "Grapple" |
| `mirror`, `sunbeam`, `seal` | the sunlight trial pieces |
| `drone`, `scuttler`, `skyray`, `bulwark`, ... | enemies: see `docs/ENEMIES.md` |

Enemy art: if `res://assets/art2/enemies/<kind>.tscn` exists the enemy uses it
as its model instead of its generated one.

## Player (`Game.inst.player`)

Fields other code may read: `yaw`, `pitch`, `cam`, `morphed`, `energy`,
`max_energy`, `missiles`, `max_missiles`, `powers`, `beam`, `BEAMS`, `visor`
(`"combat"`/`"scan"`), `locking`, `lock_target`, `hover_target`, `orbit_on`,
`free_look`, `view_lock`, `charge`, `charging`, `boost`, `grappling`,
`denied_t`, `hurt_t`, `stun_t`, `dead`, `water`, `spawn`, `ball_yaw`.
Writable by scripts: `cutscene` (true: no input), `fire_block_t`.

Grapple (v31): `grappling`, `grapple_len`, `grapple_axis`, `grapple_amp`,
`grapple_t`, `grapple_swing()` (-1 near end, 0 bottom, +1 far end) and
`grapple_rate()` are readable; the swing is drawn by the engine (not by the
physics), so tests can time a release exactly. The line fires the moment LT
locks a point in range, standing or in the air: there is no stepping off or
jumping first. The line itself is drawn each shown frame after the camera
(`_draw_rope`), because the arm cannon rides on the camera.

Feel rules changed in v30 (Tom's playtest of v29): the view never moves by
itself in a jump or fall. Walking reaches full speed at 60% of the stick's
forward travel (`T.walk_full_at`), so turning while walking does not slow you.
Free look reaches 80 degrees (`T.look_max_deg`) at 80% of the stick
(`T.look_full_at`). LT pressed during free look locks a target if one is in
the zone, and only holds the view when none is; LT held with no target keeps
looking for one (`T.lock_seek_every`). The scan visor's pick zone is
`T.scan_zone_x` x `T.scan_zone_y` (0.55 x 0.50, Prime 2's data says
0.39 x 0.20).

Methods: `locked()` and `hovered()` (the lock / candidate target or null:
screens must use these, never the raw fields, because a target can be freed
between a physics tick and the next draw), `eye_pos()`, `body_center()`, `tpos(node)`, `has_power(p)`,
`set_power(p, on, notify := true)`, `hurt(dmg, from, push := 1.0)`,
`drain(per_second, delta)`, `heal(n)`, `add_missiles(n)` (expansion),
`refill_missiles(n)`, `add_energy_tank()`, `bomb_jump()`, `scan_progress()`,
`add_shake(strength, seconds)`, `clear_targets()`, `in_water()`, `wading()`.

Powers: `pulse, arc, frost, ember, charge, missile, morph, bomb, boost, scan,
grapple, varia, deep` (Deep Suit: normal movement under water), `double_jump`.

## HUD API (`Game.inst.hud`)

`engine/ui/hud.gd` (class `Hud`) owns every value, timer and queue of the HUD.
Callers never need to know which look is drawing.

| call | what it does |
|---|---|
| `message(text)` | A line for 3 s (room names, pickups). A different line posted while one is up waits its turn (each gets at least 1 s, at most 3 wait, the oldest is dropped); the same line again just stays up. `msg` is the line posted last, `msg_shown` the one on screen. A line too long for one row is set in two. |
| `tip = "..."` | Lesson line. Stays until set to `""`. |
| `radio(speaker, text, seconds := 4.0)` | Comms box. Calls queue, each line gets its own seconds. A line too long for the box is shown a page at a time within those seconds. `clear_radio()` drops the line showing and the ones waiting. |
| `start_timer(seconds, label := "", on_zero := Callable())` | Countdown that the HUD runs down itself (not while paused). At zero it stays on screen at zero and `on_zero` is called once. `stop_timer()` hides it and forgets the callback. |
| `timer`, `timer_label` | The countdown in seconds (`< 0` hidden). A script with its own clock may write `timer` every frame instead of using `start_timer`. |
| `show_boss(title, who := null)`, `set_boss(fraction)`, `hide_boss()` | Boss bar at the top middle: the name over a bar. With `who` (a node with `hp` and `max_hp`, such as any engine enemy) the bar follows it and takes itself away 1.5 s after it reaches zero or the node is freed. Without `who`, drive it with `set_boss(0..1)` and end it with `hide_boss()`. A pale trail runs down behind each hit. Dying takes it down. `boss_name == ""` means hidden. |
| `warn(text)` | Warning line ("HEAT DAMAGE") while it is called every frame; it holds 0.12 s after the last call, then fades in 0.3 s. |
| `hurt()`, `drain()` | Hit flash; the heat / acid pulse at the screen edge. |
| `alarm = true` | The visor's rim sweeps amber (also while the countdown is up, or the room's `alarm_flag` is set). |
| `show_scan(title, body, category := "", is_new := false)`, `hide_scan()` | The scan result. `Game.scan_complete` calls it; without a category it is looked up in the logbook by title. `scan_title == ""` means closed. |
| `set_look("visor" or "plain")` | Which look draws (next section). Normally only `UiKit` calls it. |

Read-outs follow the player by themselves: energy (`e_total`, `e_full`,
`e_cur`), missiles (`m_cur`, `m_max`), beam (`beam_i`), visor, ball form, lock
and scan marks. Lock and scan marks are drawn at `player.tpos(target)`
(= `aim_pos()`), and only for `player.locked()` / `player.hovered()`, which
are never freed objects.

Power names on screen come from `Player.POWER_NAMES` (through `message()`);
the HUD's own labels are `BALL FORM`, `SCAN VISOR`, `COMBAT VISOR`, beam names
from `Player.BEAMS`. No text is smaller than 16 px at 1280x720.

## HUD looks

The HUD has two looks, both driven by the same `hud.gd` state:

- **visor**: the art team's helmet. `engine/ui/hud_visor.gd` draws it with
  `HudSkin` (`scripts/art/hud_skin.gd`).
- **plain**: flat read-outs drawn in `hud.gd` itself from `UiKit.palette()`
  (`engine/ui/hud_plain.gd` holds the colours).

**How the look is chosen and stored.** `UiKit.hud_plain()` is the player's
choice, kept in the options file (`Controls.settings_file`,
`user://settings.cfg`), section `video`, key `hud_plain` (default false = the
visor). The title entry "Visor: Full / Plain" and the Options row call
`UiKit.choose_hud_plain(on)`, which saves it and switches the running HUD with
`hud.set_look()`. A new HUD reads it in `_ready`. Switching is free: the helmet
layer is built the first time it is wanted and then only shown or hidden.

**Fallback.** `UiKit.art()` returns the `HudSkin` script only when it and
every file in `UiKit.ART_FILES` (atlas, glass, panels, rim pieces, the two
fonts, the two shaders) and `hud_atlas.json` are there. When it returns null,
`set_look("visor")` gives the plain look, `hud_visor.gd` is never loaded, the
visor choice disappears from the title and from Options, and pause, map and
title use `HudPlain`'s colours and the default font. Nothing outside
`engine/ui` names `HudSkin` or `hud_visor.gd`.

**What `hud_visor.gd` needs from `HudSkin`.** Nodes: `glass()` (the one
full-screen shader pass), `frame()` (the rim, with `LedA` / `LedB`),
`element_material()`. Glass uniforms: `damage`, `low_energy`, `scan`, `charge`,
`alarm`, `beam_color`; element uniform: `flicker`. Placement: `begin()`,
`end()`, `on_arc()`, `left_anchor()`. Pieces: `sprite()`, `text()`,
`text_width()`, `font()`, `line()`, `smoke()`, `draw_panel()`, `draw_chip()`,
`draw_gauge()`. Whole read-outs: `draw_energy`, `draw_missiles`, `draw_beam`,
`draw_timer`, `draw_warning`, `draw_message`, `draw_area_name`, `draw_tip`,
`draw_mode`, `draw_radar_frame`, `draw_reticle`, `draw_scan_marker`,
`draw_scan_target`, `draw_scan_panel`. Colours and sizes: `NORMAL`, `TEXT`,
`GOLD`, `WARN`, `DANGER`, `SCAN`, `SHADOW`, `PX_*`, `TANK`, `ENERGY_SEGS`,
`SEG_PITCH`, `BOTTOM`. Drawn in `hud_visor.gd` from the skin's sprites and
colours because the skin has no helper (or ours does more): comms box (dark
plate, pages, time left, lines waiting), range flag beside the lock brackets,
lock brackets and scan zone corners, bombs, radar blips, two-line tips and
messages. The element shader turns anything with alpha over 0.8 white, so
dark plates stay under that.

**How the visor look draws.** The helmet layer has four parts (`energy`,
`weapons`, `fixtures`, `panels`); each keeps its picture until
`hud_visor.gd refresh()` sees that a value it shows has changed or is
animating. Marks on the world (reticle, lock, scan points) are drawn every
frame by `draw_world()`. Text is laid out when it changes, not per frame.

**Adding a HUD element, in both looks.**

1. State in `hud.gd`: a variable (and an API call if other code sets it),
   counted down or filled in `_tick()`. Document it in the table above.
2. Plain look: a `_draw_<thing>()` in `hud.gd`, called from `_paint()`, using
   the `c_*` colours, `f_*` fonts and `z_*` sizes. Cache measured text against
   the string (see `_draw_message`) and clear the cache in `_relayout()`.
3. Visor look: draw it in the paint function of the part it belongs to
   (`_paint_fixtures` if it changes rarely, `_paint_panels` if it comes and
   goes), and add what it shows to that part's keys in `refresh()` (or to
   `live` while it animates), or it will not be painted again.
4. Add it to `tests/ui_shots.gd` (a picture in both looks) and its state to
   `tests/ui.gd`. Look at the pictures: `tools/run_tests.sh ui_shots` only
   checks that they drew.

Cost of the visor look, measured by `tests/ui_shots.gd` (real renderer, part
`cost`, printed as `HUD COST` lines): about 0.2 to 0.7 ms of script a frame and
40 to 100 canvas draw calls, depending on how much is on screen; one
full-screen shader pass (the glass), two while a scan result is up.

## Cutscenes

`Cutscene` (`engine/cutscene.gd`) plays a list of steps with its own camera,
letterbox bars and subtitles. The step format is the one the old
`scripts/cutscene3d.gd` had, so old scene scripts run unchanged.

```gdscript
var cs := Cutscene.new()
add_child(cs)                          # anywhere under the game, e.g. the director
await cs.play([
	{"cam": [Vector3(4, 3, 4), Vector3(0, 1, 0)]},                  # cut: [position, look at]
	{"say": "Hold the line.", "who": "WARDEN", "t": 2.5},           # subtitle, waits t (default 3)
	{"move": [Vector3(-4, 2, 4), Vector3(0, 1, 0)], "t": 2.0},      # glide there over t (default 2)
	{"call": func(): Game.inst.set_flag("door_blown")},             # run code
	{"wait": 0.5},
])
```

or `await Cutscene.run(steps)`, which makes the node and frees it afterwards.
A step may carry several keys: `move` together with `say` glides while the
line shows. While a scene runs, `Game.inst.player.cutscene` is true (no input,
no damage, no pause menu), the HUD is hidden and the scene's `cam` is current;
all three are put back at the end, also if the node is freed in mid-scene.
Holding B for 0.8 s skips: camera moves and lines are dropped, but every
`call` that is left still runs, in order, so the world ends up as the scene
would have left it. Put world changes in `call` steps, not after the `await`,
if they must not be lost to a skip. Readable while it plays: `running`,
`skipped`, `line`, `who`, `cam`; signal `finished`. The scene stops with the
game when it is paused (scan results). Tested by `tests/cutscene.gd`.

## Tuning

All feel values are variables on `T` with a source tag in the comment:
`[P2]` Prime 2's tuning tables, `[P1]` Prime 1 code, `[TOM]` asked for or
approved by Tom, `[PICK]` Claude's choice. `T.TUNABLE` lists the ones on the
pause menu's Tuning page (saved to `T.file`, `user://tweaks.cfg`; tests run on
the defaults and write to their own file).

## Tests

`tests/<name>.gd` extends `TestBase` (`tests/lib/test_base.gd`) and implements
`run()` with awaits. Helpers: `start(boot, rooms_root)`, `frames(n)`,
`seconds(s)`, `until(fn, max_frames)`, `press/release/tap(action)`,
`put(pos, yaw)`, `check(ok, what)`, `near(a, b, tol, what)`, `note(text)`.
Each test starts a real `Game`; tests that are about the engine use the tiny
world in `tests/rooms/` so content edits cannot break them. A test that plays
with the real controls extends `tests/lib/walk_test.gd` instead: `walk_to(p)`,
`jump_to(ledge)`, `turn_to(p)`, `roll_to(p)` and `roll_step(p)` (ball form),
`aim(p)`, `shoot_door(id)`, `ents(room, type)`, and `watch_errors()` with
`errs.errors` / `errs.script_errors` for every engine and script error since
(`tests/world.gd` plays the whole test loop this way). `tests/compile.gd`
loads every script of `engine/`, `world/`, `scripts/`, `tests/lib` and
`tools/` (not `scripts/art`, `scripts/prologue`, `tools/art2`) and runs
`RoomDB.validate()`: a new script that does not compile fails there first. The exit code is
non-zero if any check failed. Run one with
`godot --headless res://tests/<name>.tscn`, all with `tools/run_tests.sh`.

Tests never touch the player's files. `TestBase._ready` points the three
places that write to disk at test files and starts from the defaults:
`SaveGame.path` (`user://test_save.json`), `T.file` (`user://test_tweaks.cfg`)
and `Controls.settings_file` (`user://test_settings.cfg`, which also holds
UiKit's HUD look; `Controls.load_settings()` and `UiKit.reload_settings()`
read it again). Code that saves must go through those three, never a path of
its own.

`tests/ui_shots.gd` renders every HUD and menu state to `/tmp/ui_shots`
(`plain/` and `noart/` beside the visor pictures) when run with a real
renderer: `DISPLAY=:99 godot --rendering-driver opengl3
res://tests/ui_shots.tscn -- visor plain noart`. Headless it only checks that
each state draws.

## Tools

| | |
|---|---|
| `tools/run_tests.sh [names]` | every headless test, or the ones named |
| `godot --headless res://tools/export_room.tscn -- <out_dir> <room_id>[,id...] [flag=true ...]` | a room's greybox as `<out_dir>/<room_id>.json` for the art tools: `boxes` (`pos` centre, `size`, `rot` Euler degrees, `material` name, `section`, `solid`), `doors` (`id`, `pos`, `axis`, `kind`, `from`, `to`, `lock`), `holes`, `lights`, `spawns`, `bounds`, `spawn`. `all` exports every room; flags and `counter=3` pick a variant |
| `godot res://tests/bench.tscn [-- --quick] [--rooms=a,b]` | benchmark: stands in each room, turns 360 degrees, prints `BENCH variant room \| avg_fps p95_ms worst_ms \| cpu_ms gpu_ms \| draws prims \| objects` for five settings variants (`--quick`: only the current settings) and writes `user://bench.log`. Vsync off. A room may name its spot with `"bench": Vector3` in `meta()` |
| `godot res://tools/shots.tscn -- --room=<id>[:flag] --views="c,dx,dz,yaw,pitch;x,y,z,yaw,pitch" --out=<dir>` | PNGs of a room from the given views (degrees; `c` = middle of the room, dropped to the floor) |
| `godot res://tools/enemy_gallery.tscn -- [rest\|tell\|hurt] [out_dir]` | pictures of every enemy kind (see `docs/ENEMIES.md`) |

The bench, the shots and the gallery need the real renderer. On a machine with no screen:
`Xvfb :99 -screen 0 1280x720x24 &` and then
`DISPLAY=:99 godot --rendering-driver opengl3 res://tests/bench.tscn -- --quick`.

## Coming from the old code

| old | new |
|---|---|
| `scripts/rooms3d.gd` `_hall()` | `world/gym/hall.gd` `build(b)` |
| `Rooms.DOORS`, `Rooms.info(id)` | `meta()` of the room; `RoomDB.doors`, `RoomDB.meta(id)` |
| `box(c, s, m.rock)` returning a body | `b.box(c, s, b.m.rock)`; rotation is the `rot_deg` argument |
| `root.add_child(n)` in a builder | `b.add(n)` |
| `g.taken.has(k)`, `g.taken[k] = true` | `State.is_taken(k)`, `State.take(k)` |
| `g.flag(x)` in a builder | `b.flag(x)` |
| `on_gone = func(): g.taken[key] = true` | entity calls `State.take(persist_key)` |
| `get_first_node_in_group("game")` | `Game.inst` |
| `room3d.start_prologue = true` | `Game.boot = {...}` |
| `get_parent().add_child(shot)` | `Game.inst.world.fx.add_child(shot)` |
| `ArtDress.dress(id, root, g.flag("sh_escape"))` | automatic; set `meta.alarm_flag` |
