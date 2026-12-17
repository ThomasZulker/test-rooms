# Hooks for other threads' files

The art thread does not edit files it does not own. These patches are the few lines the owning
thread needs so that scripted objects load their v2 models (all guarded: without the art files
the old look stays).

`prologue_8dccd65.patch` (against the prologue branch at 8dccd65; apply with `git apply`):

| File | What it does |
|---|---|
| `scripts/prologue/things.gd` | `space()` uses `scripts/art/space2.gd` (Space2: same members as Space, plus `sun_dir`, `spin`, `fall_dir`); `fire()` draws nothing in a room that has art (the room's sidecar has fire anchors at the same spots) |
| `scripts/prologue/console.gd` | body comes from `Art2.load_prop("console" / "console_wall")`; it sets `_art.color` and `_art.used` |
| `scripts/prologue/order_seal.gd` | look comes from `Art2.load_prop("order_seal" / "order_seal_iron")`; `_art.pulse` every frame, `_art.shatter()` when broken (the collar stays on the door) |
| `scripts/crate3d.gd` | look comes from `Art2.load_prop("crate" / "crate_small")`, `_art.burst()` when broken |

Nothing else is needed: `ArtDress.dress(id, root, alarm)` (already called by `rooms3d.gd`) loads
`assets/art2/rooms/<id>[_alarm].glb`, hides unscripted greybox meshes, hangs the gunship and courier
models under the nodes named `Gunship` and `OrderShuttle`, starts the room's effects and sets the
room's air (fog, ambient, glow) from `ArtEnv.preset(id)`.

## Doors (engine thread)

`engine_door.patch` (against `engine/entities/door.gd` as on the engine branch at a6850e6; apply with
`git apply tools/art2/hooks/engine_door.patch`). Ten added lines, nothing removed:

| Where | What it does |
|---|---|
| new member `art` | the door's model, or null |
| end of `_ready()` | `art = ArtDress.door(self)` |
| `hit()`, locked branch | `art.deny()`: the lamps bark red twice |
| `hit()`, wrong weapon branch | `art.refuse()`: the lock dims for a moment |
| top of `_physics_process()` | `art.sync(is_locked(), pending, is_open)` |

`ArtDress.door(door)` (scripts/art/art_dress.gd) asks `Art2.door_prop(a, b)` which model stands between
the two rooms. Today that is `door_cr`, the Crusader portal, for any door with a ship room (`lv_*`) on
either side, and nothing for every other door. With a model: the generated look (frame slab meshes and
the `face` node) is hidden, never freed, so the tweens on the petals and the core keep working unseen;
all collision shapes and all logic stay; the model is added as a child, turned a quarter for axis "x";
and the collision boxes listed in the model's sidecar (`solids`: the stepped jambs and the arch crown
of the porch, which stand in front of the engine's own slab) are added to the door body, so a shot on
the porch counts as a shot on the door, as a shot on the frame slab already does. Without a model, or
when `ArtDress.enabled` is false (every test), it returns null and the door is exactly as before.

The model's script (scripts/art/props/door_cr.gd) does the rest by itself: the leaves slide into the
jambs in the engine's own 0.3 s / 0.25 s with the same cubic easing, the bolts cross the lens when
locked, the lamp ring and the lock take the door colour (blue beam, orange missile, red locked, every
second lamp dark), bands of light climb the ring while `pending`, and two small unshadowed lights a
face (the lamp over the door, the lock's glow) light scripted things only, and only on the faces the
camera can see. It sleeps (`set_process(false)`) whenever nothing is changing.

Rules for a room's own art around a door: the model fills the whole 6 x 6 m hole, 1 m each side of
the door plane (every ship door wall is 1 m thick a side), and is flush with the wall face. A room
may frame the hole (an arch, shafts, a lintel) but leaves the hole itself empty.

Checked in the real game (prologue branch 6e2ddb0 with this patch): hangar door DL1 shut, opening,
open, closing, locked and shot while locked; DL2 (axis "x") from the greybox nave; `tests/doors` and
`tests/pro_bay` pass. Not yet measured on the Flip.

## The nave's main bus (prologue thread)

`nave_power.patch` (against the prologue branch at 6e56f33: `scripts/prologue/art_hook.gd` and
`scripts/prologue/lv_nave_power.gd`; apply with `git apply tools/art2/hooks/nave_power.patch`).

The art nave has its light in two baked layers: what burns on berth power, and the main bus alone.
The game sets the level of the bus per bay, 0 dead to 1 full, with one call:

    ArtDress.zone(room_root, i, level)      # i = NavePower's group 0..10; -1 = every bay

The lamp glass, floor strips, berth windows, light on the walls, halos and dust in the lamp light
all follow that level, bay by bay, with the starter flicker NavePower already computes. The patch:

| Where | What it does |
|---|---|
| `art_hook.gd` | `room_art(id)`: the room has art and the art pass is on. `zone(room_root, i, level)`: forwards to `ArtDress.zone` |
| `NavePower._has_art()` | asks `ArtHook.room_art("lv_nave")` once |
| `NavePower.lamp()` | with art, the lamp stops lighting baked surfaces (`light_cull_mask &= ~2`): it lights scripted things only |
| `NavePower.glow()` | with art, builds nothing (the art has its own lamp glass, strips and berth windows) |
| `NavePower._set_group()` | with art, also calls `ArtHook.zone(get_parent(), i, v)` |

It may be called before the art is loaded (NavePower.commit runs during the room build): the levels
are kept on the room root and applied when the art arrives. Without art, or with `ArtDress.enabled`
false (every test), nothing changes. Any other room can use the same call if it gets a switched
circuit (`bake.build(circuit=...)`, see tools/art2/kit.py `circuit()`).
