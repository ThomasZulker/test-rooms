# How Prime does it: sourced reference

What the engine copies from Metroid Prime 1 and 2, where each fact came from,
and what could NOT be sourced. Nothing here is from memory. Only Prime 1 and
Prime 2 are references (no newer games).

## Sources

- **[DECOMP]** Metroid Prime 1 decompilation, as archived by Software Heritage
  from github.com/AxioDL/metaforce (branch main, revision
  `ac5c30af62ab34595b5037e9b8e476c6ea20a7fd`, visit 2026-10-21). Files read:
  `src/MetroidPrime/Player/CPlayer.cpp` (all), `Cameras/CFirstPersonCamera.cpp`
  (all), `Player/CPlayerOrbit.cpp` (all). GameCube code paths only. Read
  2026-12-17 through a browser; the logic below is restated, not quoted.
- **[P2DATA]** Prime 2's own tuning tables (Tweak* objects), as shipped in the
  property templates of the Python package `retro_data_structures` 0.44.1
  (PyPI). These are the values Prime 2 loads. Units are the game's own (angles
  in degrees, distances in "units"; no source ties a unit to a metre).
- **[P1NAMES]** Prime 1's CTweakPlayer / CTweakPlayerGun / CTweakBall field
  list from `py_randomprime` 1.33.2 (`randomprime/structs/src/ctwk.rs`). Names
  only: Prime 1's numbers live in the game disc and were not found anywhere.
- **[WIKI-JUMP]** wiki.metroidprime.run "Jumping" (read by an earlier thread):
  lift +0.833 units/frame for 14 frames to 11.667, then 0.583 units/frame^2.
  This equals [P2DATA] VerticalJumpAccel 50, MinJumpTime 0.235 and
  GravitationalAccel -35, so the two games share these numbers.
- **[KIRSCH]** Developer statements (Nintendo Life 2022, Kotaku AU 2022,
  Siliconera) relayed by an earlier research pass.

Not reachable on 2026-12-17: github.com/AxioDL/metaforce and
PrimeDecomp/prime (404), git.axiodl.com (502), web.archive.org (blocked),
wiki.metroidprime.run (blocked from the build container).

## Free look (hold R) [DECOMP]

The stick is **not** a rate control. Stick deflection sets a **target angle**
and the view eases toward it. With the stick relaxed the target is zero, so
the view glides back to the horizon by itself.

- target pitch = (up - down) x VerticalFreeLookAngleVel (the maximum pitch
  angle, despite its name). Invert-Y swaps up and down.
- Each tick: step = dt x FreeLookSpeed while the stick is deflected (any look
  axis >= 0.1), else dt x FreeLookSnapSpeed.
  d = clamp(|target - pitch| / 60 degrees, 0, 1);
  pitch moves toward the target by step x (2d - sin(d x pi/2)).
  Full speed when 60 degrees or more away, easing out near the target, no
  overshoot.
- Pressing R seeds the pitch from where the camera already looks: no snap.
- Releasing the stick while R is held: target 0, returns at snap speed.
- Releasing R: free look ends at once; the camera returns level at
  FirstPersonCameraSpeed.
- Holding fire or having any lock-on state zeroes the targets (tweak
  StayInFreeLookWhileFiring false): the view recentres.
- The camera applies the free-look pitch with a second smoothing: per frame
  it turns by min(dt x FreeLookSpeed, FreeLookDampenFactor x remaining angle).
- Horizontal: with FreeLookTurnsPlayer set, the stick turns the body and the
  free-look yaw stays 0.

Values [P2DATA]: FreeLookSpeed 100 deg/s, FreeLookSnapSpeed 200 deg/s,
FreeLookMaxZ (pitch) 70 deg, FreeLookMaxX 100 deg, FreeLookDampenFactor 80,
FreeLookCenteredTime 0.25 s, FreeLookTurnFactor 1.0.

## First-person camera [DECOMP]

- No free look, no lock: yaw is copied instantly; pitch closes at a constant
  angular speed (FirstPersonCameraSpeed).
- Jump: while jump is held, after JumpCameraPitchDownStart seconds the camera
  tilts down, reaching JumpCameraPitchDownAngle after ...Full seconds. Falling
  off a ledge does the same with the Fall... tweaks. Firing during the jump
  start cancels it. Both timers are zeroed in free look.
  Values: [P2DATA] has an unnamed block in the same position as Prime 1's
  fields: 60, 0, 0.1, 4.0, 73, 0.3, 4.0, 73. Read by position that is camera
  speed 60 deg/s, jump start 0.1 s, full 4 s, angle 73 deg, fall start 0.3 s,
  full 4 s, angle 73 deg. **Inferred from field order, not confirmed.**
  **Not in our game.** It was in build v29 with these values and Tom's playtest
  (2026-12-18) rejected it: holding B panned the view down and letting go
  snapped it back. The view no longer moves during a jump or fall.
