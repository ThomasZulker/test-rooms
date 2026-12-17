extends Node3D
## Test helper for the art viewer:  FX_PROBE=nofx|alarm|normal godot ... --script=res://scripts/art/fx/fx_probe.gd
## Prints Fx2.stats() of the room in the viewer. FX_PROBE=nofx removes the effects (to
## measure what they cost); alarm / normal switch the alarm groups on or off.
## FX_STEP=0.25 makes every view of the viewer exactly that many seconds after the one
## before (the viewer draws four frames per view), FX_CLOCK=12 starts the clock there.
func _ready() -> void:
	var holder := get_parent().get_node_or_null("Fx2") as Node3D
	if holder == null:
		print("FX none")
		return
	if OS.get_environment("FX_STEP") != "":
		Fx2.step = float(OS.get_environment("FX_STEP")) / 4.0
	if OS.get_environment("FX_CLOCK") != "":
		Fx2.clock = float(OS.get_environment("FX_CLOCK"))
	var what := OS.get_environment("FX_PROBE")
	if what == "nofx":
		print("FX removed ", Fx2.stats(holder))
		holder.queue_free()
		return
	if what in ["alarm", "normal"]:
		Fx2.set_alarm(holder, what == "alarm")
	print("FX ", Fx2.stats(holder))
