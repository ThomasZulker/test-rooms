extends TestBase
## The enemies (docs/ENEMIES.md): every kind is lockable and scannable, takes
## damage by its table, dies cleanly, lands its attack only after its tell,
## and stands still in a cutscene. Plus the kind-specific rules and what a
## room of twelve costs per physics frame.

const BEAMS := ["pulse", "arc", "frost", "ember"]
const ALL_HITS := ["pulse", "arc", "frost", "ember", "missile", "bomb"]
const TOL := 0.02           # one frame of slack on tell times

var p: Player
var root: Node3D
var hz := 60.0

func spawn(type: String, pos: Vector3, props := {}) -> Enemy:
	var e: Enemy = Ent.make(type)
	e.position = pos
	for k in props:
		e.set(k, props[k])
	root.add_child(e)
	return e

## One hit, the way a shot delivers it; returns the hit points it took.
func zap(e: Enemy, dmg: int, kind: String, charged := false) -> int:
	var before: int = e.hp
	Hit.deal(e, dmg, kind, e.aim_pos(), Vector3.FORWARD, charged)
	return before - e.hp

## Stand the hunter somewhere, healthy, looking at a point.
func stand(pos: Vector3, look_at_pos := Vector3.INF) -> void:
	p.energy = p.max_energy
	p.hurt_t = 0.0
	p.stun_t = 0.0
	put(pos, 0.0)
	if look_at_pos.is_finite():
		var to := look_at_pos - (pos + Vector3(0, T.eye, 0))
		p.yaw = atan2(-to.x, -to.z)
		p.pitch = atan2(to.y, Vector2(to.x, to.z).length())

func clear() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	for c in game.world.fx.get_children():
		c.queue_free()
	release_all()
	p.cutscene = false
	await frames(3)

func shots() -> int:
	var n := 0
	for c in game.world.fx.get_children():
		if c.get_script() == Enemy.Shot and not c.is_queued_for_deletion():
			n += 1
	return n

## Lock-on and scan data, through the real target picker (so the collision
## layer and the aim point are checked too). The hunter must face it.
func targetable(type: String, e: Enemy) -> void:
	await frames(3)
	check(e.is_in_group("enemies") and e.is_in_group("lockable") and e.is_in_group("scannable") and e.is_lockable(),
		"%s: in groups enemies / lockable / scannable, and lockable" % type)
	check(Targeting.pick(p, false) == e, "%s: the lock-on picker chooses it" % type)
	check(Targeting.pick(p, true) == e, "%s: so does the scan visor" % type)
	check(e.scannable and e.scan_name != "" and e.scan_text.length() > 60 and e.log_cat == "Creatures",
		"%s: scan data \"%s\" (%d characters, logged under %s)" % [type, e.scan_name, e.scan_text.length(), e.log_cat])

## The damage table: `hurts` maps hit kind -> hit points one hit of 1 takes
## (missile 3, bomb 2 as the weapons deal them); kinds in `immune` take none.
func table(type: String, e: Enemy, hurts: Dictionary, immune: Array) -> void:
	var bad := []
	for k: String in hurts:
		var dmg := 3 if k == "missile" else (2 if k == "bomb" else 1)
		var lost := zap(e, dmg, k)
		if lost != hurts[k]:
			bad.append("%s took %d, want %d" % [k, lost, hurts[k]])
	check(bad.is_empty(), "%s: hurt by %s %s" % [type, ", ".join(hurts.keys()), str(bad) if not bad.is_empty() else ""])
	if immune.is_empty():
		return
	var leaked := []
	for k: String in immune:
		if zap(e, 3, k) != 0 or zap(e, 4, k, true) != 0:
			leaked.append(k)
	check(leaked.is_empty() and not e.dead, "%s: immune to %s %s" % [type, ", ".join(immune), str(leaked) if not leaked.is_empty() else ""])

## Dies on exactly the n-th hit, flags it, leaves the groups, and is freed.
func kills(type: String, e: Enemy, dmg: int, kind: String, n: int) -> void:
	var early := false
	for i in n - 1:
		zap(e, dmg, kind)
		early = early or e.dead
	check(not early and e.hp > 0, "%s: still alive after %d %s hit(s) (%d hp left)" % [type, n - 1, kind, e.hp])
	zap(e, dmg, kind)
	check(e.dead and e.hp <= 0, "%s: hit %d kills it (hp %d, dead %s)" % [type, n, e.hp, e.dead])
	check(not e.is_in_group("enemies") and not e.is_in_group("lockable") and not e.is_in_group("scannable") and not e.is_lockable(),
		"%s: dead, it has left the groups and cannot be locked" % type)
	await frames(2)
	check(not is_instance_valid(e), "%s: and is freed" % type)

