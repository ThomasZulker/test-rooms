class_name Hit
## One hit, described. Things that can be hurt keep the simple
## hit(dmg, kind) they always had; when they want to know more (where, from
## which way, charged or not, who fired) they read it here during that call.
##   kind: a beam name ("pulse", "arc", "frost", "ember"), "missile", "bomb",
##         or an enemy's own word ("claw", "bolt", ...).

static var pos := Vector3.ZERO
static var dir := Vector3.ZERO
static var charged := false
static var source: Node = null

static func deal(target: Object, dmg: int, kind: String, at := Vector3.ZERO, direction := Vector3.ZERO, is_charged := false, from: Node = null) -> bool:
	if target == null or not is_instance_valid(target) or not target.has_method("hit"):
		return false
	pos = at
	dir = direction
	charged = is_charged
	source = from
	target.hit(dmg, kind)
	source = null
	charged = false
	return true

## Everything with a hit() inside a sphere (bombs, missile splash, shock waves).
static func blast(world: World3D, center: Vector3, radius: float, dmg: int, kind: String, from: Node = null, skip: Array[RID] = []) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	q.shape = sh
	q.transform = Transform3D(Basis(), center)
	q.collide_with_areas = false
	q.exclude = skip
	var seen := {}
	for r in world.direct_space_state.intersect_shape(q, 24):
		var c: Object = r.collider
		if c == null or seen.has(c):
			continue
		seen[c] = true
		var at: Vector3 = c.global_position if c is Node3D else center
		deal(c, dmg, kind, at, (at - center).normalized(), false, from)
