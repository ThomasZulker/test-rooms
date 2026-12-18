extends Node3D
## Something to collect by walking into it: a missile expansion, an energy
## tank, a martyr's relic, or a suit power. Gone for good once taken.
##   kind   "missile" | "energy_tank" | "relic" | a power name ("morph", "varia", ...)
##   flag   story flag set when taken (a relic given none sets "relic_1", as before)

const Kit := preload("res://engine/entities/kit.gd")
const ONCE := true
const MISSILES := 5        # what one expansion adds
const REACH := 0.65        # the old 0.8 m touch area (Util.touching adds the body's own width)

var kind := "missile"
var flag := ""
var persist_key := ""
var scannable := true
var scan_name := ""
var scan_text := ""
var taken := false
var _mesh: MeshInstance3D
var _color := Color.WHITE
var _t := 0.0

static var _looks := {}    # look name -> [Mesh, Material, Color]

## missile, energy_tank and relic have their own shape; every power shares one.
static func look_of(k: String) -> Array:
	var key := k if k in ["missile", "energy_tank", "relic"] else "power"
	if _looks.has(key):
		return _looks[key]
	var m: Mesh
	var col: Color
	match key:
		"missile":
			var pm := PrismMesh.new()
			pm.size = Vector3(0.5, 0.7, 0.5)
			m = pm
			col = Color(0.3, 1.0, 0.6)
		"energy_tank":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.2
			cm.bottom_radius = 0.2
			cm.height = 0.55
			cm.radial_segments = 6
			cm.rings = 1
			m = cm
			col = Color(0.6, 0.55, 1.0)
		"relic":
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.6
			sm.radial_segments = 6
			sm.rings = 2
			m = sm
			col = Color(1.0, 0.82, 0.45)
		_:
			var om := SphereMesh.new()     # four sides, one ring: an octahedron
			om.radius = 0.3
			om.height = 0.7
			om.radial_segments = 4
			om.rings = 1
			m = om
			col = Color(1.0, 0.6, 0.25)
	_looks[key] = [m, Util.glow(col, 2.5), col]
	return _looks[key]

func _ready() -> void:
	if persist_key != "" and State.is_taken(persist_key):
		taken = true
		set_process(false)
		set_physics_process(false)
		queue_free()
		return
	add_to_group("pickups")
	if scannable:
		add_to_group("scannable")
	if kind == "relic" and flag == "":
		flag = "relic_1"
	_describe()
	var look := look_of(kind)
	_color = look[2]
	_mesh = Kit.mesh(self, look[0], look[1])
	var l := OmniLight3D.new()
	l.light_color = _color
	l.light_energy = 1.5
	l.omni_range = 5.0
	add_child(l)

func _describe() -> void:
	var title := ""
	var text := ""
	match kind:
		"missile":
			title = "MISSILE EXPANSION"
			text = "Ordnance module. Increases missile capacity by %d." % MISSILES
		"energy_tank":
			title = "ENERGY TANK"
			text = "Sealed energy cell. Raises the suit's energy capacity by %d and fills it." % T.tank_energy
		"relic":
			title = "MARTYR'S RELIC"
			text = "Kept here for one who would come. Whoever laid it down did not leave this place again."
		_:
			title = Player.POWER_NAMES.get(kind, kind.to_upper())
			text = "Suit module, intact. Taking it brings the %s online." % title.capitalize()
	if scan_name == "":
		scan_name = title
	if scan_text == "":
		scan_text = text

func is_lockable() -> bool:
	return scannable and not taken

func _process(delta: float) -> void:
	_t += delta
	_mesh.rotation.y += delta * 2.0
	_mesh.position.y = sin(_t * 3.0) * 0.15

func _physics_process(_delta: float) -> void:
	var p := Kit.player()
	if p == null or taken or p.dead:
		return
	if Util.touching(p, global_position, REACH):
		_take(p)

func _take(p: Player) -> void:
	taken = true
	Perf.note("pickup")
	match kind:
		"missile":
			p.add_missiles(MISSILES)
		"energy_tank":
			p.add_energy_tank()
		"relic":
			Kit.message("MARTYR'S RELIC RECOVERED")
		_:
			if p.powers.has(kind):
				p.set_power(kind, true, false)
				Kit.message("%s ACQUIRED" % Player.POWER_NAMES.get(kind, kind.to_upper()))
			else:
				push_error("pickup: unknown kind '%s'" % kind)
	if persist_key != "":
		State.take(persist_key)
	if flag != "":
		State.set_flag(flag)
	Kit.flash(self, global_position, _color, 2.0, 0.4)
	queue_free()