## Wait for the hunter to lose energy. tell(): true once the wind-up has begun.
## Returns {hit, lost, after}: after = seconds from the start of the tell to
## the damage (-1: damage came with no tell at all).
func attack(tell: Callable, max_s := 9.0) -> Dictionary:
	var e0: int = p.energy
	var f := 0
	var f_tell := -1
	while f < int(max_s * hz) and p.energy == e0:
		if f_tell < 0 and tell.call():
			f_tell = f
		await get_tree().physics_frame
		f += 1
	return {"hit": p.energy < e0, "lost": e0 - p.energy, "after": (f - f_tell) / hz if f_tell >= 0 else -1.0}

func attack_check(type: String, what: String, r: Dictionary, dmg: int, tell_time: float) -> void:
	check(r.hit and r.lost == dmg, "%s: %s reaches the hunter and costs %d energy (lost %d)" % [type, what, dmg, r.lost])
	check(r.after >= tell_time - TOL and tell_time >= 0.35,
		"%s: no damage before the %.2f s tell is over (it came %.2f s after the tell began)" % [type, tell_time, r.after])

func run() -> void:
	await start({"room": "ta"}, "res://tests/rooms")
	p = game.player
	root = game.world.room_root("ta")
	hz = Engine.physics_ticks_per_second
	await seconds(0.4)
	await drone()
	await scuttler()
	await skyray()
	await bulwark()
	await warden()
	await lurker()
	await swarm()
	await cutscene()
	await looks()
	await cost()

# ---------------------------------------------------------------- drone
func drone() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 3), Vector3(0, 1.5, -3))
	var d := spawn("drone", Vector3(0, 1.5, -3))
	await targetable("drone", d)
	check(d.contact_dmg == 10 and d.max_hp == 3, "drone: 3 hit points, 10 contact damage (the old numbers)")
	d.queue_free()
	var tough := spawn("drone", Vector3(0, 1.5, -3), {"max_hp": 60})
	await frames(2)
	await table("drone", tough, {"pulse": 1, "arc": 1, "frost": 1, "ember": 1, "missile": 3, "bomb": 2}, [])
	check(zap(tough, 4, "pulse", true) == 4, "drone: a charged shot does its four")
	check(tough.frozen_t > 0.0, "drone: a Frost hit freezes it (%.1f s left)" % tough.frozen_t)
	tough.queue_free()
	await kills("drone", spawn("drone", Vector3(0, 1.5, -3)), 1, "pulse", 3)
	# The orb: only once the orb entity exists, so give it a stand-in here.
	var fake := GDScript.new()
	fake.source_code = "extends Node3D\nvar amount := 0\nvar kind := \"\"\n"
	fake.reload()
	Ent.register("orb", fake)
	var rich := spawn("drone", Vector3(0, 1.5, -3), {"drop_chance": 1.0})
	await frames(2)
	zap(rich, 99, "pulse")
	var orbs := game.world.fx.get_children().filter(func(n): return n.get_script() == fake)
	check(orbs.size() == 1 and orbs[0].kind == "energy" and orbs[0].amount in [10, 20] and orbs[0].position.distance_to(Vector3(0, 1.5, -3)) < 0.1,
		"drone: drops an energy orb of 10 or 20 where it died")
	Ent._extra.erase("orb")
	Ent._scripts.erase("orb")
	await clear()

	# Its circle brings it round to the hunter: the ring spins up first, then contact hurts.
	stand(Vector3(-3, 0.05, -2))
	d = spawn("drone", Vector3(3, 1.0, -2), {"center": Vector3(0, 1.0, -2), "radius": 3.0, "speed": 1.2, "bob": 0.0})
	var seen_arm := [false]
	var r := await attack(func():
		seen_arm[0] = seen_arm[0] or d.state == &"arm"
		return seen_arm[0])
	attack_check("drone", "its orbit", r, 10, 0.4)
	check(d.state == &"live" and d.vel.length() > 2.0, "drone: armed, and it reports its speed for lead aim (%.1f m/s)" % d.vel.length())
	await clear()

