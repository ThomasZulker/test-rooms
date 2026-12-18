# Enemies

One page for everyone who touches enemies: room authors (what to spawn and
with which props), the art thread (what each model must look like, where its
origin is, which joints the code drives) and anyone writing a new kind.

All names, numbers and scan texts on this page are **Claude proposals** unless
a line says **[Tom]**. Tom's rules so far: the Skyray is a kamikaze that
bursts on impact and never returns to its roost, with a smooth tell and no
jitter; enemies only come back when their room is reloaded; they drop energy
orbs that a charging beam pulls in.

Code: `engine/enemies/`. Base class `Enemy` (`enemy.gd`), one short script per
kind, `enemy_look.gd` (shared mesh and material helpers), `enemy_shot.gd` (the
slow bolt). Tests: `tests/enemies.tscn` (139 checks). Pictures:
`tools/enemy_gallery.tscn` (needs a real renderer, see its header).

## Rules every kind follows

1. **No damage without a tell.** Damage only comes out of a state that was
   entered through a visible wind-up of at least 0.35 s. During the wind-up the
   kind's own glow ramps from dim to hot (`tell(k)`, k 0..1). Body contact only
   hurts while such a state has set `contact_on`.
2. **Attacks commit.** A dive, lunge or bolt goes to where the hunter was when
   the tell ended. Nothing homes, nothing leads. Sidestepping always works.
3. **A room never dog-piles.** Kinds that shoot share attack slots per room
   (wardens: at most two aiming or firing at once).
4. **Stand still for cutscenes and death.** While `player.cutscene` or
   `player.dead` is set, enemies freeze in place (hit flashes still end).
5. **Enemies are on physics layer 3.** Shots, blasts and lock-on rays hit
   them; the hunter does not stand on them. `solid` kinds (bulwark, warden)
   are on the world layer too, so the hunter cannot walk through them.

## Weapons against them

| Weapon | Hit kind | Damage |
| --- | --- | --- |
| Pulse, Arc, Frost beam | `pulse`, `arc`, `frost` | 1 |
| Ember beam | `ember` | 2 |
| Charged shot | the beam's kind, `Hit.charged` set | beam damage x 4 |
| Missile | `missile` | 3, splash 1.6 m |
| Bomb | `bomb` | 2, blast 1.6 m |

Each kind has a table `vuln` of multipliers per hit kind (not listed = 1,
0 = immune, `charged` multiplies on top, `other` is the default for unknown
kinds). An immune hit shows a grey spark and nothing else. A Frost hit holds
the enemy still for its `freeze_time` (0 = cannot be frozen). `stagger` lists
which hits make it reel and for how long.

## The kinds

Spawn in a room file with `b.spawn("<type>", {props})`. Every kind takes
`home` (default: where it was placed), `scannable`, `scan_name`, `scan_text`,
and any stat below as a prop (`max_hp`, `contact_dmg`, ...).

### Picket Drone (`drone`)

- **Role:** the first target. Teaches lock-on and that glowing means danger.
- **Hit points:** 3. Any weapon, all x1.
- **Body:** sphere, radius 0.7 m. Origin at its centre. Flies.
- **Behaviour:** circles a fixed post (`center`, `radius`, `speed` rad/s,
  `bob` 0.4 m, `phase`). Never chases, never shoots.
- **Tell and attack:** hunter within 3.5 m: the ring spins up and brightens
  for 0.4 s, then contact hurts (10) until the hunter is 5 m away again.
- **Drop:** energy orb, 80 %.
- **Scan:** PICKET DRONE. "Autonomous security unit. It circles a fixed post
  and rams anything that comes close. Thin armor plating: any beam damages it.
  Three solid hits will disable it."

### Scuttler (`scuttler`)

- **Role:** ground pressure in corridors. Teaches sidestepping a charge and
  that ledges are safe.
- **Hit points:** 5. Missile x5 (one missile), everything else x1.
- **Body:** box 1.2 x 0.8 x 1.2 m. Origin 0.4 m above its soles. Walks,
  gravity 35, never walks off a ledge.
