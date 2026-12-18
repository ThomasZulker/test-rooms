class_name Targeting
## Lock-on target choice and free-look easing, written from Prime's own rules
## (docs/PRIME_REFERENCE.md): the candidates are the lockable things inside an
## ellipse round the middle of the screen (a box in the scan visor); the
## nearest one wins unless another is about as near, in which case the one
## closer to the reticle wins. Pure maths on the camera, no viewport calls,
## so it works the same headless.

## Prime's free-look step: full speed 60 degrees or more from the target
## angle, easing out near it, never overshooting.
static func ease_angle(cur: float, target: float, step: float) -> float:
	var d := clampf(absf(target - cur) / deg_to_rad(60.0), 0.0, 1.0)
	return move_toward(cur, target, step * (2.0 * d - sin(d * PI * 0.5)))

## Where a world point sits on screen: x and y in half-screen-heights from
## the centre (up and right positive), z = distance in front (<= 0: behind).
static func screen_pos(cam: Camera3D, p: Vector3) -> Vector3:
	var l := cam.global_transform.affine_inverse() * p
	if l.z > -0.05:
		return Vector3(0, 0, 0)
	var th := tan(deg_to_rad(cam.fov) * 0.5)
	return Vector3(l.x / -l.z / th, l.y / -l.z / th, -l.z)

static func in_zone(sp: Vector3, scan: bool) -> bool:
	if sp.z <= 0.0:
		return false
	# The tweak values are shares of a 4:3 screen's half width and half height.
	if scan:
		return absf(sp.x) <= T.scan_zone_x * (4.0 / 3.0) and absf(sp.y) <= T.scan_zone_y
	var x := sp.x / (T.lock_zone_x * (4.0 / 3.0))
	var y := sp.y / T.lock_zone_y
	return x * x + y * y <= 1.0

static func sees(pl: Player, t: Node3D, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(pl.cam.global_position, p)
	q.exclude = [pl.get_rid()]
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider == t or t.is_ancestor_of(hit.collider):
		return true
	# The point may sit a little inside the thing it marks (a console screen in
	# its housing, a hull): a hit this close to it still counts. A big object
	# whose collision is part of the room says how big with `scan_r`.
	var r = t.get("scan_r")
	return hit.position.distance_to(p) < maxf(T.los_slack, float(r) if r != null else 0.0)

## The thing LT would lock on to right now (null = nothing). skip: a target to
## pass over if there is any other (pressing lock again cycles).
static func pick(pl: Player, scan: bool, skip: Node = null) -> Node3D:
	var cam := pl.cam
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var max_d: float = T.scan_target_range if scan else T.lock_range
	var max_el := deg_to_rad(T.lock_max_elev_deg)
	var tiers := [[], [], []]    # [node, distance, screen distance]; tier 0 beats 1 beats 2
	for t in pl.get_tree().get_nodes_in_group("scannable" if scan else "lockable"):
		if not (t is Node3D) or not t.is_visible_in_tree() or not t.can_process() or not t.is_lockable():
			continue
		var p: Vector3 = pl.tpos(t)
		var to := p - eye
		var dist := to.length()
		if dist > max_d or dist < 0.05:
			continue
		var grapple: bool = t.has_method("grapple_point")
		var sp := screen_pos(cam, p)
		if grapple and not scan:
			# Grapple points hang overhead; you cannot look up while holding LT,
			# so they get a much wider cone (Tom, v25). And one is only offered
			# while LT would fire the line at it (in range, not right overhead),
			# so its marker always means "LT swings from this" [PICK].
			if fwd.angle_to(to) > 1.25 or not pl._can_grapple(t):
				continue
		else:
			if not in_zone(sp, scan) or absf(asin(clampf(to.y / dist, -1.0, 1.0))) > max_el:
				continue
		var tier := 2
		if scan:
			tier = 0
		elif t.is_in_group("enemies"):
			tier = 0 if not (grapple and not pl.is_on_floor()) else 1
		elif grapple:
			tier = 0 if not pl.is_on_floor() else 1
		tiers[tier].append([t, dist, Vector2(sp.x, sp.y).length() if sp.z > 0.0 else 9.0])
	for list: Array in tiers:
		if list.is_empty():
			continue
		var best = _best(pl, list, scan, skip)
		if best:
			return best
	return null

static func _best(pl: Player, list: Array, scan: bool, skip: Node) -> Node3D:
	# Scan visor: closest to the reticle. Combat: nearest, reticle breaks near ties.
	list.sort_custom(func(a, b): return a[2] < b[2] if scan else a[1] < b[1])
	var first: Array = []
	var fallback: Node3D = null
	for e in list:
		if not first.is_empty() and (scan or e[1] - first[1] > T.lock_near_tie):
			break
		if not sees(pl, e[0], pl.tpos(e[0])):
			continue
		if e[0] == skip:
			fallback = e[0]
			continue
		if first.is_empty() or e[2] < first[2]:
			if first.is_empty():
				first = e
			elif not scan:
				first = [e[0], first[1], e[2]]   # keep the nearest distance as the tie reference
	if not first.is_empty():
		return first[0]
	return fallback