# ---------------------------------------------------------------- scuttler
func scuttler() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 2), Vector3(0, 0.5, -4))
	var s := spawn("scuttler", Vector3(0, 0.45, -4))
	await targetable("scuttler", s)
	s.queue_free()
	var tough := spawn("scuttler", Vector3(0, 0.45, -4), {"max_hp": 90})
	await frames(2)
	await table("scuttler", tough, {"pulse": 1, "arc": 1, "frost": 1, "ember": 1, "missile": 15, "bomb": 2}, [])
	tough.queue_free()
	await kills("scuttler", spawn("scuttler", Vector3(0, 0.45, -4)), 1, "pulse", 5)
	await kills("scuttler (missile)", spawn("scuttler", Vector3(0, 0.45, -4)), 3, "missile", 1)
	await clear()

	stand(Vector3(0, 0.05, -1))
	s = spawn("scuttler", Vector3(0, 0.45, -7), {"patrol_dir": Vector3(1, 0, 0), "patrol_dist": 1.5})
	var r := await attack(func(): return s.state == &"rear" or s.state == &"charge")
	attack_check("scuttler", "its charge", r, 10, 0.45)
	await frames(2)
	check(s.state == &"patrol", "scuttler: a charge that lands is over; it must rear again (state %s)" % s.state)
	await clear()

	# On the 0.8 m block it keeps to the top: no walking off the ledge.
	stand(Vector3(8, 0.05, 8))
	s = spawn("scuttler", Vector3(-5, 1.3, 0), {"patrol_dir": Vector3(1, 0, 0), "patrol_dist": 4.0})
	var low := INF
	var x0 := INF
	var x1 := -INF
	for i in int(4.0 * hz):
		await get_tree().physics_frame
		if i > 30:
			low = minf(low, s.global_position.y)
			x0 = minf(x0, s.global_position.x)
			x1 = maxf(x1, s.global_position.x)
	check(low > 1.0 and x1 - x0 > 0.3, "scuttler: patrols the block top and never walks off it (lowest y %.2f, walked %.2f m)" % [low, x1 - x0])
	await clear()

# ---------------------------------------------------------------- skyray
func skyray() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 3), Vector3(0, 3.0, -4))
	var s := spawn("skyray", Vector3(0, 3.0, -4))
	await targetable("skyray", s)
	s.queue_free()
	var tough := spawn("skyray", Vector3(0, 3.0, -4), {"max_hp": 60})
	await frames(2)
	await table("skyray", tough, {"pulse": 1, "arc": 1, "frost": 1, "ember": 1, "missile": 3, "bomb": 2}, [])
	tough.queue_free()
	await kills("skyray", spawn("skyray", Vector3(0, 3.0, -4)), 1, "pulse", 2)
	await clear()

	# The dive lands on a hunter who stands still.
	stand(Vector3(0, 0.05, 2))
	s = spawn("skyray", Vector3(0, 4.0, -6))
	var r := await attack(func(): return is_instance_valid(s) and s.state != &"roost")
	attack_check("skyray", "its dive", r, 15, 0.7)
	check(not is_instance_valid(s) or (s.dead and not s.is_in_group("enemies")), "skyray: it burst on impact (dead, out of the groups)")
	await frames(2)
	check(not is_instance_valid(s), "skyray: and is gone")
	await clear()

	# Sidestep once it has committed: it bursts on the floor and never goes back to roost.
	stand(Vector3(0, 0.05, 2))
	s = spawn("skyray", Vector3(0, 4.0, -6))
	check(await until(func(): return s.state == &"dive", 400), "skyray: glows up, then dives")
	put(Vector3(7, 0.05, 2))
	var went_home := false
	var last := s.global_position
	while is_instance_valid(s) and not s.dead:
		last = s.global_position
		went_home = went_home or s.state == &"roost"
		await get_tree().physics_frame
	await frames(2)
	check(not is_instance_valid(s) and not went_home and last.y < 1.6 and last.distance_to(Vector3(0, 0.95, 2)) < 2.5,
		"skyray: a miss bursts where the hunter was (%.1f, %.1f, %.1f); it does not return to roost" % [last.x, last.y, last.z])
	check(p.energy == p.max_energy, "skyray: the sidestep costs nothing")
	await clear()