- **Behaviour:** patrols `home` +/- `patrol_dir` x `patrol_dist` (default
  4 m) at 2.5 m/s. Sees 10 m, only reacts to a hunter within 2 m of its own
  floor height.
- **Tell and attack:** stops, rears up on its hind feet with the eye strip
  brightening for 0.45 s, then charges at 4.5 m/s. Contact 10. A charge that
  connects ends; it must rear again. Gives up beyond 12 m.
- **Drop:** energy orb, 80 %.
- **Scan:** SCUTTLER. "Ground-dwelling scavenger. It patrols a short beat and
  charges anything that enters its territory, but will not leave solid ground
  to give chase. Soft carapace: five beam hits, or a single missile."

### Skyray (`skyray`)

- **Role:** air threat that punishes standing still. **[Tom]** kamikaze, no
  return to roost, smooth tell.
- **Hit points:** 2. All x1.
- **Body:** sphere, radius 0.6 m. Origin at its centre. Flies.
- **Behaviour:** lazy figure within 1.2 m of its roost. Sees 16 m. Waits at
  least 1.5 s at the roost before it may attack.
- **Tell and attack:** sac and wings glow up and the wings sweep back for
  0.7 s, then it dives at 15 m/s in a straight line to where the hunter was
  (2 m past them) and bursts on whatever it reaches. The burst does 15 within
  2.2 m. No orb when it bursts; shot down before that it drops like the rest.
- **Scan:** SKYRAY. "Volatile airborne organism. Its body sac glows brightly
  and its wings fold back a moment before it dives at prey and ruptures
  explosively on impact. It cannot turn once committed: sidestep when it
  glows. Fragile: two beam hits."

### Bulwark Turret (`bulwark`)

- **Role:** teaches that some things need a specific weapon, and that the
  scan visor tells you which.
- **Hit points:** 6. Missiles only (two). Beams, bombs and everything else 0.
  Cannot be frozen. Shell turns cracked red at half hit points.
- **Body:** box 1.4 x 1.6 x 1.4 m, solid. Origin on the floor. Lock-on and
  scan aim at the head, 1.1 m up.
- **Behaviour:** fixed. Head tracks the hunter within 25 m when it has line of
  sight.
- **Tell and attack:** the eye swells and brightens for 0.5 s, then one bolt
  (12 m/s, 8 damage, no lead). One bolt every 2.2 s; the first comes 1 s after
  it wakes.
- **Drop:** energy orb, 80 %.
- **Scan:** BULWARK TURRET. "Automated emplacement. Its armored shell deflects
  beam fire completely. Weak point: the shell cracks under concussive force.
  Two missile impacts will destroy it. Fires slow energy bolts that can be
  dodged."

### Iconoclast Warden (`warden`)

- **Role:** the faction's foot soldier, the first enemy that fights back like
  a person: holds range, dodges a lock, punishes hugging.
- **Hit points:** 10. Arc x2, everything else x1. Reels 0.7 s from a charged
  shot and 0.9 s from a missile. Frost holds it 1.5 s.
- **Body:** capsule, radius 0.45 m, height 1.9 m, solid. Origin on the floor.
  Aim point 1.3 m up. Walks, gravity 35, never walks off a ledge.
- **Behaviour:** stands guard at `home`, looking slowly left and right. Sees
  20 m in a 140 degree cone, or wakes when hit. Then keeps the hunter between
  5 m (backs off at 3.2 m/s) and 13 m (advances at 3 m/s) and sidesteps at
  3.5 m/s while the hunter holds a lock on it, turning back every 1.4 s.
  Returns to its post after 5 s without sight.
- **Tell and attack 1, burst:** plants its feet, levels the caster, muzzle
  brightens for 0.5 s, then three bolts 0.16 s apart (20 m/s, 8 each, no
  lead). 1.6 s of manoeuvring between bursts. At most two wardens of a room
  aim or fire at once.
- **Tell and attack 2, shove:** hunter within 2.2 m: draws the caster arm back
  and up, glowing, for 0.4 s, then swings. 10 damage and a strong push if the
  hunter is still within 2.6 m and in front (60 degrees each side).
