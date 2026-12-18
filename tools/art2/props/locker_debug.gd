extends Node3D
## Viewer setup (tools/art2/view.tscn --script=res://tools/art2/props/locker_debug.gd --studio):
## the three kinds of locker side by side, a grate and a crate beside them.
func _ready() -> void:
	var x := -2.0
	for kind: String in ["arms", "aid", "muster"]:
		var l := Art2.load_prop("locker_cr")
		l.set("kind", kind)
		add_child(l)
		l.position = Vector3(x, 0, 0)
		x += 2.0
	var g := Art2.load_prop("grate_cr")
	add_child(g)
	g.position = Vector3(4.2, 0.55, 0.3)
	var c := Art2.load_prop("crate")
	c.set("vary_facing", false)
	add_child(c)
	c.position = Vector3(-4.0, 0, 0.6)