# ---------------------------------------------------------------- bulwark
func bulwark() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 3), Vector3(0, 1.1, -5))
	var b := spawn("bulwark", Vector3(0, 0, -5))
	await targetable("bulwark", b)
	await table("bulwark", b, {"missile": 3}, ["pulse", "arc", "frost", "ember", "bomb"])
	check(b.frozen_t <= 0.0 and b.hp == 3, "bulwark: beams, bombs and Frost do nothing; one missile took half its 6 hp")
	b.queue_free()
	await kills("bulwark", spawn("bulwark", Vector3(0, 0, -5)), 3, "missile", 2)
	await clear()

	# With the real weapons: locked beam shots bounce off, two missiles finish it.
	p.cutscene = false
	stand(Vector3(0, 0.05, 3), Vector3(0, 1.1, -5))
	b = spawn("bulwark", Vector3(0, 0, -5))
	b.set_physics_process(false)       # this part is about being shot, not shooting
	await frames(3)
	press("lock")
	await frames(3)
	check(p.lock_target == b, "bulwark: LT locks on to it")
	for i in 3:
		await tap("fire")
		await seconds(0.3)
	check(is_instance_valid(b) and b.hp == 6, "bulwark: three locked beam shots do nothing (hp %d)" % (b.hp if is_instance_valid(b) else -1))
	for i in 2:
		await tap("missile")
		await seconds(0.6)
	release("lock")
	await frames(3)
	check(not is_instance_valid(b), "bulwark: two real missiles destroy it")
	await clear()

	stand(Vector3(0, 0.05, 3))
	b = spawn("bulwark", Vector3(0, 0, -5))
	var r := await attack(func(): return b.state == &"charge" or b.state == &"fire")
	attack_check("bulwark", "its bolt", r, 8, 0.5)
	await clear()

# ---------------------------------------------------------------- warden
func warden() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 3), Vector3(0, 1.3, -5))
	var w := spawn("warden", Vector3(0, 0, -5))
	await targetable("warden", w)
	w.queue_free()
	var tough := spawn("warden", Vector3(0, 0, -5), {"max_hp": 90})
	await frames(2)
	await table("warden", tough, {"pulse": 1, "arc": 2, "frost": 1, "ember": 1, "missile": 3, "bomb": 2}, [])
	tough.frozen_t = 0.0
	tough.stagger_t = 0.0
	zap(tough, 1, "pulse")
	check(tough.stagger_t <= 0.0, "warden: a plain shot does not stagger it")
	zap(tough, 4, "pulse", true)
	check(tough.stagger_t > 0.5, "warden: a charged shot does (%.1f s)" % tough.stagger_t)
	tough.queue_free()
	await kills("warden", spawn("warden", Vector3(0, 0, -5)), 1, "pulse", 10)
	await clear()

	# Burst fire at a hunter in the open.
	stand(Vector3(0, 0.05, 3))
	w = spawn("warden", Vector3(0, 0, -7), {"yaw": PI})
	w.rotation.y = PI               # facing the hunter
	var r := await attack(func(): return w.state == &"aim" or w.state == &"burst")
	attack_check("warden", "its burst", r, 8, 0.5)
	check(shots() >= 1 or w.state == &"burst", "warden: it fires bolts")

	# Sidestep while locked on; staggered by a charged shot.
	stand(Vector3(0, 0.05, 3), w.aim_pos())
	p.hurt_t = 99.0
	await until(func(): return w.state == &"fight", 300)
	var a0 := w.global_position
	await seconds(0.8)
	var unlocked := Vector2(w.global_position.x - a0.x, w.global_position.z - a0.z).length()
	press("lock")
	await frames(3)
	check(p.lock_target == w, "warden: LT locks on to it")
	a0 = w.global_position
	var side := 0.0
	for i in int(1.2 * hz):
		await get_tree().physics_frame
		side = maxf(side, absf(w.global_position.x - a0.x))
	release("lock")
	check(side > 1.0 and unlocked < 0.5, "warden: it sidesteps while locked on (%.1f m), and holds its ground otherwise (%.1f m)" % [side, unlocked])
	await until(func(): return w.state == &"aim", 400)
	Hit.deal(w, 4, "pulse", w.aim_pos(), Vector3.FORWARD, true)
	var n0 := shots()
	await seconds(0.6)
	check(w.stagger_t > 0.0 and shots() <= n0, "warden: a charged shot during its wind-up makes it reel and the burst does not come")
	await until(func(): return w.stagger_t <= 0.0, 120)
	check(w.state == &"fight", "warden: after reeling it goes back to manoeuvring (state %s)" % w.state)

	# Backs off when the hunter closes in.
	put(w.global_position + Vector3(0, 0.05, 3.5))
	await frames(2)
	var d0 := w.pl_dist
	await seconds(0.8)
	check(w.pl_dist > d0 + 0.8, "warden: it backs off from a hunter at 3.5 m (%.1f m -> %.1f m)" % [d0, w.pl_dist])
	await clear()

	# Shove: walk right up to it.
	stand(Vector3(0, 0.05, 0.5), Vector3(0, 1.6, -4))
	w = spawn("warden", Vector3(0, 0, -4))
	w.rotation.y = PI
	press("move_forward")
	r = await attack(func(): return w.state == &"wind" or w.state == &"shove")
	release("move_forward")
	check(w.state == &"shove", "warden: adjacent, it winds up and shoves (state %s)" % w.state)
	attack_check("warden", "its shove", r, 10, 0.4)
	await frames(2)
	check(Vector2(p.velocity.x, p.velocity.z).length() > T.knockback * 1.2, "warden: the shove throws the hunter back harder than a normal hit (%.1f m/s)" % Vector2(p.velocity.x, p.velocity.z).length())
	await clear()

	# Attack slots: of three wardens, at most two aim or fire at a time.
	stand(Vector3(0, 0.05, 3))
	p.hurt_t = 99.0
	var squad: Array[Enemy] = []
	for x: float in [-4.0, 0.0, 4.0]:
		var e := spawn("warden", Vector3(x, 0, -8))
		e.rotation.y = PI
		squad.append(e)
	var most := 0
	var fired := {}
	for i in int(7.0 * hz):
		await get_tree().physics_frame
		var busy := 0
		for e in squad:
			if e.state == &"aim" or e.state == &"burst":
				busy += 1
				fired[e] = true
		most = maxi(most, busy)
	check(most == 2 and fired.size() == 3, "warden: three in a room take turns: at most 2 aim or fire at once (saw %d), and all %d got a turn" % [most, fired.size()])
	await clear()

