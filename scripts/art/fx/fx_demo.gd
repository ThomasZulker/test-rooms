extends Node3D
## One of every Fx2 effect on a bare floor, for looking at them without a room:
##   godot --path . --rendering-driver opengl3 res://tools/art2/view.tscn -- --studio \
##       --script=res://scripts/art/fx/fx_demo.gd "0,1.6,6,0,-5"
## FX_ONLY=steam,smoke limits it to those kinds.
const FX := [
	{"kind": "lamp", "pos": [0, 3.0, 0], "color": [1.0, 0.72, 0.42], "energy": 1.5, "range": 8.0},
	{"kind": "halo", "pos": [0, 3.0, 0], "color": [1.0, 0.72, 0.42], "size": 1.5},
	{"kind": "shaft", "pos": [-4, 4.5, -2], "dir": [0.25, -1.0, 0.3], "length": 5.0, "w0": 0.6, "w1": 1.8},
	{"kind": "dust", "pos": [-3.5, 2.0, -1.2], "size": [2, 3, 2], "count": 50},
	{"kind": "steam", "pos": [-2, 0.2, 0], "dir": [0.2, 1, 0], "length": 1.6},
	{"kind": "steam", "pos": [-1, 1.5, 0], "dir": [1, -0.3, 0], "length": 1.2, "period": 3.0},
	{"kind": "sparks", "pos": [1, 2.0, 0], "dir": [0.3, -0.4, 0.5], "period": 2.0, "light": true},
	{"kind": "drip", "pos": [2, 3.0, 0], "fall": 3.0, "period": 3.0},
	{"kind": "fire", "pos": [3.5, 0, 0], "size": 1.0, "light": true},
	{"kind": "smoke", "pos": [3.5, 1.3, 0], "size": 1.0, "glow": 0.8},
	{"kind": "beacon", "pos": [5.5, 2.2, 0], "dir": [0, 1, 0], "period": 1.5, "light": true},
	{"kind": "blink", "pos": [-5, 1.5, 0], "dir": [0, 0, 1], "color": [1.0, 0.6, 0.15], "period": 1.0},
	{"kind": "blink", "pos": [-5.2, 1.5, 0], "dir": [0, 0, 1], "color": [0.45, 0.9, 0.6], "period": 0.6, "duty": 0.3},
	{"kind": "fan", "pos": [-6.5, 1.6, 0], "dir": [0, 0, 1], "radius": 0.5, "rpm": 150},
	{"kind": "screen", "pos": [-8, 1.5, 0], "dir": [0, 0, 1], "w": 0.8, "h": 0.5, "mode": "text"},
	{"kind": "screen", "pos": [-8, 0.9, 0], "dir": [0, 0, 1], "w": 0.4, "h": 0.3, "mode": "wave", "color": [0.5, 0.85, 1.0]},
	{"kind": "screen", "pos": [-7.5, 0.9, 0], "dir": [0, 0, 1], "w": 0.4, "h": 0.3, "mode": "bars"},
	{"kind": "airfield", "pos": [0, 2.5, -5], "dir": [0, 0, 1], "w": 4.4, "h": 5.0, "arch_span": 4.0, "arch_spring": 2.4, "arch_rise": 2.4},
]

func _ready() -> void:
	var only := OS.get_environment("FX_ONLY")
	var list := []
	for fx: Dictionary in FX:
		if only == "" or String(fx.kind) in only.split(","):
			list.append(fx)
	var holder := Fx2.spawn(self, {"fx": list}, OS.get_environment("FX_PROBE") == "alarm")
	if OS.get_environment("FX_STEP") != "":
		Fx2.step = float(OS.get_environment("FX_STEP")) / 4.0
	print("FX ", Fx2.stats(holder))
