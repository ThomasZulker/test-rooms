# Test Rooms

An original first-person exploration game, in the making. You are a lone
hunter in a sealed suit, stranded on a planet whose people were wiped out long
ago, finding a way through its ruins one room at a time: look around, scan
what you find, fight what guards it, and come back later with the tool that
opens the way (ball form and ball bombs for the narrow places, the grapple
line for the gaps, thermal plating for the heat). Rooms hang together through
hatches and stream in and out as you walk, so there are no loading screens
inside an area. It is built with Godot 4.7.2 in GDScript, on the GL
Compatibility renderer and Jolt physics, and it has to run smoothly on a
handheld. What is here now is the engine and a loop of test rooms that
exercises every mechanic; the rooms of the real game are being built on top.

## Running it

You need Godot 4.7.2 (standard build, no .NET).

```sh
godot --headless --import     # once after cloning, and after pulling new art
godot --path .                # the title menu; "Test hub" starts in the test rooms
```

Or open the folder in the Godot editor and press F5. A gamepad is expected;
keyboard and mouse work, and there are touch controls for a phone or tablet.

## Tests

Every system has a headless test that starts a real game and plays it.

```sh
tools/run_tests.sh                 # all of them; exit code 0 only if every check passed
tools/run_tests.sh world player    # just these
godot --headless res://tests/world.tscn    # one, with its full output
```

| test | what it checks |
|---|---|
| `compile` | every script loads without an error; the room data is sound |
| `core` | rooms build, stream in and out, doors, variants, save and load |
| `player` | jumping, turning, free look, lock-on, weapons, scan visor, ball form, damage |
| `entities` | everything a room can place: pickups, blocks, platforms, hazards, water, lifts, the mirror trial |
| `enemies` | each enemy kind: its tell, its attack, what hurts it |
| `cutscene` | scripted scenes: steps, frozen player, skipping |
| `world` | the real rooms: each builds alone, and the test loop is played through with the real controls |

Tests never touch your save or settings. `tests/bench.tscn` is a benchmark,
not a test (see below).

## Folders

```
engine/        the runtime
  game.gd        Game: owns the world, the player and the screens
  world/         rooms: RoomDef, RoomDB, RoomBuilder, WorldLoader (streaming)
  player/        the player, targeting, shots, bombs
  entities/      everything a room can place (doors, pickups, platforms, ...)
  enemies/       the enemy base and the enemy kinds
  ui/            HUD, map, pause
  cutscene.gd    scripted camera scenes
  state.gd, save.gd, tweaks.gd   story state, the save file, every feel number
world/         content: one file per room, world/<area>/<room>.gd
scripts/       shared helpers (meshes, looks, effects, controls, menu);
               scripts/art is the art team's code
assets/        art (assets/art2: models, textures, shaders)
textures/      tiling textures made by tools/gen_textures.py
tests/         the headless tests; tests/lib helpers, tests/rooms* small test worlds
tools/         run_tests.sh, export_room (room layout as JSON for the art tools),
               shots (screenshots of a room), enemy_gallery; tools/art2 is the art pipeline
docs/          the guides
game.tscn      the game; menu.tscn the title menu (the main scene)
```

## Guides

- [docs/ENGINE.md](docs/ENGINE.md): how the engine is put together and how to
  add a room, an entity, a cutscene or a test; the tools; where things from
  the old code went.
- [docs/ENEMIES.md](docs/ENEMIES.md): the enemy base, the AI tables, and each
  enemy kind.

## Benchmark and pictures

```sh
godot res://tests/bench.tscn -- --quick          # fps, frame times, draw calls per room -> user://bench.log
godot res://tools/shots.tscn -- --room=tomb --views="c,0,0,180,0" --out=/tmp/shots
godot --headless res://tools/export_room.tscn -- /tmp/rooms tomb
```

The first two need a real renderer. On a machine with no screen:
`Xvfb :99 -screen 0 1280x720x24 &`, then put `DISPLAY=:99` in front and add
`--rendering-driver opengl3`.

## The handheld

The handheld runs the project straight from a git checkout at
`~/Applications/TestRooms/game`. To update it:

```sh
cd ~/Applications/TestRooms/game
git pull
```

The next start re-imports whatever art changed, so it takes a little longer
once. Saves, settings and logs are not in the checkout (they are in Godot's
user folder, `~/.local/share/godot/app_userdata/Test Rooms/`), so a pull never
touches them.