# ---------------------------------------------------------------- lurker
func lurker() -> void:
	# Hidden: sealed, no lock, no damage. Only the Scan Visor picks it out.
	stand(Vector3(0, 0.05, 5), Vector3(0, 0.1, -4))
	var l := spawn("lurker", Vector3(0, 0, -4))
	await seconds(0.5)
	check(l.state == &"hidden" and not l.exposed, "lurker: waits hidden while the hunter is 9 m away")
	# Look straight at the cap and hold the view there (out of a cutscene the
	# pitch levels itself, and the cap on the floor leaves the scan box).
	p.cutscene = true
	stand(Vector3(0, 0.05, 5), l.aim_pos())
	await frames(3)
	check(l.aim_pos().y > 0.0 and l.aim_pos().y < 0.2, "lurker: hidden, its aim point is on the part of the cap above the floor (y %.2f)" % l.aim_pos().y)
	check(not l.is_lockable() and Targeting.pick(p, false) == null, "lurker: hidden, the Combat Visor cannot lock on to it")
	p.visor = "scan"
	await frames(2)
	check(l.is_lockable() and Targeting.pick(p, true) == l, "lurker: the Scan Visor still finds it")
	p.visor = "combat"
	p.cutscene = false
	var leaked := []
	for k: String in ALL_HITS:
		if zap(l, 3, k) != 0 or zap(l, 4, k, true) != 0:
			leaked.append(k)
	check(leaked.is_empty() and l.hp == l.max_hp, "lurker: hidden, nothing hurts it (tried %s) %s" % [", ".join(ALL_HITS), str(leaked) if not leaked.is_empty() else ""])

	# Walk past: it comes out, coils, strikes.
	stand(Vector3(2.5, 0.05, -2.5), l.home + Vector3(0, 1.3, 0))
	var r := await attack(func(): return l.state == &"coil" or l.state == &"lunge")
	attack_check("lurker", "its strike", r, 14, 0.45)
	check(l.exposed, "lurker: it is out of its cap")

	# Out: lockable, scannable, hurt by its table.
	p.hurt_t = 99.0
	stand(Vector3(2.5, 0.05, -2.5), l.aim_pos())
	p.hurt_t = 99.0
	await until(func(): return l.state == &"poised", 300)
	stand(Vector3(2.5, 0.05, -2.5), l.aim_pos())
	p.hurt_t = 99.0
	p.cutscene = true
	await targetable("lurker", l)
	l.queue_free()
	var tough := spawn("lurker", Vector3(0, 0, -4), {"max_hp": 90})
	p.cutscene = false
	await until(func(): return tough.exposed, 300)
	p.cutscene = true
	await table("lurker", tough, {"pulse": 1, "arc": 1, "frost": 1, "ember": 2, "missile": 3, "bomb": 4}, [])
	tough.queue_free()
	p.cutscene = false
	l = spawn("lurker", Vector3(0, 0, -4))
	await until(func(): return l.exposed, 300)
	await kills("lurker", l, 1, "pulse", 6)
	await clear()

	# Left alone it seals itself in again.
	stand(Vector3(2.5, 0.05, -2.5))
	p.hurt_t = 99.0
	l = spawn("lurker", Vector3(0, 0, -4))
	await until(func(): return l.exposed, 300)
	put(Vector3(8, 0.05, 6))
	check(await until(func(): return l.state == &"hidden", 600), "lurker: with nobody near it goes back under its cap")
	check(zap(l, 3, "missile") == 0, "lurker: and is safe from harm again")
	await clear()

	# From the ceiling (8 m up) it strikes downward.
	stand(Vector3(-6, 0.05, -5))
	l = spawn("lurker", Vector3(-7, 8, -6), {"ceiling": true})
	r = await attack(func(): return l.state == &"coil" or l.state == &"lunge")
	attack_check("lurker (ceiling)", "its strike", r, 14, 0.45)
	await clear()