- **Drop:** energy orb, 90 %.
- **Scan:** ICONOCLAST WARDEN. "Foot soldier of the Iconoclast order, in
  armour hammered out as a rough copy of the hunter's own. The muzzle of its
  bolt-caster glows before each burst of three, it sidesteps when it is being
  tracked, and it shoves anything that gets within arm's reach. The
  counterfeit plating does not ground a current: Arc Beam hits do double
  damage, and a charged shot makes it reel."

### Pitmaw (`lurker`)

- **Role:** ambusher. Makes the player read floors and ceilings and use the
  scan visor to find the cap before walking over it.
- **Hit points:** 6. Ember x2, bomb x2, everything else x1. Reels 0.5 s from a
  charged shot, 0.6 s from a missile. Frost holds it 2 s. **Sealed under its
  cap nothing hurts it** and only the scan visor can lock on to it.
- **Body:** sphere, radius 0.45 m (the head). The node is the head; the stalk
  is drawn from it back to `home`, the root in the floor. Prop `ceiling =
  true` roots it in a ceiling instead. Prop `reach` sets the longest strike
  (default 4.5 m from a floor, 7 m from a ceiling).
- **Behaviour:** hidden, with 0.2 m of cap showing. Hunter within 4.5 m along
  the ground (after at least 1 s hidden): rises 1.3 m on its stalk in 0.5 s
  and watches. Keeps striking while the hunter is within 6.5 m; left alone for
  3 s it seals itself in again (0.6 s).
- **Tell and attack:** the head draws back and the throat brightens for
  0.45 s, then it strikes at 16 m/s in a straight line to where the hunter
  was, no farther than its reach or the first wall. Contact 14. After a strike
  it hangs stretched out for 0.4 s (the opening), then draws back at 6 m/s.
- **Drop:** energy orb, 80 %.
- **Scan:** PITMAW. "Ambush predator. It seals itself into rock under an
  armoured cap and waits for footsteps; while the cap is shut no weapon harms
  it. Its throat glows as it coils to strike, and after a miss it hangs
  stretched out for a moment. The neck behind the jaws is soft: Ember Beam
  hits and bomb blasts do double damage."

### Dartwing Flock (`swarm`)

- **Role:** many small targets. Rewards missiles, bombs and charged shots,
  keeps the player moving.
- **Hit points:** one per member. Prop `count` (default 8, 1 to 16). Any hit
  kills the member it lands on; a missile kills every member within 2 m of the
  blast, a bomb within 1.8 m, a charged shot within 1.2 m. Cannot be frozen.
- **Body:** one sphere of radius 0.35 m per member. The node stays at `home`.
  The flock is one lock-on target that aims at its nearest member.
- **Behaviour:** circles its roost. Sees 16 m, or wakes when hit. Then drifts
  at 2.5 m/s to hang 5.5 m short of the hunter and 3 m above their feet, never
  more than 12 m from home. Goes back after 4 s without sight.
- **Tell and attack:** first wave 0.8 s after it turns on the hunter, then
  every 1.4 s, one member and two members alternating. A diver stops, swells
  and turns from grey to bright orange for 0.45 s, then dives at 13 m/s in a
  straight line, carries on 2.5 m past where the hunter was, and climbs back
  at 7 m/s. A dive that touches does 8.
- **Drop:** one roll for an energy orb when the last member dies (80 %).
- **Cost:** one MultiMesh (one draw call) and one loop for the whole flock.
- **Scan:** DARTWING FLOCK. "Colony of small fliers that circle one roost and
  hunt as one. One or two at a time stop, swell and turn bright orange, then
  drop out of the flock in a straight dive and climb back. Each is killed by
  any single hit; a missile or a bomb blast takes several at once."

## Art models

If `res://assets/art2/enemies/<type>.tscn` exists, it replaces the generated
look of that kind. Nothing else has to change. The collision shape, hit
points and behaviour stay the code's.

- **Root:** a `Node3D`. The model faces **-Z**. Its origin is the kind's
  origin as listed under "Body" above (centre for fliers, floor for the
  bulwark and warden, 0.4 m above the soles for the scuttler, head centre for
  the pitmaw).