- Lock-on: the whole rotation toward the target is limited to
  dt x OrbitCameraSpeed until the aim is within dot > 0.9999, then it is rigid.
- Hard landing (fall time > 0.3 s and impact speed at least that of a 30-unit
  drop): camera shake (0.3 s) and 0.75 s without control.
- Camera bob [P2DATA]: extent X 0.07, Y 0.14 units, period 0.39 s, slow-speed
  period scale 0.3, landing spring constant 150, idle view wander radius 0.1,
  gun bob magnitude 0.22.

## Lock-on ("orbit") [DECOMP]

- Hold to lock; releasing the button always breaks the lock.
- Candidates: objects flagged orbitable (scannable in the scan visor), in
  front of the camera, inside the **orbit zone** on screen: an ellipse around
  the screen centre in combat, a box in the scan visor; within
  OrbitMaxTargetDistance (ScanMaxTargetDistance when scanning); elevation
  angle below OrbitUpperAngle / OrbitLowerAngle; horizontal distance > 1.
- Best candidate: the **nearest** with clear line of sight, unless another is
  within OrbitDistanceThreshold of it, in which case the one closer to the
  ideal screen point wins. In the scan visor only screen distance counts.
  The current target is skipped, so pressing lock again cycles targets.
- Pressing lock with no candidate orbits an empty point straight ahead
  (plain strafing).
- After lock the body turns with the camera; once within 1 degree it is
  hard-locked to face the target. If the target then drifts more than
  OrbitHorizAngle off the body's facing, the lock degrades to a point orbit.
- Target dies: the lock becomes a "carcass" orbit around the last point until
  the button is released.
- Too far (>= OrbitMaxLockDistance) drops the lock; closer than 0.5 turns it
  into a point orbit.
- A projectile hit can break the lock and block re-locking for
  OrbitPreventionTime.
- Line of sight is only re-checked for scan targets, grapple points and
  targets in another room: a combat lock survives the target going behind
  cover.

Values [P2DATA]: zone half-extents 180 x 180 px on a 640 x 448 screen
(0.5625 of half-width, 0.80 of half-height); scan zone 126 x 44 px (0.39,
0.20); OrbitMaxTargetDistance 100, OrbitMaxLockDistance 100,
OrbitCloseMin/Normal/Max 27 / 75 / 100, OrbitDistanceThreshold 2,
OrbitCameraSpeed 360 deg/s, OrbitUpper/LowerAngle 70 deg, OrbitHorizAngle
45 deg, OrbitPreventionTime 2 s, OrbitModeTimer 0.2 s.

## Dash [DECOMP constructor defaults, P2DATA]

Only constants were read: dash speed multiplier 1.5, dash duration 0.5 s,
strafe/dash blend 0.45 s; Prime 2: OrbitDash on, tap time 0.3 s, stick
threshold 0.4. **The dash code itself (ComputeDash) was not reachable**, so
trigger rules and exact speeds are not sourced.

## Movement and jump

Values [P2DATA]: ForwardMaxSpeed 16.5 units/s (12.5 in water),
RotationMaxSpeed 2.5 (rad/s), RotationFriction 0.45, GravitationalAccel -35,
FluidGravitationalAccel -10, VerticalJumpAccel 50, AllowedJumpTime 0.2495 s,
MinJumpTime 0.235 s, LedgeFallTime 0.05 s, WaterJumpFactor 0.37, PlayerHeight
2.7, PlayerRadius 0.5, EyeOffset 0.2, StepUpHeight 1.0, StepDownHeight 0.8,
BallRadius 0.7. Max upward speed 11.667 (14.0 with Space Jump) [DECOMP].

**Not sourced:** the jump and ground-movement code (CPlayerDynamics.cpp), so
how acceleration, friction and turning combine, and how early release
shortens a jump, are unknown. The numbers say Prime's jump height is nearly
fixed (minimum 0.235 s of a 0.2495 s lift).

## Scan visor [DECOMP, P2DATA]

- Scanning needs: scan visor, lock button held, a locked scannable target,
  distance < ScanningRange.
- Progress is stored per object as a fraction, and with ScanRetention on it
  is kept when you look away. A finished scan completes at once next time.
- Completion pauses the game (ScanFreezesGame) and holds until the lock is
  released or the target stops being valid.
- Download time: fast 1.0 s, slow 3.0 s (slow is used for bosses).
- ScanDistance 50, ScanMaxTargetDistance 100, ScanLineOfSight on.
- Prime 1 marks scan points orange (normal) or red (mission-critical).
  Prime 2 tints the whole object: red critical, blue other, green scanned.
- Log book: Prime 1 has Pirate Data, Chozo Lore, Creatures, Research,
  Artifacts.

## Damage to the player [DECOMP]

TakeDamage has no knockback and no invincibility window for the standing
player (a 0.5 s immune timer exists but only protects the Morph Ball). It
plays light / medium / heavy hit sounds (over 15, over 30) and rumble.
**Our rule is Tom's, not Prime's:** contact damage on a beat with knockback
and a short invincibility window.