# ---------------------------------------------------------------- swarm
func swarm() -> void:
	p.cutscene = true
	var s := spawn("swarm", Vector3(0, 3.0, -4))
	await frames(2)
	stand(Vector3(0, 0.05, 4), s.aim_pos())
	await targetable("swarm", s)
	# The flock notes its nearest member as it flies, and it does nothing in a
	# cutscene: let it fly a moment (blind, so it keeps circling) before asking.
	s.sense_range = 0.0
	p.cutscene = false
	await frames(4)
	p.cutscene = true
	check(s.state == &"circle", "swarm: blind, it keeps circling")
	var nearest := INF
	for i in s.n:
		nearest = minf(nearest, s.member_pos(i).distance_to(p.body_center()))
	near(s.aim_pos().distance_to(p.body_center()), nearest, 1.01, "swarm: it aims at its nearest member")
	check(s.n == 8 and s.hp == 8, "swarm: eight members by default")
	var flock := s.find_children("*", "MultiMeshInstance3D", true, false)
	var others := s.find_children("*", "MeshInstance3D", true, false) + s.find_children("*", "Light3D", true, false)
	check(flock.size() == 1 and others.is_empty() and flock[0].multimesh.instance_count == 8,
		"swarm: all members are ONE MultiMesh (one draw call), with no lights")

	# Any single hit kills exactly one member.
	var ok := true
	for k: String in BEAMS:
		var n0: int = s.n
		Hit.deal(s, 1, k, s.aim_pos(), Vector3.FORWARD)
		ok = ok and s.n == n0 - 1
	check(ok and s.n == 4 and flock[0].multimesh.visible_instance_count == 4, "swarm: one beam hit of any kind kills one member (4 hits, %d left)" % s.n)
	s.queue_free()

	# A blast takes several: a bomb where three members are, through Hit.blast.
	s = spawn("swarm", Vector3(0, 3.0, -4))
	await frames(2)
	for i in 3:
		s._pos[i] = Vector3(0.3 * i, 1.0, 2.0)
		s._shapes[i].position = s._pos[i]
	await frames(2)
	Hit.blast(root.get_world_3d(), s.global_position + Vector3(0.3, 1.0, 2.0), 1.6, 2, "bomb")
	check(s.n <= 5 and s.n >= 1, "swarm: a bomb blast kills the members near it (%d of 8 left)" % s.n)
	s.queue_free()

	# One by one until it is empty.
	s = spawn("swarm", Vector3(0, 3.0, -4), {"count": 6})
	await frames(2)
	var steps := []
	for i in 6:
		check(not s.dead, "swarm: alive with %d member(s)" % s.n) if i == 5 else null
		Hit.deal(s, 1, "pulse", s.aim_pos(), Vector3.FORWARD)
		steps.append(s.n)
	check(steps == [5, 4, 3, 2, 1, 0], "swarm: six hits empty a flock of six, one each %s" % str(steps))
	check(s.dead and not s.is_in_group("enemies") and not s.is_lockable(), "swarm: empty, it is dead and out of the groups")
	await frames(2)
	check(not is_instance_valid(s), "swarm: and is freed")
	await clear()

	# With the real beam: lock on and fire.
	stand(Vector3(0, 0.05, 4), Vector3(0, 3.0, -2))
	s = spawn("swarm", Vector3(0, 3.0, -2))
	s.sense_range = 0.0                 # keep it circling for this part
	await frames(5)
	press("lock")
	await frames(3)
	check(p.lock_target == s, "swarm: LT locks on to the flock")
	for i in 4:
		await tap("fire")
		await seconds(0.3)
	release("lock")
	check(s.n <= 6, "swarm: locked beam shots pick members off (%d of 8 left after 4 shots)" % s.n)
	await clear()

	# Dives: a member swells and brightens, then dives.
	stand(Vector3(0, 0.05, 4))
	s = spawn("swarm", Vector3(0, 3.0, -3))
	var most := [0]
	var r := await attack(func():
		most[0] = maxi(most[0], s.divers())
		return s.divers() > 0)
	attack_check("swarm", "a diving member", r, 8, 0.45)
	p.hurt_t = 99.0
	for i in int(6.0 * hz):
		await get_tree().physics_frame
		most[0] = maxi(most[0], s.divers())
	check(most[0] == 2 and s.n == 8, "swarm: members peel off in ones and twos (most at once: %d) and climb back (%d left)" % [most[0], s.n])
	await clear()

