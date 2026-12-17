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
