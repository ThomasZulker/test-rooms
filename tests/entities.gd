extends TestBase
## The placeable world objects, each through the room builder: what it does
## and what it remembers. The world is tests/rooms_ent (ea: one of everything,
## eb: a lockdown behind a door, ec: the elevator's far end, et: the sunlight
## trial).

const WORLD := "res://tests/rooms_ent"
const PLACED := ["pickup", "breakable", "crate", "mover", "panel", "lore", "gate", "elevator", "savepoint",
	"hazard", "water", "lockdown", "trigger", "grapple", "mirror", "sunbeam", "seal"]

var p: Player
var w: WorldLoader

## The entities of one type in a room, in the order the room placed them.
func ents(room: String, type: String) -> Array:
	var scr := Ent.script_of(type)
	var out := []
	var root := w.room_root(room)
	if root:
		for c in root.get_children():
			if c.get_script() == scr and not c.is_queued_for_deletion():
				out.append(c)
	return out

func ent_at(room: String, type: String, at: Vector3) -> Node3D:
	var best: Node3D = null
	for c: Node3D in ents(room, type):
		if best == null or c.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = c
	return best

func orbs() -> Array:
	var scr := Ent.script_of("orb")
	return w.fx.get_children().filter(func(n): return n.get_script() == scr and not n.is_queued_for_deletion())