# ---------------------------------------------------------------- cutscene
func cutscene() -> void:
	stand(Vector3(0, 0.05, 2))
	p.cutscene = true
	var all := {
		"drone": spawn("drone", Vector3(1.5, 1.0, 2), {"radius": 1.0, "speed": 1.0}),
		"scuttler": spawn("scuttler", Vector3(-3, 0.45, 0)),
		"skyray": spawn("skyray", Vector3(0, 4, -5)),
		"bulwark": spawn("bulwark", Vector3(4, 0, -4)),
		"warden": spawn("warden", Vector3(-4, 0, -5)),
		"lurker": spawn("lurker", Vector3(0, 0, 0)),
		"swarm": spawn("swarm", Vector3(3, 3, -2)),
	}
	all.warden.rotation.y = PI
	await frames(3)
	var was := {}
	for k: String in all:
		was[k] = [all[k].state, all[k].aim_pos()]
	await seconds(3.0)
	var moved := []
	for k: String in all:
		var e: Enemy = all[k]
		if e.state != was[k][0] or e.aim_pos().distance_to(was[k][1]) > 0.001 or e.state_t > 0.0:
			moved.append(k)
	check(moved.is_empty(), "cutscene: for 3 s no enemy moves or changes state %s" % (str(moved) if not moved.is_empty() else ""))
	check(shots() == 0 and p.energy == p.max_energy and all.swarm.divers() == 0, "cutscene: nothing is fired, nothing dives, no energy is lost")
	p.cutscene = false
	p.dead = true                       # the hunter is down: same rule
	await seconds(2.0)
	moved.clear()
	for k: String in all:
		if all[k].state != was[k][0] or all[k].state_t > 0.0:
			moved.append(k)
	check(moved.is_empty() and shots() == 0, "hunter down: they hold still too %s" % (str(moved) if not moved.is_empty() else ""))
	p.dead = false
	await seconds(3.0)
	var woke := 0
	for k: String in all:
		if not is_instance_valid(all[k]) or all[k].state != was[k][0]:
			woke += 1
	check(woke >= 5 and p.energy < p.max_energy, "cutscene over: they act again (%d of 7 changed state, energy %d)" % [woke, p.energy])
	await clear()

# ---------------------------------------------------------------- looks
func looks() -> void:
	p.cutscene = true
	stand(Vector3(0, 0.05, 8))
	var bad := []
	var report := []
	for type: String in ["drone", "scuttler", "skyray", "bulwark", "warden", "lurker", "swarm"]:
		var e := spawn(type, Vector3(0, 2, -3))
		await frames(1)
		var lights := e.find_children("*", "Light3D", true, false)
		var meshes := e.find_children("*", "GeometryInstance3D", true, false)
		var tris := 0
		for l: Light3D in lights:
			if l.shadow_enabled or not (l is OmniLight3D) or l.omni_range > 5.0:
				bad.append(type + ": light")
		for g: GeometryInstance3D in meshes:
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				bad.append(type + ": casts a shadow")
			var m: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh
			if not (m is ArrayMesh):
				bad.append(type + ": " + m.get_class())
			var faces := m.get_faces().size() / 3
			tris += faces * (g.multimesh.instance_count if g is MultiMeshInstance3D else 1)
		if lights.size() > 1 or (type == "swarm" and lights.size() > 0) or meshes.is_empty():
			bad.append(type + ": %d lights, %d meshes" % [lights.size(), meshes.size()])
		report.append("%s %d tris in %d draws" % [type, tris, meshes.size()])
		e.queue_free()
	check(bad.is_empty(), "looks: generated low-poly meshes, no shadows, at most one small light %s" % (str(bad) if not bad.is_empty() else ""))
	note(", ".join(report))
	# The art team's model replaces the generated one when its scene exists.
	var model := Node3D.new()
	var joints := {}
	for jn: String in ["Head", "Ring"]:
		joints[jn] = Node3D.new()
		joints[jn].name = jn
		model.add_child(joints[jn])
		joints[jn].owner = model
	var skin := MeshInstance3D.new()
	skin.name = "Skin"
	skin.mesh = EnemyLook.mesh("test_skin", func(st: SurfaceTool): EnemyLook.box(st, Vector3.ZERO, Vector3.ONE))
	joints["Head"].add_child(skin)
	skin.owner = model
	var scene := PackedScene.new()
	scene.pack(model)
	model.free()
	Enemy._art["bulwark"] = scene
	Enemy._art["drone"] = scene
	var b := spawn("bulwark", Vector3(0, 0, -3))
	var d := spawn("drone", Vector3(3, 2, -3))
	await frames(1)
	check(b.art != null and not b.look.visible and b._head == b.art.get_node("Head"),
		"looks: an art scene for the kind replaces the generated model, and its named joints are driven")
	check(d.art != null and d._ring == d.art.get_node("Ring") and d.find_children("*", "MeshInstance3D", true, false).all(func(m): return not m.is_visible_in_tree() or d.art.is_ancestor_of(m)),
		"looks: with an art model nothing of the generated drone still shows, and the art's Ring is the one tumbled")
	var art_skin: MeshInstance3D = b.art.get_node("Head/Skin")
	zap(b, 3, "missile")
	var flashed := art_skin.material_override == EnemyLook.flash_mat()
	await seconds(0.2)
	check(flashed and art_skin.material_override == null, "looks: an art model flashes white when hit, and the flash ends (here in a cutscene)")
	Enemy._art.erase("bulwark")
	Enemy._art.erase("drone")
	await clear()

