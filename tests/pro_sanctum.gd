extends "res://tests/pro_base.gd"
## Furnace Sanctum (ba_sanctum): you come in by DB1 onto the balcony and can go
## no further; from there the Circle, the fire and the bell can be seen and
## scanned; the ritual's stages run in any order; the lance and the collapse
## take the balcony's middle (and you) down the spillway. Nothing here locks
## a door behind you.
const R := preload("res://scripts/prologue/rooms/ba_sanctum.gd")

var o: Vector3

func py() -> float:
	return pl.global_position.y - o.y

func _ready() -> void:
	o = P.BASTION
	await start("ba_sanctum")
	standard_checks("ba_sanctum")
	var rm: Node = room("ba_sanctum")
	var rit: Node = rm.get_node_or_null("Ritual")
	check(rit != null, "the Ritual node is there")
	for n in ["Bell", "BalconyMid", "BalconyHold", "Sere", "CadeBound", "Circle1", "Circle12"]:
		check(rm.get_node_or_null(n) != null, "node '%s' is there" % n)
	check(get_tree().get_nodes_in_group("enemies").is_empty(), "no enemies in the sanctum")
	if rit == null:
		finish()
		return
	# ---- the balcony ----
	var bal: Vector3 = o + P.PT.sanctum_balcony + Vector3(0, 0.1, 0)
	put(bal, 0.0)
	await frames(30)
	check(pl.is_on_floor() and absf(py() + 30.0) < 0.3, "start: standing on the balcony (y %.2f)" % py())
	check(not door("DB1").is_locked(), "DB1 behind you is not locked")
	check(pl.spawn.distance_to(bal) < 0.6, "balcony checkpoint took")
	press("move_forward")
	await secs(2.5)
	press("jump")
	await secs(1.5)
	release_all()
	await frames(30)
	check(pl.is_on_floor() and absf(py() + 30.0) < 0.3 and pl.global_position.z - o.z > R.FRONT_Z, "walking and jumping at the parapet: you stay on the balcony (at %s)" % str((pl.global_position - o).snapped(Vector3(0.1, 0.1, 0.1))))
	for sx: float in [-1.0, 1.0]:
		put(bal, 0.0)
		face(bal + Vector3(sx * 20.0, 0, -6.0))
		press("move_forward")
		await secs(2.5)
		for hop in 4:                           # up onto the parapet's end block, then keep trying from there
			press("jump")
			await secs(0.5)
			release("jump")
			await secs(0.5)
		release_all()
		await frames(40)
		var q: Vector3 = pl.global_position - o
		check(pl.is_on_floor() and q.y > -30.3 and q.y < -28.5 and q.z > R.FRONT_Z and absf(q.x) < 7.5, "no way off the balcony's %s end (at %s)" % ["west" if sx < 0.0 else "east", str(q.snapped(Vector3(0.1, 0.1, 0.1)))])
	# ---- what you can see and scan from it ----
	var spots := {}
	for s in kids("ba_sanctum", "lore_id"):
		spots[s.lore_id] = s
	put(bal + Vector3(0, 0, -1.2), 0.0)
	await frames(10)
	for id in ["sanctum_circle", "sanctum_fire", "last_word"]:
		check(spots.has(id), "scan spot '%s' is there" % id)
		if spots.has(id):
			face(spots[id].global_position)
			await frames(3)
			check(sees(spots[id]), "'%s' can be seen from the parapet" % id)
	if spots.has("sanctum_fire"):
		await scan(spots.sanctum_fire)
		check(g.logbook.has("sanctum_fire"), "scanning the fire logs it")
	for n in ["Sere", "CadeBound", "Circle1", "Circle7"]:
		var a: Node = rm.get_node_or_null(n)
		if a:
			face(a.global_position + Vector3(0, 1.2, 0))
			await frames(2)
			check(clear_line(pl.eye_pos(), a.global_position + Vector3(0, 1.4, 0)), "%s is in plain sight from the parapet" % n)
	# ---- the ritual's stages ----
	check(is_equal_approx(rit.formed(), 0.0), "the shape starts unformed")
	rit.surge()
	await secs(0.5)
	rit.form(0.5, 1.0)
	await secs(1.2)
	check(absf(rit.formed() - 0.5) < 0.05, "form(0.5) eases in (%.2f)" % rit.formed())
	rit.form(1.0, 0.0)
	rit.toll(1.0)
	rit.turn_to(pl.eye_pos())
	await secs(1.0)
	check(is_equal_approx(rit.formed(), 1.0), "fully formed")
	var head: Vector3 = rit.head_pos()
	check(head.y - o.y > R.FLOOR + 9.0 and head.y - o.y < R.LIP, "its head stands between the floor and the bell's mouth (y %.1f)" % (head.y - o.y))
	check(clear_line(pl.eye_pos(), head), "its head is in plain sight from the balcony")
	# ---- shots from the balcony fly out into the room ----
	put(bal + Vector3(0, 0, -1.0), 0.0)
	face(head)
	await frames(5)
	var e0: int = pl.energy
	press("fire")
	await secs(1.0)
	release("fire")
	check(pl.energy == e0, "firing from the balcony costs nothing by itself")
	# ---- the lance, the collapse, the fall ----
	put(bal + Vector3(0, 0, -0.9), 0.0)
	await frames(10)
	var hit := [false]
	rit.blast_at(pl.global_position + Vector3(0, 0.2, -0.6), func(): hit[0] = true)
	check(rit.busy(), "the lance is in the air")
	await secs(1.2)
	check(hit[0] and not rit.busy(), "the lance lands and reports back")
	var mid: Node = rm.get_node("BalconyMid")
	check(not mid.is_collapsed, "the balcony holds until it is told to fall")
	rit.collapse_balcony()
	rit.collapse_balcony()        # twice is safe
	check(mid.is_collapsed, "the balcony's middle breaks away")
	var lowest := py()
	for i in 90:
		await frames(1)
		lowest = minf(lowest, py())
	check(lowest < -36.0, "you go down with it (lowest y %.1f)" % lowest)
	# Left alone (no director), the engine puts you back at the checkpoint in the end: no dead end.
	await secs(4.0)
	check(py() > -80.0, "the fall never leaves you out of the world (y %.1f)" % py())
	check(not door("DB1").is_locked(), "DB1 is still not locked")
	finish()
