extends Node3D
## Small moving parts of the reactor well (scripts/prologue/rooms/lv_reactor.gd).
## One script, picked by `mode`, so that the art pass leaves these nodes alone:
##   "guard"  an unseen cylinder round the well that only the player feels.
##            The rail stops a walk; this stops a jump or a knock over the
##            rail, and it cannot stop a shot (a collision shape would).
##   "beam"   the containment beam between the core and the head above it.
##   "sway"   a broken lifting chain swinging from the crown.

var mode := ""
var radius := 6.55       # guard: how close the player's centre may come to the well's axis
var amp := 0.1           # sway: radians
var speed := 1.0
var phase := 0.0
var t := 0.0

static var _chain: ArrayMesh

## A lifting chain one unit long down local +z (scale z to its length): flat
## links, each turned a quarter to the last.
static func chain_mesh() -> ArrayMesh:
	if _chain == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 44
		for i in n:
			var s := Vector3(0.22, 0.07, 1.3 / n) if i % 2 == 0 else Vector3(0.07, 0.22, 1.3 / n)
			MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0, (i + 0.5) / n)), s)
		_chain = st.commit()
	return _chain

## Stretch a chain mesh instance from a to b (in its parent's space).
static func span(mi: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var z := d / len
	var x := z.cross(Vector3.RIGHT if absf(z.x) < 0.9 else Vector3.UP).normalized()
	mi.transform = Transform3D(Basis(x, z.cross(x), z * len), a)

func _physics_process(delta: float) -> void:
	t += delta
	match mode:
		"guard":
			_guard()
		"sway":
			rotation.x = amp * sin(t * speed + phase)
			rotation.z = amp * 0.6 * sin(t * speed * 0.83 + phase * 2.0)
		"beam":
			var w := 1.0 + amp * sin(t * speed) + amp * 0.5 * sin(t * speed * 3.7 + 1.0)
			scale = Vector3(w, 1.0, w)

func _guard() -> void:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p == null or p.cutscene:
		return
	var c := global_position
	var d := Vector2(p.global_position.x - c.x, p.global_position.z - c.z)
	if d.length() >= radius or p.global_position.y > c.y + 12.0:
		return
	if p.global_position.y < c.y - 1.5:
		# In the well after all: back to the last checkpoint, no harm done.
		p.global_position = p.spawn
		p.velocity = Vector3.ZERO
		return
	var n := d.normalized() if d.length() > 0.05 else Vector2(0, 1)
	p.global_position.x = c.x + n.x * radius
	p.global_position.z = c.z + n.y * radius
	var vr: float = p.velocity.x * n.x + p.velocity.z * n.y
	if vr < 0.0:
		p.velocity.x -= n.x * vr
		p.velocity.z -= n.y * vr