func ray(from: Vector3, to: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [p.get_rid()]
	var hit := game.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	return hit.collider if hit else null

func gone(n: Variant) -> bool:
	return not is_instance_valid(n) or n.is_queued_for_deletion()

func close_scan() -> void:
	release("lock")
	await frames(3)

func hspeed() -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

func run() -> void:
	await start({"room": "ea"}, WORLD)
	p = game.player
	w = game.world
	SaveGame.erase()
	check(RoomDB.validate().is_empty(), "room data is valid: " + str(RoomDB.validate()))
	await builder_and_props()
	await scan_data()
	await lockdown_clear()
	await pickups()
	await lore()
	await breakables()
	await crates_and_orbs()
	await mover_and_panel()
	await gates()
	await hazards()
	await water()
	await triggers()
	await grapple()
	await savepoint()
	await reload_keeps()
	await lockdown_flag()
	await elevator()
	await trial()
	await walkway_swing()
	SaveGame.erase()

# ---------------------------------------------------------------- builder path
func builder_and_props() -> void:
	var types := {}
	for id: String in ["ea", "eb", "ec", "et"]:
		var bad := []
		for s: Dictionary in RoomBuilder.export_spec(id).spawns:
			types[s.type] = true
			var n := Ent.make(s.type)
			if n == null:
				bad.append("no such type: " + str(s.type))
				continue
			for k: String in s.props:
				if not (k in ["pos", "yaw", "yaw_deg", "key"]) and not (k in n):
					bad.append("%s.%s" % [s.type, k])
			n.free()
		check(bad.is_empty(), "room %s: every prop the room gives exists on its entity %s" % [id, str(bad) if not bad.is_empty() else ""])
	var missing := PLACED.filter(func(t): return not types.has(t))
	check(missing.is_empty(), "the test world places every type through the builder " + (str(missing) if not missing.is_empty() else ""))
	var no_script := (PLACED + ["orb"]).filter(func(t): return Ent.script_of(t) == null)
	check(no_script.is_empty(), "every type in Ent.TYPES has its script " + (str(no_script) if not no_script.is_empty() else ""))
	var left := []
	for f in ["pickup3d", "orb3d", "breakable3d", "crate3d", "mover3d", "panel3d", "lore3d", "gate3d", "elevator3d",
			"savepoint3d", "heat3d", "grapple3d", "mirror3d", "sunbeam3d", "seal3d"]:
		if ResourceLoader.exists("res://scripts/%s.gd" % f):
			left.append(f)
	check(left.is_empty(), "no old entity script is left in scripts/ " + (str(left) if not left.is_empty() else ""))
	await seconds(0.4)
	check(p.is_on_floor() and w.current == "ea", "the yard is built and the player stands in it")

func scan_data() -> void:
	var bad := []
	var seen := 0
	for c in w.room_root("ea").get_children():
		if c.get("scannable") == null:
			continue
		seen += 1
		var in_group: bool = c.is_in_group("scannable")
		if not c.has_method("is_lockable") or str(c.get("scan_name")) == "" or str(c.get("scan_text")) == "":
			bad.append("%s: scan data missing" % c.get_script().resource_path.get_file())
		elif c.scannable == false and in_group:
			bad.append("%s: unscannable but in the group" % c.scan_name)
		elif c.scannable and c.is_lockable() and not in_group:
			bad.append("%s: scannable but not in the group" % c.scan_name)
	check(bad.is_empty() and seen >= 25, "all %d scannable things carry scan data and follow `scannable` %s" % [seen, str(bad) if not bad.is_empty() else ""])
	var boots := ent_at("ea", "pickup", Vector3(-14, 1, 24))
	check(not boots.is_in_group("scannable") and not boots.is_lockable(), "scannable = false keeps a thing out of the scan visor")
	var relay := ent_at("ea", "panel", Vector3(19, 0, 14))
	check(relay.has_method("scan_done") and relay.aim_pos().y > 1.2, "a panel is a mission scan, marked at its screen")

# ---------------------------------------------------------------- lockdown, "clear"
func lockdown_clear() -> void:
	var door: Node = w.doors["EAB"]
	await seconds(0.4)
	check(door.locked, "lockdown: the door is held while an enemy lives and you are inside")
	check(door.scan_name == "LOCKED HATCH" and not door.scan_text.contains("weapon fire."), "a held door scans as sealed: it does not claim that fire opens it")
	door.hit(1, "pulse")
	await frames(3)
	check(not door.is_open, "a held door does not open")
	var foe: Node = ents("ea", "res://tests/lib/dummy_target.gd")[0]
	check(w.enemies_in("ea").size() == 1, "the room counts one enemy")
	foe.hit(9, "pulse")
	await seconds(0.5)
	check(not door.locked, "all enemies dead: the door is let go")
	check(door.scan_name == "HATCH" and door.scan_text.contains("any weapon fire"), "let go, it scans as a standard hatch again")
	check(State.flag("e_clear") and game.hud.msg == "DOORS UNLOCKED", "its flag is set and the HUD says so")

# ---------------------------------------------------------------- pickups
func pickups() -> void:
	check(ents("ea", "pickup").size() == 5, "five pickups placed")
	var cap: int = p.max_missiles
	put(Vector3(-26, 0.1, 24))
	await frames(4)
	check(p.max_missiles == cap + 5 and p.missiles == cap + 5, "missile expansion: capacity +5 and full (%d)" % p.max_missiles)
	check(State.is_taken("ea:msl") and game.hud.msg.begins_with("MISSILE EXPANSION"), "it is recorded as taken, with a HUD line")
	put(Vector3(-22, 0.1, 24))
	await frames(4)
	check(p.max_energy == T.base_energy + T.tank_energy and p.energy == p.max_energy, "energy tank: capacity %d and full" % p.max_energy)
	check(not State.flag("e_relic"), "relic flag not set yet")
	put(Vector3(-18, 0.1, 24))
	await frames(4)
	check(State.flag("e_relic") and State.is_taken("ea:relic"), "relic: sets its flag")
	check(game.hud.msg == "MARTYR'S RELIC RECOVERED", "relic: HUD line")
	check(not p.has_power("double_jump"), "no vault boots yet")
	put(Vector3(-14, 0.1, 24))
	await frames(4)
	check(p.has_power("double_jump") and game.hud.msg == "VAULT BOOTS ACQUIRED", "power pickup: switches the power on")
	check(not get_tree().paused, "picking things up never pauses")
	p.set_power("double_jump", false, false)
	check(ents("ea", "pickup").size() == 1, "taken pickups are gone, the untouched one stays")
	put(Vector3(0, 0.1, 20), 0.0)

# ---------------------------------------------------------------- lore
func lore() -> void:
	var stone := ent_at("ea", "lore", Vector3(-4, 0, 27))
	check(stone.scan_name == "JOURNAL: THE LAMP-KEEPER" and stone.log_cat == "Pre-Flood Journals", "lore stone takes its text and category from LoreDB")
	game.scan_complete(stone)
	check(State.logbook.has("journal_believer_1") and game.hud.scan_title == "Journal: The Lamp-Keeper", "scanning it files the LoreDB entry")
	await close_scan()
	var term := ent_at("ea", "lore", Vector3(0, 0, 27))
	check(term.look == "terminal" and term.get_child_count() == 3, "the terminal look has its screen")
	var plaque := ent_at("ea", "lore", Vector3(4, 0, 27))
	game.scan_complete(plaque)
	check(State.logbook.get("scan:TEST PLAQUE", {}).get("cat") == "Scans", "lore with its own text is filed under Scans")
	await close_scan()
	var crate := ent_at("ea", "crate", Vector3(-24, 0, -4))
	game.scan_complete(crate)
	check(State.logbook.get("scan:SUPPLY CRATE", {}).get("cat") == "Scans", "a lockable object is filed under Scans, not Creatures")
	await close_scan()
	check(not game.scan_open and not get_tree().paused, "scan results close")
	await seconds(0.4)

# ---------------------------------------------------------------- breakables
func breakables() -> void:
	var listed := get_tree().get_nodes_in_group("breakables").filter(func(n): return n.get("need") != null)
	check(listed.size() == 4, "four blocks in group breakables with `need` readable (the map)")
	var mb := ent_at("ea", "breakable", Vector3(-26, 1.5, 10))
	var bb := ent_at("ea", "breakable", Vector3(-18, 0.5, 10))
	var fb := ent_at("ea", "breakable", Vector3(-12, 1, 10))
	check(mb.is_in_group("lockable") and not bb.is_in_group("lockable"), "a missile block can be locked on to, a bomb block cannot")
	# Real shots at the missile block.
	put(Vector3(-26, 0.1, 16), 0.0)
	await frames(4)
	var flashes := w.fx.get_child_count()
	await tap("fire")
	await seconds(0.4)
	check(not gone(mb) and not State.is_taken("ea:mblock"), "a beam shot does nothing to a missile block")
	check(w.fx.get_child_count() > flashes, "but it flashes (no effect)")
	await tap("missile")
	await seconds(0.7)
	check(gone(mb) and State.is_taken("ea:mblock"), "a missile breaks it")
	# The bomb block: shots do nothing, a real bomb does.
	bb.hit(1, "pulse")
	bb.hit(3, "missile")
	check(not gone(bb), "beam and missile do nothing to a bomb block")
	put(Vector3(-18, 0.1, 11.2), 0.0)
	await frames(3)
	await tap("morph")
	await tap("fire")
	await seconds(1.3)
	check(gone(bb) and State.is_taken("ea:bblock"), "a morph ball bomb breaks it")
	await seconds(0.8)
	await tap("morph")
	check(not p.morphed, "stood up again")
	# A beam-keyed block.
	fb.hit(2, "ember")
	check(not gone(fb), "the wrong beam does nothing to a frost block")
	fb.hit(1, "frost")
	await frames(2)
	check(gone(fb) and State.is_taken("ea:fblock"), "the frost beam breaks it")

# ---------------------------------------------------------------- crates and orbs
func crates_and_orbs() -> void:
	var crates := ents("ea", "crate")
	check(crates.size() == 4 and crates[0].is_in_group("lockable") and crates[3].look == "urn", "four containers, lockable, one an urn")
	check(crates[3].scan_name == "CLAY URN" and crates[3].size.y < crates[0].size.y, "the urn has its own size and scan")
	# Energy: an orb that drifts, is drawn in by a charging beam, and heals.
	p.energy = 50
	put(Vector3(-24, 0.1, 6), PI)
	await frames(3)
	crates[0].hit(1, "pulse")
	await frames(2)
	var list := orbs()
	check(gone(crates[0]) and list.size() == 1 and list[0].kind == "energy" and list[0].amount in [10, 20], "any hit breaks a crate; it leaves an energy orb of 10 or 20")
	if list.is_empty():
		return
	var orb: Node3D = list[0]
	check(orb.get_parent() == w.fx, "the orb is in the loose layer, not the room")
	var at := orb.global_position
	await seconds(0.5)
	check(orb.global_position.distance_to(at) < 0.3 and p.energy == 50, "left alone it only drifts")
	var far := orb.global_position.distance_to(p.body_center())
	press("fire")
	await seconds(0.6)
	check(not gone(orb) and orb.global_position.distance_to(p.body_center()) < far - 1.5, "a charging beam pulls it in (%.1f m -> %.1f m)" % [far, orb.global_position.distance_to(p.body_center()) if not gone(orb) else 0.0])
	var orb_id := orb.get_instance_id()    # not the node: a lambda must not hold a freed object
	check(await until(func(): return not is_instance_id_valid(orb_id), 180), "and it reaches the player")
	release("fire")
	check(p.energy in [60, 70], "touching it heals 10 or 20 (energy %d)" % p.energy)
	# Missile ammo, collected by walking into it.
	p.missiles = 3
	put(Vector3(-20, 0.1, 6), PI)
	await frames(3)
	crates[1].hit(3, "missile")
	await frames(2)
	list = orbs()
	check(list.size() == 1 and list[0].kind == "missile", "a missile crate leaves missile ammo")
	put(Vector3(-20, 0.1, -4))
	await frames(4)
	check(p.missiles == 5 and orbs().is_empty(), "walking into it refills missiles (3 -> %d), not the capacity" % p.missiles)
	crates[2].hit(2, "bomb")
	await frames(2)
	check(gone(crates[2]) and orbs().is_empty(), "drop = none leaves nothing")
	crates[3].hit(1, "arc")
	await frames(2)
	check(gone(crates[3]), "the urn breaks too")
	for o in orbs():
		o.queue_free()
	# Gone after 6 s [TOM].
	put(Vector3(0, 0.1, 20), 0.0)
	var lone := Ent.loose("orb", Vector3(20, 1.5, -26), {"amount": 20})
	await seconds(5.5)
	check(not gone(lone), "an orb is still there after 5.5 s")
	await seconds(0.7)
	check(gone(lone), "and gone after 6 s")
	Util.drop_orb(w.fx, Vector3(20, 1.5, -26), 1.0)
	await frames(2)
	check(orbs().size() == 1, "Util.drop_orb still makes one")
	for o in orbs():
		o.queue_free()

# ---------------------------------------------------------------- mover and panel
func mover_and_panel() -> void:
	var mv: Node3D = ents("ea", "mover")[0]
	var relay := ent_at("ea", "panel", Vector3(19, 0, 14))
	var conduit := ent_at("ea", "panel", Vector3(22, 0, 14))
	check(mv is AnimatableBody3D and mv.is_in_group("powered") and not mv.powered, "the platform waits for power")
	await seconds(0.5)
	check(mv.global_position.distance_to(Vector3(14, 1, 12)) < 0.001, "and is still")
	check(mv.scan_text.contains("offline"), "its scan says it has no power")
	game.scan_complete(relay)
	check(game.scan_open and get_tree().paused, "scanning the panel shows the result")
	await close_scan()
	check(State.is_taken("ea:lift") and relay.used and mv.powered, "the scan sets the power key and wakes the platform")
	await seconds(0.8)
	check(mv.global_position.distance_to(Vector3(14, 1, 12)) > 0.3, "now it moves")
	check(mv.scan_text.contains("online"), "and its scan says so")
	# Ride it.
	put(mv.global_position + Vector3(0, 0.3, 0), 0.0)
	await seconds(0.3)
	var z0: float = p.global_position.z
	var worst := 0.0
	var air := 0
	for i in 150:
		await get_tree().physics_frame
		worst = maxf(worst, Vector2(p.global_position.x - mv.global_position.x, p.global_position.z - mv.global_position.z).length())
		if not p.is_on_floor():
			air += 1
	check(absf(p.global_position.z - z0) > 3.0, "the platform carries the player (%.1f m in 2.5 s)" % absf(p.global_position.z - z0))
	check(worst < 0.5 and air < 5, "who stays on it (slip %.2f m, %d ticks off the floor)" % [worst, air])
	put(Vector3(0, 0.1, 20), 0.0)
	# A panel that can also be shot.
	check(conduit.is_in_group("lockable") and not relay.is_in_group("lockable"), "only a shootable panel is a lock target")
	conduit.hit(1, "pulse")
	check(not conduit.used, "the wrong weapon does not switch it")
	conduit.hit(1, "arc")
	check(conduit.used and State.is_taken("ea:conduit") and not conduit.is_in_group("lockable"), "the right one does")

# ---------------------------------------------------------------- gates
func gates() -> void:
	var g1 := ent_at("ea", "gate", Vector3(24, 2.5, -6))
	var g2 := ent_at("ea", "gate", Vector3(16, 2.5, -6))
	var a := Vector3(24, 1, -3)
	var b := Vector3(24, 1, -9)
	check(g1.is_closed() and ray(a, b) == g1 and g1.is_in_group("scannable"), "a gate is shut while its flag is unset")
	check(not g2.is_closed() and ray(Vector3(16, 1, -3), Vector3(16, 1, -9)) == null, "an open_when = false gate starts open")
	State.set_flag("e_gate")
	await frames(3)
	check(not g1.is_closed() and ray(a, b) == null and not g1.is_lockable(), "setting the flag opens it")
	State.set_flag("e_gate", false)
	await frames(3)
	check(g1.is_closed() and ray(a, b) == g1, "clearing the flag shuts it again")
	State.set_flag("e_gate2")
	await frames(3)
	check(g2.is_closed() and ray(Vector3(16, 1, -3), Vector3(16, 1, -9)) == g2, "and the other one shuts when its flag is set")

# ---------------------------------------------------------------- hazards
func hazards() -> void:
	var heat := ent_at("ea", "hazard", Vector3(-24, 1.5, -18))
	var dark := ent_at("ea", "hazard", Vector3(-5, 2, -14))
	check(heat.immune == "varia" and ent_at("ea", "hazard", Vector3(-14, 0.25, -18)).immune == "", "heat defaults to Varia immunity, lava to none")
	p.energy = p.max_energy
	p.set_power("varia", false, false)
	put(Vector3(-24, 0.1, -18))
	var e0: int = p.energy
	await seconds(1.0)
	check(heat.inside and heat.hurting and absi(e0 - p.energy - 20) <= 2, "heat without Varia drains at its rate (%d in 1 s, dps 20)" % (e0 - p.energy))
	check(p.hurt_t <= 0.0 and hspeed() < 0.1, "with no knockback and no invincibility beat")
	p.set_power("varia", true, false)
	e0 = p.energy
	await seconds(0.6)
	check(p.energy == e0 and heat.inside and not heat.hurting, "with Varia it does nothing")
	put(Vector3(-14, 0.1, -18))
	e0 = p.energy
	await seconds(0.6)
	check(e0 - p.energy >= 9, "lava burns through Varia, even ankle deep (%d in 0.6 s)" % (e0 - p.energy))
	put(Vector3(-8, 0.1, -24))
	e0 = p.energy
	await seconds(1.0)
	check(absi(e0 - p.energy - 5) <= 1, "acid drains at the default rate (%d in 1 s)" % (e0 - p.energy))
	put(Vector3(-16, 0.1, -26))
	e0 = p.energy
	await seconds(0.5)
	check(p.energy == e0, "a hazard's `immune` power cancels it (cold, Varia)")
	put(Vector3(-5, 0.1, -14))
	e0 = p.energy
	await seconds(0.5)
	check(dark.inside and p.energy == e0, "dark costs no energy")
	near(w.env.ambient_light_energy, 0.05, 0.01, "but the room goes black while the camera is in it")
	put(Vector3(0, 0.1, 0))
	e0 = p.energy
	await seconds(0.5)
	near(w.env.ambient_light_energy, 0.55, 0.01, "and comes back outside it")
	check(p.energy == e0 and not heat.inside, "no drain outside the volumes")

# ---------------------------------------------------------------- water
func water() -> void:
	var deep := ent_at("ea", "water", Vector3(8, 1.5, -18))
	var shallow := ent_at("ea", "water", Vector3(18, 0.75, -18))
	check(p.water == null and not p.in_water(), "dry to begin with")
	near(w.env.fog_density, 0.025, 0.001, "the room's own fog")
	# On land, for comparison.
	put(Vector3(0, 0.1, 0), 0.0)
	await seconds(0.2)
	press("move_forward")
	await seconds(1.0)
	var land := hspeed()
	release("move_forward")
	await seconds(0.3)
	put(Vector3(8, 0.1, -15.5), 0.0)
	await seconds(0.3)
	check(p.water == deep and p.wading() and deep.player_in, "in the tank: player.water is the volume")
	check(deep.cam_in, "the camera is under")
	near(w.env.fog_density, deep.fog_density, 0.001, "under water the fog is the water's")
	check(w.env.fog_light_color.is_equal_approx(deep.fog_color), "in the water's colour")
	check(-log(0.05) / deep.fog_density > 8.0 and -log(0.05) / deep.fog_density < 16.0, "default sight under water is about 10 m (%.0f m to 95%% fog)" % (-log(0.05) / deep.fog_density))
	var z0: float = p.global_position.z
	press("move_forward")
	await seconds(1.0)
	var wet := hspeed()
	release("move_forward")
	near(wet, T.water_walk, 0.3, "walking under water is slow")
	check(land > 6.5 and z0 - p.global_position.z < 3.3, "against %.1f m/s on land" % land)
	await seconds(0.3)
	put(Vector3(0, 0.1, 0), 0.0)
	await seconds(0.3)
	check(p.water == null and not deep.player_in and not deep.cam_in, "out of the tank: player.water is cleared")
	near(w.env.fog_density, 0.025, 0.001, "and the room's fog is back")
	# Shallow: the body is under, the camera is not.
	put(Vector3(18, 0.1, -18), 0.0)
	await seconds(0.3)
	check(p.water == shallow and shallow.current == Vector3(3, 0, 0), "waist deep: in water, with the volume's current")
	check(not shallow.cam_in, "the camera is above the surface")
	near(w.env.fog_density, 0.025, 0.001, "so the fog is not touched")
	near(shallow.surface_y(), 1.5, 0.001, "the top of the box is the surface")
	# The water goes away under you (room rebuilt): nothing is left set.
	put(Vector3(8, 0.1, -18), 0.0)
	await seconds(0.3)
	check(p.water == deep and deep.cam_in, "back in the deep tank")
	deep.on_room_active(false)
	check(p.water == null, "a hidden room lets go of the player")
	near(w.env.fog_density, 0.025, 0.001, "and of the fog")
	put(Vector3(0, 0.1, 0), 0.0)
	await seconds(0.2)

# ---------------------------------------------------------------- triggers
func triggers() -> void:
	var tr := ent_at("ea", "trigger", Vector3(4, 1.5, 6))
	check(not State.flag("e_trig") and not tr.done, "trigger: nothing yet")
	put(Vector3(4, 0.1, 6))
	await frames(4)
	check(State.flag("e_trig") and tr.done and State.is_taken("ea:trig"), "walking in sets its flag")
	State.set_flag("e_trig", false)
	put(Vector3(0, 0.1, 0))
	await frames(4)
	put(Vector3(4, 0.1, 6))
	await frames(4)
	check(not State.flag("e_trig") and tr.fired == 1, "once: a second visit does nothing")
	for i in 2:
		put(Vector3(4, 0.1, -2))
		await frames(4)
		put(Vector3(0, 0.1, 0))
		await frames(4)
	check(State.count("e_enters") == 2, "a repeating trigger calls on_enter on every entry (%d)" % State.count("e_enters"))

# ---------------------------------------------------------------- grapple
func grapple() -> void:
	var gp: Node3D = ents("ea", "grapple")[0]
	var at: Vector3 = gp.grapple_point()
	check(gp.has_method("grapple_point") and at.is_equal_approx(Vector3(0, 10, 6)), "grapple_point() is its position")
	check(gp.is_in_group("lockable") and gp.is_lockable() and gp.get_child_count() >= 4, "lockable, with a hook to see")
	# From the ground, no jump [TOM, playtest v29; Prime's code has no in-the-air rule].
	put(Vector3(0, 0.1, 13), 0.0)
	await seconds(0.3)
	check(p.is_on_floor(), "standing 7 m short of a point 10 m up")
	press("lock")
	await frames(4)
	check(p.lock_target == gp and p.grappling, "LT alone latches the line, feet on the ground")
	check(p.grapple_len < 10.0 - T.eye and p.grapple_len > 7.0, "over a floor the line is taken in so the swing clears it (%.1f m)" % p.grapple_len)
	await seconds(p._grapple_pull + 0.1)
	check(p.grappling and not p.is_on_floor(), "pulled off the ground onto the swing")
	near(p.eye_pos().distance_to(at), p.grapple_len, 0.3, "at the line's length from the point")
	var low := 99.0
	var far_z := 99.0
	for i in 95:           # to the far end of the swing: at most half of T.grapple_period
		await get_tree().physics_frame
		low = minf(low, p.global_position.y)
		far_z = minf(far_z, p.global_position.z)
	check(p.grappling and low > 0.2, "the swing passes over the floor (feet %.2f m up at the lowest)" % low)
	check(far_z < 2.5, "and carries to the far side of the point (z %.1f, point at 6, start 13)" % far_z)
	check(absf(wrapf(p.yaw, -PI, PI)) < 0.2 and p.pitch < 0.3, "looking the way the swing goes, not up at the point")
	# The stick turns the plane of the swing.
	var ax0: Vector3 = p.grapple_axis
	press("move_right")
	await seconds(0.5)
	release("move_right")
	check(p.grappling and p.grapple_axis.angle_to(ax0) > 0.3, "stick right turns the swing round the point (%.2f rad)" % p.grapple_axis.angle_to(ax0))
	# Let go on the way out: thrown along the swing.
	check(await until(func(): return p.grapple_swing() > 0.1 and p.grapple_swing() < 0.6 and p.grapple_rate() > 0.0, 400), "wait until past the bottom on the way out")
	var dirh: Vector3 = p.grapple_axis
	var from_p: Vector3 = p.global_position
	release("lock")
	await frames(2)
	check(not p.grappling and p.velocity.dot(dirh) > 6.0 and p.velocity.y > 2.0, "letting go of LT throws you along the swing and up (%.1f m/s along, %.1f up)" % [p.velocity.dot(dirh), p.velocity.y])
	check(await until(func(): return p.is_on_floor(), 400), "and you land")
	check((p.global_position - from_p).dot(dirh) > 4.0, "well beyond where you let go (%.1f m)" % (p.global_position - from_p).dot(dirh))
	# Pulled in from far away; not from out of range; not from right underneath.
	put(Vector3(0, 0.1, 22), 0.0)
	await seconds(0.6)
	var keep: float = T.grapple_range
	T.grapple_range = 12.0
	press("lock")
	await frames(6)
	check(p.lock_target != gp and not p.grappling and Targeting.pick(p, false) != gp, "18 m away with a 12 m range: out of reach, so it is not offered, not locked, no line")
	release("lock")
	T.grapple_range = keep
	await frames(3)
	check(p.hover_target == gp, "in range (%.0f m) it is the lock candidate again, from the ground" % keep)
	press("lock")
	await frames(4)
	check(p.lock_target == gp and p.grappling, "and LT fires the line")
	await seconds(p._grapple_pull + 0.1)
	near(p.eye_pos().distance_to(at), p.grapple_len, 0.4, "and you are pulled in to the swing from 18 m out")
	release("lock")
	check(await until(func(): return p.is_on_floor(), 400), "down again")
	put(Vector3(0, 0.1, 7.2), 0.0)
	await frames(3)
	check(not p._can_grapple(gp), "right underneath the point (1.2 m off) there is no swing to make")
	put(Vector3(0, 0.1, 20), 0.0)
	await seconds(1.1)

# ---------------------------------------------------------------- save station
func savepoint() -> void:
	var sp: Node3D = ents("ea", "savepoint")[0]
	check(not SaveGame.exists(), "no save yet")
	put(Vector3(0, 0.1, 20), 0.0)
	await frames(4)
	p.energy = 40
	p.missiles = 1
	put(Vector3(10, 0.1, 24))
	await frames(4)
	check(p.energy == p.max_energy and p.missiles == p.max_missiles, "save station: energy and missiles refilled")
	var save := SaveGame.read()
	check(SaveGame.exists() and save.get("room") == "ea" and int(save.get("player", {}).get("energy", 0)) == p.max_energy, "and the save is written, with the refill in it")
	check(game.hud.msg.begins_with("ENERGY AND MISSILES RESTORED"), "with a HUD line")
	p.energy = 40
	await seconds(0.5)
	check(p.energy == 40 and sp.saves == 1, "standing in it does not save again")
	put(Vector3(0, 0.1, 20))
	await frames(4)
	put(Vector3(10, 0.1, 24))
	await frames(4)
	check(p.energy == p.max_energy and sp.saves == 2, "stepping off and on does")
	# Dying returns you to the station, with everything since undone [TOM, playtest v29].
	check(game.restore.kind == "save" and game.restore.room == "ea", "the station is now the restore point")
	game.set_flag("after_save")
	State.take("ea:after_save")
	var got := []
	game.restored.connect(func(pt): got.append(pt), CONNECT_ONE_SHOT)
	put(Vector3(0, 0.1, 20), 0.0)
	await frames(4)
	p.missiles = 0
	p.hurt(999, p.global_position + Vector3(0, 0, -1))
	check(p.dead, "energy gone: down")
	await seconds(1.4)
	check(game._death != null and game._death.visible and game._death.get_child(1).text.contains("last save"), "a card over the black says where you are going back to")
	check(await until(func(): return not p.dead and not p.cutscene, 600), "then you are put back")
	check(p.global_position.distance_to(Vector3(10, 0.1, 24)) < 1.5 and game.world.current == "ea", "at the save station, not where you died")
	check(p.energy == p.max_energy and p.missiles == p.max_missiles, "with the suit as it was saved")
	check(not game.flag("after_save") and not State.is_taken("ea:after_save"), "and everything done after the save undone")
	check(got.size() == 1 and got[0].kind == "save", "directors are told once (Game.restored)")
	check(game.hud.msg == "RETURNED TO LAST SAVE" and not game._death.visible, "the HUD says so and the card is gone")
	check(ents("ea", "savepoint")[0].saves == 0, "arriving in the station this way does not save again")
	await seconds(1.0)
	put(Vector3(0, 0.1, 20), 0.0)
	await frames(4)

# ---------------------------------------------------------------- what a rebuilt room remembers
func reload_keeps() -> void:
	w.reload("ea")
	await frames(6)
	check(ents("ea", "pickup").size() == 1, "after a rebuild: taken pickups stay gone")
	var blocks := ents("ea", "breakable")
	check(blocks.size() == 1 and blocks[0].need == "any", "broken blocks stay broken")
	check(ents("ea", "crate").size() == 4, "crates come back")
	var mv: Node3D = ents("ea", "mover")[0]
	check(mv.powered and ent_at("ea", "panel", Vector3(19, 0, 14)).used and ent_at("ea", "panel", Vector3(22, 0, 14)).used, "the platform has power and its panels show used")
	var tr := ent_at("ea", "trigger", Vector3(4, 1.5, 6))
	put(Vector3(4, 0.1, 6))
	await frames(4)
	check(tr.done and tr.fired == 0 and not State.flag("e_trig"), "a keyed one-time trigger stays fired")
	check(ent_at("ea", "gate", Vector3(16, 2.5, -6)).is_closed() and ent_at("ea", "gate", Vector3(24, 2.5, -6)).is_closed(), "gates come back in their flag's state")
	await seconds(0.5)
	check(w.enemies_in("ea").size() == 1 and not w.doors["EAB"].locked, "the enemy is back but the lifted lockdown stays lifted")
	blocks[0].hit(1, "pulse")
	await frames(2)
	check(gone(blocks[0]) and State.is_taken("ea:ablock"), "an `any` block breaks to a plain shot")
	put(Vector3(0, 0.1, 20), 0.0)

# ---------------------------------------------------------------- lockdown, flag
func lockdown_flag() -> void:
	var door: Node = w.doors["EAB"]
	put(Vector3(0, 0.1, -24), 0.0)
	check(await until(func(): return w.is_ready("eb"), 300), "the hold is built behind its door")
	check(not door.locked, "its lockdown does nothing while the room is hidden")
	door.hit(1, "pulse")
	await frames(4)
	check(door.is_open and w.is_active("eb"), "the door opens")
	await seconds(0.35)
	check(not door.locked, "in view but the player outside: not locked")
	put(Vector3(0, 0.1, -40))
	await seconds(0.35)
	check(w.current == "eb" and door.locked, "the player walks in: locked")
	put(Vector3(0, 0.1, -24))
	await seconds(0.35)
	check(w.current == "ea" and not door.locked, "back out through the open door: let go (it cannot lock you out)")
	await seconds(2.0)
	check(not door.is_open, "the door has shut")
	door.hit(1, "pulse")
	await frames(4)
	put(Vector3(0, 0.1, -40))
	await seconds(2.6)
	check(w.current == "eb" and not door.is_open and door.locked, "inside with the door shut behind: held")
	door.hit(1, "pulse")
	await frames(3)
	check(not door.is_open and game.hud.msg == "DOOR LOCKED", "shooting it does nothing")
	State.set_flag("e_lift")
	await seconds(0.3)
	check(not door.locked and ents("eb", "lockdown")[0].lifted, "its flag is set: lifted")
	check(State.flag("e_lifted") and State.is_taken("eb:hold") and game.hud.msg == "DOORS UNLOCKED", "it sets its own flag and key, and says so")
	State.set_flag("e_lift", false)
	w.reload("eb")
	await seconds(0.5)
	check(ents("eb", "lockdown")[0].lifted and not door.locked, "rebuilt, it stays lifted")
	door.hit(1, "pulse")
	await frames(4)
	put(Vector3(0, 0.1, -20), 0.0)
	await frames(6)
	check(door.is_open and w.current == "ea", "and the way back is open")

# ---------------------------------------------------------------- elevator
func elevator() -> void:
	var el: Node3D = ents("ea", "elevator")[0]
	check(el.scan_text.contains("TEST LIFT"), "the elevator's scan names where it goes")
	put(Vector3(26, 0.1, 24), 0.0)
	await seconds(0.6)
	check(w.current == "ea" and el.hold > 0.3, "stepping on starts a short wait")
	check(await until(func(): return w.current == "ec", 300), "then it travels to the far room")
	await seconds(1.6)
	check(p.global_position.distance_to(Vector3(200, 0.1, 0)) < 1.0 and not p.cutscene, "the player stands at the destination")
	check(game.hud.msg == "TEST LIFT", "the label is shown on arrival")
	check(not w.rooms.has("ea"), "the old rooms are dropped")
	await seconds(2.5)
	check(w.current == "ec" and ents("ec", "elevator")[0].hold == 0.0, "arriving on a pad does not send you back")
	put(Vector3(200, 0.1, 6))
	await frames(5)
	put(Vector3(200, 0.1, 0))
	check(await until(func(): return w.current == "ea", 400), "stepping off and on again does")
	await seconds(1.6)
	check(game.hud.msg == "TEST RUINS", "with no label the area's name is shown")
	check(ents("ea", "pickup").size() == 1 and ents("ea", "breakable").is_empty(), "the world still remembers what was taken and broken")

# ---------------------------------------------------------------- swing from a high walkway
## The prologue's swing shape (tests/rooms_ent/eg.gd). The line must be let
## out far enough to come down to the low deck, from anywhere on the walkway
## and from a jump off its end, and never leave you hanging short of it.
func walkway_swing() -> void:
	await start({"room": "eg"}, WORLD)
	p = game.player
	w = game.world
	var o := Vector3(300, 0, 0)
	await seconds(0.4)
	var gp: Node3D = ents("eg", "grapple")[0]
	var at: Vector3 = gp.grapple_point()
	for c in [["from the walkway's end", 10.4, -1.0], ["from the walkway's start, 15 m from the point", 19.0, -1.0], ["from a running jump off the end, LT 0.4 s into it", 12.5, 0.4]]:
		var what: String = c[0]
		put(o + Vector3(0, 4.7, c[1]), 0.0)
		await seconds(0.4)
		check(p.is_on_floor() and p.global_position.y > 4.5, what + ": standing on the walkway")
		if c[2] < 0.0:
			press("lock")
		else:
			press("move_forward")
			await until(func(): return p.global_position.z < o.z + 10.25, 200)
			tap("jump")
			await seconds(c[2])
			press("lock")
		await frames(5)
		check(p.grappling and p.lock_target == gp, what + ": the line fires")
		var len0: float = p.grapple_len
		var low := [99.0]      # in an array: a lambda only sees a copy of a plain local
		var got := await until(func():
			low[0] = minf(low[0], p.global_position.y)
			return not p.grappling or (p.grapple_swing() > 0.35 and p.global_position.z < o.z + 0.3 and p.grapple_rate() > 0.0), 300)
		check(got and p.grappling, what + ": the swing carries past the deck's edge (z %.1f, swing %.2f, line %.1f m)" % [p.global_position.z - o.z, p.grapple_swing(), len0])
		check(low[0] > 0.3 and low[0] < 3.0, what + ": it comes down to the deck without touching it (feet %.2f m over it at the lowest)" % low[0])
		var z_off: float = p.global_position.z
		release("lock")
		release("move_forward")
		check(await until(func(): return p.is_on_floor(), 400), what + ": letting go lands")
		check(p.global_position.z < o.z + 0.7 and absf(p.global_position.y) < 0.3, what + ": on the deck (z %.1f, y %.1f, thrown %.1f m)" % [p.global_position.z - o.z, p.global_position.y, z_off - p.global_position.z])
		await seconds(0.5)

# ---------------------------------------------------------------- the sunlight trial
func trial() -> void:
	await start({"room": "et"}, WORLD)
	p = game.player
	w = game.world
	var o := Vector3(100, 0, 0)
	await seconds(0.5)
	var mirrors := ents("et", "mirror")
	var seals := ents("et", "seal")
	var suns := ents("et", "sunbeam")
	check(mirrors.size() == 3 and seals.size() == 1 and suns.size() == 1, "the trial hall has three mirrors, a seal and a sunbeam")
	var seal: Node3D = seals[0]
	var sun: Node3D = suns[0]
	var y0 := seal.position.y
	check(sun.points.size() == 2 and sun.points[1].distance_to(o + Vector3(2, 1.6, 39)) < 0.8, "the light comes in by the slit and dies on the back of the first mirror")
	check(not seal.opened and seal.is_lockable() and ray(o + Vector3(13, 1.6, 42), o + Vector3(13, 1.6, 46)) == seal, "the seal is shut")
	# One real shot turns a mirror one step.
	put(o + Vector3(2, 0.1, 43), 0.0)
	await frames(4)
	await tap("fire")
	await seconds(0.4)
	check(mirrors[0].step == 2, "a shot turns a mirror an eighth of a turn (step %d)" % mirrors[0].step)
	put(o + Vector3(7, 0.1, 34), 0.0)
	var need := [5, 1, 7]
	for i in 3:
		while mirrors[i].step != need[i]:
			mirrors[i].hit(1, "pulse")
	await seconds(1.4)
	check(sun.points.size() == 5 and sun.points[4].distance_to(seal.aim_pos()) < 0.3, "the beam runs mirror to mirror to the seal (%d points)" % sun.points.size())
	check(seal.charge > 0.0 or seal.opened, "the seal warms")
	check(await until(func(): return seal.opened, 300), "and opens")
	check(State.is_taken("et:seal"), "that is remembered")
	await seconds(4.2)
	check(seal.position.y < y0 - 4.0 and ray(o + Vector3(13, 1.6, 42), o + Vector3(13, 1.6, 46)) == null, "the slab has sunk out of the way")
	for m in mirrors:
		m.hit(1, "pulse")
	await seconds(0.5)
	check(seal.opened, "turning the mirrors away does not shut it")
	w.reload("et")
	await frames(6)
	var again: Node3D = ents("et", "seal")[0]
	check(again != seal and again.opened and again.position.y < y0 - 4.0 and not again.is_lockable(), "after a rebuild the seal is still open")
	check(ents("et", "mirror")[0].step == 1, "while the mirrors are back where they started")