- **Size:** fit the collision shape listed above; the lock-on reticle and
  shots use that shape, not the mesh.
- **Joints the code drives** (plain `Node3D` children with these names,
  anywhere in the scene; a missing joint is skipped):

| Kind | Joint | What the code does with it |
| --- | --- | --- |
| drone | `Ring` | tumbles it; spins faster as it arms |
| skyray | `WingL`, `WingR` | sweeps them back during the tell (position x 0.9 to 0.6, z 0.1 to 0.45, yaw 0 to 0.6 rad) |
| bulwark | `Head` | yaws it to track the hunter |
| bulwark | `Eye` (under `Head`) | scales it 1.0 to 1.6 during the tell |
| warden | `ArmR` | pitches it: 0 level, 1.5 rad drawn back for the shove |
| lurker | `Head` | aims it along the strike or at the hunter |
| lurker | `Stalk` | 1 m of stalk along -Z; stretched from the head back to the root every tick |

- **Tell:** give the root a method `set_tell(k: float)`; it is called with
  0..1 during every wind-up (0 when the kind calms down). Make the glow
  obvious: the player reads attacks from it.
- **Wounds:** give the root a method `set_hurt(k: float)`; it is called after
  every hit that lands with 0 (whole) to 1 (nearly gone), so the model can
  scorch or crack the way the generated bulwark shell does at half hit points.
- **Animations:** if the scene has an `AnimationPlayer` child, the animation
  with the same name as an AI state is played when that state begins. State
  names per kind: drone `orbit, arm, live`; scuttler `patrol, rear, charge`;
  skyray `roost, windup, dive`; bulwark `watch, charge, fire`; warden `guard,
  alert, fight, aim, burst, wind, shove`; lurker `hidden, emerge, poised,
  coil, lunge, recover, burrow`; swarm `circle, harry`.
- **Hit flash and frost:** every `MeshInstance3D` of the model gets a white
  material override for 0.12 s when hit and a pale one while frozen. Keep
  per-surface materials on the mesh, not in `material_override`, or set the
  override and the code restores it afterwards.
- **Swarm:** `swarm.tscn` gives ONE member: the first `MeshInstance3D` in it
  supplies the mesh (nose along -Z, about 0.9 m span) and material for the
  MultiMesh. Members are tinted per instance from grey to orange, so the
  material needs `vertex_color_use_as_albedo`.
- **Budget:** a room may hold a dozen enemies. Aim for at most 4 draw calls
  and 1,500 triangles per enemy (the generated looks are 3 to 5 draw calls).

## Writing a new kind

A kind is a script that extends `Enemy` and gives three things (see the header
of `engine/enemies/enemy.gd`, and `scuttler.gd` as the shortest full example):

1. `_init()`: stats, `scan_name`, `scan_text`, and `ai(AI, "start_state")`.
2. `_look()`: collision shape (`add_sphere`, `add_box`, `add_capsule`) and the
   generated look (`part(mesh, material)`, `joint(name)`, `own_glow(dim, hot)`
   for the tell).
3. `st_<state>_enter()`, `st_<state>(delta)`, `st_<state>_exit()` for the
   states that need them.

The state table is Prime's shape (docs/PRIME_REFERENCE.md, "Enemy AI"): for
each state a list of transitions `[next_state, trigger, trigger, ...]`, a
trigger being `[name]` or `[name, number]`, `"!name"` for "not". Built in:
`timer, in_range, out_of_range, see, lost_sight, level, hit, hit_charged,
hp_below, random, locked, done, touched, slot`. A kind adds its own by writing
`t_<name>(a: float) -> bool`.

Helpers: `walk(want, delta)` (ground move that stops at ledges and walls and
sets `blocked`), `face(dir, rate, delta)`, `facing()`, `ray(from, to)`,
`shoot(from, dir, speed, dmg, color)`, `tell(k)`, `take_slot()` /
`free_slot()`, `die(drop)`.

Then register it in `Ent.TYPES` (`engine/entities/ent.gd`), add checks to
`tests/enemies.gd`, and add its section to this page.