# ---------------------------------------------------------------- cost
## Twelve mixed enemies awake and fighting in one room: time their scripts.
func cost() -> void:
	stand(Vector3(0, 0.05, 3))
	p.max_energy = 100000
	p.energy = 100000
	var pack: Array[Enemy] = [
		spawn("drone", Vector3(-7, 1.2, -6), {"center": Vector3(-7, 1.2, -6), "radius": 2.0, "speed": 1.0}),
		spawn("drone", Vector3(7, 1.2, -6), {"center": Vector3(7, 1.2, -6), "radius": 2.0, "speed": 1.0, "phase": 2.0}),
		spawn("scuttler", Vector3(-3, 0.45, -3), {"patrol_dir": Vector3(1, 0, 0), "patrol_dist": 2.0}),
		spawn("scuttler", Vector3(3, 0.45, -3), {"patrol_dir": Vector3(0, 0, 1), "patrol_dist": 2.0}),
		spawn("skyray", Vector3(-4, 5, -7), {"max_hp": 2}),
		spawn("skyray", Vector3(4, 5, -7)),
		spawn("bulwark", Vector3(-8, 0, 2)),
		spawn("bulwark", Vector3(8, 0, 2)),
		spawn("warden", Vector3(-2, 0, -8)),
		spawn("warden", Vector3(2, 0, -8)),
		spawn("lurker", Vector3(1.5, 0, 0.5)),
		spawn("swarm", Vector3(0, 4, -5)),
	]
	pack[8].rotation.y = PI
	pack[9].rotation.y = PI
	await frames(2)
	for e in pack:
		e.set_physics_process(false)      # they are stepped by hand below, with a stopwatch
	var dt := 1.0 / hz
	var total := 0
	var worst := 0
	var n := 0
	var acting := {}
	# 2.1 s: every skyray is still at its roost or in its tell, so all 12 are alive throughout.
	for f in int(2.1 * hz):
		await get_tree().physics_frame
		var t0 := Time.get_ticks_usec()
		for e in pack:
			e._physics_process(dt)
		var us := Time.get_ticks_usec() - t0
		total += us
		worst = maxi(worst, us)
		n += 1
		for e in pack:
			if e.state != e._start:
				acting[e] = true
	var alive := pack.filter(func(e): return is_instance_valid(e) and not e.dead).size()
	var avg_ms := total / 1000.0 / n
	check(alive == 12 and acting.size() >= 9, "cost: 12 mixed enemies awake and fighting (%d alive, %d left their idle state)" % [alive, acting.size()])
	check(avg_ms < 1.0, "cost: enemy scripts average %.3f ms per physics frame for 12 enemies (worst frame %.3f ms; budget 2 ms)" % [avg_ms, worst / 1000.0])
	note("ENEMY COST: %.3f ms average, %.3f ms worst, over %d frames" % [avg_ms, worst / 1000.0, n])
	p.max_energy = T.base_energy
	p.energy = T.base_energy
	await clear()