## Weapons [P2DATA]

Power Beam cooldown 0.111 s; missile 30 damage, 15 splash, radius 4.5,
knockback 4; bomb splash 10, radius 3; power bomb 100 / 50 / radius 10;
aim assist 5 deg horizontal and vertical; BombJumpHeight 7.9, BombJumpRadius
1.5; boost: min charge 0.25 s, max 1.0 s, drain 0.33 s, speed step 35.
Suit damage reduction: Varia 10 %.
**Not sourced:** Prime 1 beam damage and enemy health tables, charge time,
pickup lifetime and charge-beam pull range.

## Grapple [DECOMP, P2DATA]

Lock a grapple point (more than 2 units away, clear line of sight) to fire;
the hunter is pulled to the low point of the swing (point minus swing
length), then swings as a pendulum on a fixed period; the stick turns the
swing plane; releasing gives a jump impulse along the swing. A blocked line
of sight breaks it. Prime 2: GrappleDistance 25, beam length 10, swing time
3.3 s, max velocity 23, jump force 13, release time 1.0 s.

Read again on 2026-12-18 for the rework, from the metaforce commit "Implement
CPlayer::UpdateGrappleState" (git.axiodl.com/AxioDL/metaforce, commit
4017f2ac, read through a fetch tool that summarises, so no code is quoted):

- The checks before the line fires: the hunter has the grapple, is not in
  ball form, is not in the scan visor; the lock target is a grapple point;
  the point is more than 2.0 units away measured on the level; a ray from the
  eye to the point hits nothing. **There is no check of the movement state:
  nothing asks whether the hunter is on the ground or in the air.**
- Releasing the button while the line is still going out or pulling just
  breaks it. Releasing while swinging applies the grapple jump, then after
  GrappleReleaseTime the hunter is put in the jump state.
- While swinging, with another grapple point in reach, the line can move on
  to it (the swing's axis is set at right angles to the level direction to
  the new point and the swing timer restarts).
- A blocked line of sight during the swing breaks the line.
- **Not read:** ApplyGrappleForces and ApplyGrappleJump (the swing itself and
  the size and direction of the jump). The swing's amplitude is therefore
  not sourced.

Ours (engine build v31, `engine/player/player.gd`, `T.grapple_*`): LT on a
point within 25 fires the line from the ground or the air, with no jump (Tom,
playtest v29: jumping while locking "just didn't work"). The swing is a
pendulum the engine draws, period 3.3 s from the data above. Everything else
in this paragraph is our pick, because the swing and the jump were not read:

- Length: 10 (the data above) or as much of it as the space allows. Rays
  along the whole swing take the line in until nothing cuts it and the feet
  pass 0.4 m over whatever is under it. So one point gives the same swing
  however you latched: standing, walking off an edge, or late in a jump.
- You are pulled onto the swing at your own distance out from the point (at
  its near end if you are further out), already moving outward. It reaches 12
  degrees further out than where you joined, never less than 50, 65 at most.
- The stick turns the plane. Something in the way (a moving platform) makes
  the line take itself in; it lets go only if that does not help.
- Letting go leaves you with the swing's own speed, topped up to at least
  6.5 m/s along and 5.85 m/s up (13, Prime 2's jump force, split 0.5 and
  0.45), capped at 15 m/s on the level, and not braked in the air. Measured:
  about 5 m of carry in the prologue's breach room wherever you let go.
- A grapple point is only offered to lock-on while the line could fire at it.

## Morph Ball [P2DATA, KIRSCH]

Ball max speed 25, air 10, water 15; ball camera: elevation 30 deg, chase
distance 4, spring constants 10 to 80, transition 0.75 s; three bombs at a
time. Camera design (David Kirsch): a "surface camera" that slides along
surfaces and follows on springs, like a parachute on strings, so it never
snaps. Our towed camera follows that description and is tuned to Tom's
rules. **Not sourced:** the ball movement and camera code.

## Doors and streaming [KIRSCH, earlier research]

The game holds the room you are in and the one you are going to; a door
opens once the room behind it has loaded, and its opening hides the load.
The current room changes when the camera crosses the doorway. Blast shields
take one missile and then behave as a normal door.

## Enemy AI (from metaforce code, relayed by an earlier research pass)

Data-driven state machines: named states with enter / update / exit and
transitions made of AND-ed named triggers, each with one float argument; the
first matching transition wins, one per frame, and each state entry rolls a
fresh random number. Per-enemy data: speed, turn speed, detection range,
height range and angle, min / max attack range, average attack time and
variation, leash radius, player leash radius and time, contact damage, damage
wait time, health, vulnerability per weapon. Hit reactions are a table of
size x weapon x alive/dead giving flinch / knockback / hurled / fall. A team
manager hands out a limited number of melee and ranged attack slots and
spaces attackers in rings.
