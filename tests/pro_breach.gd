extends "res://tests/pro_base.gd"
## The Wound (lv_breach): swing sweep (diagnostic pass).
const R := preload("res://scripts/prologue/rooms/lv_breach.gd")

## Run from `from` toward `toward` (world), jump where the floor ends, press
## lock `lock_at` s into the jump (negative: before the jump, on the ground),
## let go `release_at` s into the jump. Returns what happened.
func swing(from: Vector3, toward: Vector3, lock_at: float, release_at: float, fwd := true, hold_jump := 0.3) -> Dictionary:
	put(from)
	face(toward)
	await frames(12)
	var dirh: Vector3 = (toward - from)
	dirh.y = 0.0
	dirh = dirh.normalized()
	press("move_forward")
	var n := 300
	while n > 0 and floor_y(pl.global_position + dirh * 0.5 + Vector3(0, 0.5, 0)) > pl.global_position.y - 1.0:
		n -= 1
		if lock_at < 0.0 and n < 290:
			press("lock")
		else:
			face(toward)
		await frames(1)
	press("jump")
	var t := 0.0
	var latched := false
	var fell := false
	var locked := lock_at < 0.0
	var top := -INF
	var out := {}
	while t < 7.0:
		await frames(1)
		t += 1.0 / 60.0
		if t >= hold_jump:
			release("jump")
		if not fwd and t > 0.05:
			release("move_forward")
		if not locked and t >= lock_at:
			press("lock")
			locked = true
		if pl.grappling:
			latched = true
		if t >= release_at:
			release("lock")
		top = maxf(top, pl.global_position.y)
		if pl.global_position.y < P.info(g.current).kill_y + 0.6:
			fell = true
		if t > 0.25 and pl.is_on_floor():
			break
	release_all()
	await frames(20)
	out = {"latched": latched, "fell": fell, "pos": pl.global_position, "t": t, "top": top}
	return out

func _ready() -> void:
	max_frames = 200000
	await start("lv_breach")
	var o: Vector3 = P.SHIP
	var a0: Vector3 = o + R.LIP_A - R.DIR1 * 4.0 + Vector3(0, 0.1, 0)
	for lock_at in [-1.0, 0.05, 0.2, 0.4]:
		var row := ""
		for rel in [0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.4]:
			var r: Dictionary = await swing(a0, o + R.LIP_B, lock_at, rel)
			var lp: Vector3 = r.pos - o
			row += "  %.1f:%s" % [rel, ("FELL" if r.fell else "(%.1f,%.1f,%.1f)" % [lp.x, lp.y, lp.z]) + ("" if r.latched else "!")]
		print("A->B lock %.2f:%s" % [lock_at, row])
	var b0: Vector3 = o + R.LIP_B2 + Vector3(-4.0, 0.1, 0)
	for lock_at in [-1.0, 0.05, 0.2, 0.4]:
		var row := ""
		for rel in [0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.4]:
			var r: Dictionary = await swing(b0, o + R.LIP_C, lock_at, rel)
			var lp: Vector3 = r.pos - o
			row += "  %.1f:%s" % [rel, ("FELL" if r.fell else "(%.1f,%.1f,%.1f)" % [lp.x, lp.y, lp.z]) + ("" if r.latched else "!")]
		print("B->C lock %.2f:%s" % [lock_at, row])
	finish()
