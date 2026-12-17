extends Area3D
## A wall locker you walk up to (CLAUDE PROPOSAL): refills missiles ("arms"),
## energy ("aid") or both ("muster"), as often as you like. It is the guard
## against running dry in a fight that needs missiles: one stands wherever a
## door or a boss needs them. Not a save point. Faces local +Z; origin on the
## floor at the wall.

var kind := "arms"
var scannable := true
var scan_name := "ARMS LOCKER"
var scan_text := ""
var log_cat := "Crusader Records"
var _cool := 0.0
var _glow: StandardMaterial3D
const TEXT := {
	"arms": ["ARMS LOCKER", "Crusader ready-use locker. Stand at it to reload missiles. It restocks itself from the magazine below as long as the ship has power."],
	"aid": ["AID STATION", "Crusader aid station. Stand at it to recharge suit energy. Standard fitting on every deck of a troopship."],
	"muster": ["MUSTER STATION", "Crusader muster station: arms locker and aid station in one. Stand at it to recharge energy and reload missiles. Soldiers form up here before a drop."],
}

func _ready() -> void:
	scan_name = TEXT[kind][0]
	scan_text = TEXT[kind][1]
	if scannable:
		add_to_group("scannable")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.4, 2.4, 2.0)
	cs.shape = sh
	cs.position = Vector3(0, 1.2, 1.1)
	add_child(cs)
	var col := Color(1.0, 0.55, 0.15) if kind == "arms" else (Color(0.4, 0.95, 0.6) if kind == "aid" else Color(0.5, 0.85, 1.0))
	_glow = Util.glow(col, 2.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 1.2, 0.2)), Vector3(1.5, 2.4, 0.4))
	MeshGen.box(st, Transform3D(Basis(), Vector3(-0.6, 1.2, 0.45)), Vector3(0.14, 2.2, 0.14))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0.6, 1.2, 0.45)), Vector3(0.14, 2.2, 0.14))
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.12, 0.6)), Vector3(1.5, 0.24, 0.5))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props.dark_mat()
	add_child(mi)
	Util.part(self, Vector3(0, 1.45, 0.42), Vector3(0.9, 0.5, 0.04), _glow)
	Util.part(self, Vector3(0, 0.26, 0.6), Vector3(1.2, 0.03, 0.3), _glow)

func aim_pos() -> Vector3:
	return global_transform * Vector3(0, 1.45, 0.45)

func is_lockable() -> bool:
	return true

func _physics_process(delta: float) -> void:
	_cool -= delta
	_glow.emission_energy_multiplier = 1.6 + 0.6 * sin(Time.get_ticks_msec() * 0.005)
	if _cool > 0.0:
		return
	for b in get_overlapping_bodies():
		if not b.is_in_group("player"):
			continue
		var did := false
		if kind != "aid" and b.missiles < b.max_missiles and b.has_power("missile"):
			b.refill_missiles(b.max_missiles)
			did = true
		if kind != "arms" and b.energy < b.max_energy:
			b.heal(b.max_energy)
			did = true
		if did:
			_cool = 1.0
			if b.hud:
				b.hud.message("MISSILES RELOADED" if kind == "arms" else ("ENERGY RECHARGED" if kind == "aid" else "ENERGY AND MISSILES RESTORED"))
			Util.flash(get_parent(), aim_pos(), _glow.albedo_color, 0.8, 0.3)
