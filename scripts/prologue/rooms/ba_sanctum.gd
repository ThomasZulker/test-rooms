extends RefCounted
## FURNACE SANCTUM (CLAUDE PROPOSAL): the climax of the prologue. A round
## furnace shaft 34 m across in the old temple under Whitewall. In the floor
## (y -40) the pit and the fire; round it the Circle of twelve Readers, the
## First Reader on his rostrum to the north, Cade kneeling to the west. Round
## the wall twelve tall niches between heavy piers: what stood in them has
## been chiselled flat and limewashed, and four of them have feed chutes
## driven through them into the fire. Above, filling the shaft, hangs the
## Last Word: a bell 18 m across the mouth and 30 m tall, its lip at y -24.
## The hunter comes in by DB1 onto a balcony in the south bay (y -30), level
## with the eyes of what is forming in the fire, and can go no further: the
## scene is played from here, and ends when the balcony's middle falls into
## the quench spillway under it.
## Local frame (P.BASTION): shaft axis x 0, z -46. Angles as kit.round_shaft:
## 0 = +x (east), 90 = +z (south, the balcony), 270 = -z (north, the rostrum).
## Scripted nodes: "Ritual" (scripts/prologue/ritual.gd), "Bell", "BalconyMid"
## (ba_balcony.gd), "BalconyHold" (ba_hold.gd), "Sere", "CadeBound",
## "Circle1".."Circle12", "NightLouvres".

const Kit := preload("res://scripts/prologue/kit.gd")
const Th := preload("res://scripts/prologue/things.gd")
const P := preload("res://scripts/prologue/pro_rooms.gd")
const M := preload("res://scripts/prologue/ba_parts.gd")
const Ritual := preload("res://scripts/prologue/ritual.gd")
const Balcony := preload("res://scripts/prologue/ba_balcony.gd")
const Hold := preload("res://scripts/prologue/ba_hold.gd")

const A := Vector3(0, 0, -46)       # shaft axis
const RW := 17.0                    # the shaft face (pier fronts)
const RN := 19.0                    # backs of the niches
const FLOOR := -40.0
const BAL := -30.0                  # balcony floor
const LIP := -24.0                  # the bell's mouth
const CORNICE := -23.7              # top of the niche tier
const SPRING := 11.6                # niche arches spring this far above the floor
const BAY0 := 67.5                  # the south bay (the balcony) spans these angles
const BAY1 := 112.5
const PIER := 8.0                   # degrees of wall each pier takes
const NICHE := (360.0 - (BAY1 - BAY0) - 13.0 * PIER) / 12.0
const FRONT_Z := -28.0              # the balcony's front edge
const BELL_TOP := 6.5               # where the bell hangs from
const CIRCLE_R := 8.0

const BELL_SHADER := "
shader_type spatial;
uniform float pulse = -1.0;
uniform float gain = 0.0;
uniform float heat = 1.0;
varying vec3 lp;
float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
void vertex() {
	lp = VERTEX;
}
void fragment() {
	float t = clamp(-lp.y / 30.5, 0.0, 1.0);
	vec3 dirn = normalize(vec3(lp.x, 0.0, lp.z) + vec3(0.0001));
	float streak = vnoise(vec3(dirn.x * 14.0, lp.y * 0.22, dirn.z * 14.0));
	float patch = vnoise(vec3(dirn.x * 4.0, lp.y * 0.45 + 3.0, dirn.z * 4.0));
	vec3 bronze = mix(vec3(0.33, 0.2, 0.085), vec3(0.5, 0.33, 0.14), streak);
	bronze = mix(bronze, vec3(0.2, 0.26, 0.2), smoothstep(0.55, 0.85, patch) * 0.4);
	ALBEDO = bronze;
	METALLIC = 0.6;
	ROUGHNESS = 0.38 + 0.22 * streak;
	float band = exp(-pow((t - (1.0 - pulse)) / 0.07, 2.0)) * gain;
	float lipglow = smoothstep(0.8, 1.0, t) * heat;
	EMISSION = vec3(1.0, 0.5, 0.14) * (band * 2.4 + lipglow * 0.1);
}
"

static func niche_deg(i: int) -> float:
	return BAY1 + PIER + NICHE / 2.0 + (PIER + NICHE) * i

static func pier_deg(j: int) -> float:
	return BAY1 + PIER / 2.0 + (PIER + NICHE) * j

static func build(rb: RefCounted) -> void:
	var k := Kit.new(rb, P.BASTION)
	M.keepers(k, Color(0.1, 0.045, 0.02), 0.011, Color(0.16, 0.19, 0.3), 0.3)
	_floor(k)
	_tier(k)
	_drum(k)
	_tribune(k)
	_chutes(k)
	_bell(k)

	# ---- lights: 5 lamps (the fire's own light belongs to the Ritual) ----
	for d: float in [210.0, 330.0]:
		k.lamp(M.pol(A, d, 12.5, -3.0), Color(0.45, 0.62, 1.0), 5.5, 24)          # night through the louvres, far side
	for d: float in [35.0, 145.0]:
		k.lamp(M.pol(A, d, 12.5, -3.0), Color(0.45, 0.62, 1.0), 3.5, 22)
	k.lamp(Vector3(0, -26.4, -24.6), Color(0.5, 0.68, 1.0), 1.6, 7.5)               # the door behind you

	# ---- the people ----
	var circle: Array = []
	for i in 12:
		var d := 15.0 + 30.0 * i
		var p := M.pol(A, d, CIRCLE_R, FLOOR)
		var to := Vector3(A.x, 0, A.z) - Vector3(p.x, 0, p.z)
		circle.append(Th.actor(k, p, atan2(-to.x, -to.z), "reader", "Circle%d" % (i + 1)))
		k.anchor("prop", p, to.normalized(), "worn place in the old floor: one of twelve where someone has stood, for far longer than the Order has been here")
	var sere: Node3D = Th.actor(k, Vector3(0, FLOOR + 0.6, -57), PI, "sere", "Sere", "", "", "sere")
	var cade: Node3D = Th.actor(k, Vector3(-8.5, FLOOR, -46), -PI / 2, "cade", "CadeBound")
	cade.kneel(true)

	# ---- the ritual ----
	var rit := Node3D.new()
	rit.set_script(Ritual)
	rit.name = "Ritual"
	rit.position = k.o + P.PT.sanctum_fire
	k.root.add_child(rit)
	rit.actors = {"sere": sere, "cade": cade, "circle": circle}

	# ---- scans from the balcony ----
	Th.spot(k, Vector3(CIRCLE_R, FLOOR + 2.7, -46), "sanctum_circle", "", "", "Iconoclast Logs")
	Th.spot(k, Vector3(0, FLOOR + 3.0, -46), "sanctum_fire")
	Th.spot(k, Vector3(0, LIP + 0.25, -46 + 9.3), "last_word")
	Th.checkpoint(k, Vector3(0, BAL + 1.6, -25.5), Vector3(13, 3.2, 5), P.PT.sanctum_balcony + Vector3(0, 0.1, 0))
	var hold := Node.new()
	hold.set_script(Hold)
	hold.name = "BalconyHold"
	hold.front_z = k.o.z + FRONT_Z + 0.34
	hold.floor_y = k.o.y + BAL
	hold.x_min = k.o.x - 7.0
	hold.x_max = k.o.x + 7.0
	k.root.add_child(hold)
	k.finish()

# ---------------- floor, pit, rostrum ----------------
static func _floor(k) -> void:
	k.sec("floor")
	M.ledge(k, A, 0, 360, 5.6, RW + 0.1, FLOOR, 1.0, "brick", "soot", false)
	M.ledge(k, A, 0, 360, 5.0, 5.6, FLOOR + 0.5, 1.5, "scraped", "soot", false)            # the pit's kerb
	M.cone(k, "soot", A, 5.0, FLOOR + 0.5, 4.8, FLOOR - 3.0, true, 32, true)
	M.disc(k, "soot", A + Vector3(0, FLOOR - 3.0, 0), 0.0, 4.9, Vector3.UP, 24, true)
	M.disc(k, "soot", A + Vector3(0, FLOOR + 0.02, 0), 5.6, 6.5, Vector3.UP, 40)             # scorched ring
	M.disc(k, "scraped", A + Vector3(0, FLOOR + 0.02, 0), 7.1, 8.9, Vector3.UP, 48)          # the ring the Circle stands on
	for i in 12:
		M.disc(k, "soot", M.pol(A, 15.0 + 30.0 * i, CIRCLE_R, FLOOR + 0.035), 0.0, 0.62, Vector3.UP, 10)
	for i in 24:                                                                           # rays in the paving, pit to wall
		var d := 7.5 + 15.0 * i
		k.obox(M.pol(A, d, 13.0, FLOOR + 0.012), M.wall_basis(d), Vector3(0.16, 0.03, 8.0), "soot")
	# Quench channel: from the pit south to the spillway under the balcony.
	k.box(Vector3(0, FLOOR + 0.02, -34.9), Vector3(1.3, 0.05, 10.6), "soot", false)
	for i in 9:
		k.box(Vector3(0, FLOOR + 0.06, -30.4 - 1.1 * i), Vector3(1.5, 0.06, 0.12), "iron", false)
	k.box(Vector3(0, FLOOR + 0.3, -40.7), Vector3(1.3, 0.5, 0.8), "soot", false)             # its notch in the kerb
	k.anchor("prop", Vector3(0, FLOOR, -34.9), Vector3(0, 0, 1), "quench channel in the floor, dry and scorched, grated over: from the pit to the spillway under the balcony")
	# The First Reader's rostrum, north.
	k.box(Vector3(0, FLOOR + 0.15, -57.3), Vector3(6.6, 0.3, 5.2), "scraped")
	k.box(Vector3(0, FLOOR + 0.45, -57.4), Vector3(4.6, 0.3, 3.6), "scraped")
	k.obox(Vector3(0, FLOOR + 1.15, -55.95), Basis(), Vector3(1.0, 1.1, 0.5), "scraped")
	k.obox(Vector3(0, FLOOR + 1.76, -55.9), Basis(Vector3.RIGHT, 0.35), Vector3(1.1, 0.06, 0.7), "soot")
	k.anchor("prop", Vector3(0, FLOOR + 1.8, -55.9), Vector3(0, 0, 1), "reading desk: a plain block of limewashed stone, on it one slate of tallies. No book, no mark")
	# The Order's banner on the north pier behind him: plain red, no device.
	var bd := pier_deg(6)
	k.obox(M.pol(A, bd, RW - 0.1, -31.6), M.wall_basis(bd), Vector3(2.0, 11.6, 0.06), "banner")
	k.obox(M.pol(A, bd, RW - 0.16, -25.7), M.wall_basis(bd), Vector3(2.5, 0.12, 0.12), "iron")
	k.anchor("banner", M.pol(A, bd, RW - 0.15, -31.6), -M.rdir(bd), "the Order's banner: plain red cloth the height of the pier, no device of any kind")

# ---------------- the niche tier: 13 piers, 12 niches ----------------
static func _tier(k) -> void:
	var chord := 2.0 * RW * sin(deg_to_rad(NICHE / 2.0))
	var rc := RW * cos(deg_to_rad(NICHE / 2.0))
	var h := CORNICE - FLOOR
	for j in 13:
		k.sec("tier%d" % (j / 5))
		var d := pier_deg(j)
		var b := M.wall_basis(d)
		k.obox(M.pol(A, d, RW + 1.15, FLOOR + h / 2.0), b, Vector3(2.4, h, 2.3), "scraped", true)
		k.obox(M.pol(A, d, RW + 1.0, FLOOR + 0.7), b, Vector3(2.9, 1.4, 2.7), "scraped", true)          # plinth
		k.obox(M.pol(A, d, RW + 1.0, FLOOR + SPRING - 0.2), b, Vector3(2.8, 0.55, 2.6), "scraped")        # impost
		k.obox(M.pol(A, d, RW - 0.04, FLOOR + 3.4), b, Vector3(2.42, 4.0, 0.1), "soot")                  # smoke-black to head height and over
	for i in 12:
		k.sec("tier%d" % (i / 5))
		var d := niche_deg(i)
		var b := M.wall_basis(d)
		var half := NICHE / 2.0 + 0.6
		M.cone(k, "brick", A, RN, FLOOR, RN, CORNICE, true, 3, true, d - half, d + half)
		M.ledge(k, A, d - half, d + half, RW - 0.05, RN + 0.1, FLOOR, 1.0, "brick", "soot", false)
		var c := M.pol(A, d, rc, FLOOR)
		k.arch(c, M.rdir(d), chord, SPRING, 3.4, 0.5, 0.8, "scraped", false)
		M.spandrel(k, c + M.rdir(d) * 0.1, M.tdir(d), chord, SPRING, 3.4, h, -M.rdir(d), "scraped")
		k.vault(c, M.pol(A, d, RN + 0.1, FLOOR), chord, SPRING, 3.4, 3.0, "soot", false, false, false)
		k.obox(M.pol(A, d, RN - 0.85, FLOOR + 0.7), b, Vector3(3.3, 1.4, 1.7), "scraped", true)          # the plinth it stood on
		var piped := i in [3, 4, 7, 8]                                                    # a feed chute comes through this one
		var top := 7.6 if piped else 8.6
		# What is left: a tall blank field, proud of the wall, chiselled flat and limewashed.
		k.obox(M.pol(A, d, RN - 0.2, FLOOR + 1.4 + top / 2.0), b, Vector3(2.5, top, 0.42), "scraped")
		if not piped:
			var g0 := M.pol(A, d, RN - 0.41, FLOOR + 1.4 + top)
			k.tri("scraped", g0 - M.tdir(d) * 1.25, g0 + M.tdir(d) * 1.25, g0 + Vector3(0, 1.5, 0), -M.rdir(d))
		k.anchor("emblem_scraped", M.pol(A, d, RN - 0.45, FLOOR + 5.5), -M.rdir(d), "niche %d of 12: a standing figure twice life size, chiselled flat and limewashed. Chisel marks under the wash, nothing else" % (i + 1))
	k.sec("cornice")
	M.ledge(k, A, BAY1, BAY0 + 360.0, RW - 0.55, RN + 0.3, CORNICE + 0.6, 0.6, "scraped", "scraped", false)

# ---------------- the shaft above: drum, pilasters, louvres, yoke ----------------
static func _drum(k) -> void:
	k.sec("drum_lo")
	k.round_shaft(A, RW + 0.4, CORNICE + 0.6, -18.5, 48, [[67.0, 113.0]], "brick")
	k.round_shaft(A, RW + 0.4, -18.5, -8.0, 48, [], "brick")
	k.poly("soot", [M.pol(A, 67.5, RW + 0.4, -18.5), M.pol(A, 78.75, RW + 0.4, -18.5), M.pol(A, 90.0, RW + 0.4, -18.5), M.pol(A, 101.25, RW + 0.4, -18.5), M.pol(A, 112.5, RW + 0.4, -18.5)], Vector3.DOWN)
	k.sec("drum_hi")
	k.round_shaft(A, RW + 0.4, -8.0, 10.0, 48, [], "soot")
	M.ledge(k, A, 0, 360, RW - 0.1, RW + 0.4, -8.0, 0.5, "scraped", "scraped", false)
	M.disc(k, "soot", A + Vector3(0, 10.0, 0), 0.0, RW + 0.4, Vector3.DOWN, 32, true)
	for j in 13:
		var d := pier_deg(j)
		k.sec("drum_lo")
		k.obox(M.pol(A, d, RW + 0.2, -15.6), M.wall_basis(d), Vector3(2.2, 15.2, 0.6), "scraped")
		k.sec("drum_hi")
		k.obox(M.pol(A, d, RW + 0.2, 1.0), M.wall_basis(d), Vector3(2.2, 18.0, 0.6), "scraped")
		k.obox(M.pol(A, d, RW - 0.3, 5.0), M.wall_basis(d), Vector3(1.6, 1.4, 1.6), "scraped")           # corbels under the yoke ring
	# The yoke the bell hangs from: two iron beams wall to wall, and a ring beam.
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(0, 7.3, -46 + sz * 2.6), Vector3(2.0 * RW + 0.6, 1.4, 1.1), "iron", false)
		k.box(Vector3(sz * 2.6, 7.3, -46), Vector3(1.0, 1.0, 2.0 * RW + 0.6), "iron", false)
	M.ledge(k, A, 0, 360, RW - 1.0, RW + 0.4, 6.4, 0.7, "iron", "iron", false)
	k.anchor("prop", Vector3(0, 7.3, -46), Vector3.DOWN, "yoke: iron beams across the top of the shaft; the Last Word hangs from them")
	# Louvres high in the drum: the night outside, and the only cold light.
	var n: Node3D = Th.dyn(k, "NightLouvres", A)
	var night := StandardMaterial3D.new()
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	night.albedo_color = Color(0.1, 0.16, 0.34)
	for d: float in [35.0, 145.0, 210.0, 330.0]:
		for s in 3:
			var dd := d - 4.4 + 4.4 * s
			var q := Util.part(n, M.pol(Vector3.ZERO, dd, RW + 0.36, -0.5), Vector3(0.85, 8.0, 0.05), night)
			q.basis = M.wall_basis(dd)
			k.obox(M.pol(A, dd, RW + 0.3, -0.5), M.wall_basis(dd), Vector3(1.25, 8.6, 0.3), "soot")
			for by in 4:
				k.obox(M.pol(A, dd, RW + 0.1, -3.6 + 2.0 * by), M.wall_basis(dd) * Basis(Vector3.RIGHT, 0.5), Vector3(1.0, 0.06, 0.5), "iron")
		k.anchor("window", M.pol(A, d, RW + 0.3, -0.5), -M.rdir(d), "louvres high in the shaft: three tall slits, night sky beyond, cold light on the bell's shoulder")

# ---------------- the south bay: balcony, spillway ----------------
static func _tribune(k) -> void:
	k.sec("tribune")
	k.door_wall(Vector3(0, -24.3, -22.5), Vector3(15.0, 12.6, 1.0), "brick")
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 7.0, -29.25, -26.65), Vector3(1.0, 21.5, 7.3), "brick")           # the bay's side walls
		k.box(Vector3(sx * 6.95, -32.0, -30.1), Vector3(1.5, 16.0, 1.3), "scraped")          # its jambs, seen from the floor
		k.box(Vector3(sx * 6.95, -39.3, -30.1), Vector3(1.9, 1.4, 1.7), "scraped")
		k.box(Vector3(sx * 4.75, BAL - 0.3, -25.5), Vector3(3.5, 0.6, 5.0), "scraped", true, true)   # balcony wings
		k.box(Vector3(sx * 4.85, -35.3, -26.65), Vector3(3.3, 9.4, 7.3), "brick")            # what the wings stand on
		k.box(Vector3(sx * 5.0, BAL + 0.45, -27.8), Vector3(3.0, 0.9, 0.4), "scraped")       # parapet, where it still stands
		k.box(Vector3(sx * 3.32, BAL + 0.3, -27.8), Vector3(0.36, 0.6, 0.4), "scraped")
		for c in 2:                                                                        # corbels under the front edge
			k.obox(Vector3(sx * (3.9 + 1.8 * c), BAL - 1.0, -28.25), Basis(Vector3.RIGHT, 0.5), Vector3(0.6, 1.0, 1.2), "scraped")
	k.arch(Vector3(0, BAL, -30.1), Vector3(0, 0, 1), 13.0, 6.0, 5.0, 0.9, 1.3, "scraped", false)
	M.spandrel(k, Vector3(0, BAL, -30.3), Vector3(1, 0, 0), 13.0, 6.0, 5.0, 11.5, Vector3(0, 0, -1), "brick")
	k.vault(Vector3(0, BAL, -23.0), Vector3(0, BAL, -30.3), 13.0, 6.0, 5.0, 7.3, "soot", false, false, true)
	for z: float in [-25.4, -27.8]:
		k.arch(Vector3(0, BAL, z), Vector3(0, 0, 1), 13.0, 6.0, 5.0, 0.5, 0.6, "scraped", false)
	k.arch(Vector3(0, BAL, -23.6), Vector3(0, 0, 1), 7.0, 3.6, 2.6, 0.55, 0.8, "scraped")     # the door's own arch
	k.anchor("arch", Vector3(0, BAL, -23.6), Vector3(0, 0, -1), "flue door: a plain pointed arch in limewashed stone")
	k.anchor("arch", Vector3(0, BAL, -30.1), Vector3(0, 0, -1), "the south bay: a 13 m pointed arch opening onto the shaft, the balcony inside it. Seen from the floor it is the twelfth-and-a-half bay, cut through later for the furnace door")
	# The quench spillway: a slot under the balcony's middle, going down out of sight.
	k.sec("spill")
	k.box(Vector3(0, -51.5, -22.6), Vector3(7.4, 42.0, 0.8), "soot")
	k.box(Vector3(0, -56.5, -30.0), Vector3(7.4, 33.0, 0.8), "soot")
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 3.7, -56.5, -26.3), Vector3(1.0, 33.0, 7.4), "soot")
	k.floor_rect(-3.2, 3.2, -29.6, -23.0, -72.0, "soot", 1.0)
	k.box(Vector3(0, FLOOR - 0.5, -29.3), Vector3(6.4, 1.0, 0.7), "brick")
	for i in 9:
		k.box(Vector3(-2.8 + 0.7 * i, -35.3, -29.75), Vector3(0.12, 9.4, 0.12), "iron", false)
	for y: float in [-38.0, -35.3, -32.6]:
		k.box(Vector3(0, y, -29.75), Vector3(6.4, 0.12, 0.14), "iron", false)
	k.blocker(Vector3(0, -35.3, -29.75), Vector3(6.4, 9.4, 0.4))
	k.anchor("prop", Vector3(0, -60, -26.3), Vector3.DOWN, "quench spillway: a square shaft under the balcony, black, wet, a long way down. The fall ends the prologue")
	# The middle of the balcony: its own scripted piece, solid until it is told to fall.
	var mid := Node3D.new()
	mid.set_script(Balcony)
	mid.name = "BalconyMid"
	mid.position = k.o + Vector3(0, BAL, -23.0)
	k.root.add_child(mid)
	var stone: Material = Kit.mat("scraped")
	var pieces: Array = []
	for spec in [[Vector3(-1.62, -0.3, -2.5), Vector3(2.72, 0.6, 4.96)], [Vector3(1.4, -0.3, -1.4), Vector3(3.16, 0.6, 2.76)], [Vector3(1.4, -0.3, -3.92), Vector3(3.16, 0.6, 2.12)]]:
		var c := Node3D.new()
		c.position = spec[0]
		mid.add_child(c)
		Util.part(c, Vector3.ZERO, spec[1], stone)
		pieces.append(c)
	# stumps of the parapet along its front (they fall with it)
	for st in [[-2.7, 0.5], [-2.2, 0.34], [-1.3, 0.2], [1.5, 0.18], [2.3, 0.36], [2.8, 0.55]]:
		var owner_piece: Node3D = pieces[0] if st[0] < 0.0 else pieces[2]
		Util.part(owner_piece, Vector3(st[0], st[1] / 2.0, -4.8) - owner_piece.position + Vector3(0, 0, 0), Vector3(0.44, st[1], 0.38), stone)
	var body := StaticBody3D.new()
	body.name = "Col"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6.0, 0.6, 5.0)
	cs.shape = sh
	cs.position = Vector3(0, -0.3, -2.5)
	body.add_child(cs)
	mid.add_child(body)
	mid.setup(body, pieces)
	k.anchor("prop", Vector3(0, BAL, -25.5), Vector3.UP, "balcony, middle 6 m: cracked right across, parapet gone. This is the piece that falls (node BalconyMid)")

# ---------------- feed chutes ----------------
static func _chutes(k) -> void:
	k.sec("chutes")
	var n := 0
	for i: int in [3, 4, 7, 8]:
		n += 1
		var d := niche_deg(i)
		var top := M.pol(A, d, RN - 0.3, -28.4)
		var bot := M.pol(A, d, 5.75, -37.7)
		var run := bot - top
		var b := Basis.looking_at(run.normalized(), Vector3.UP)
		k.obox((top + bot) / 2.0, b, Vector3(1.5, 0.14, run.length()), "iron")
		for s: float in [-1.0, 1.0]:
			k.obox((top + bot) / 2.0 + b * Vector3(s * 0.75, 0.3, 0), b, Vector3(0.1, 0.6, run.length()), "iron")
		k.obox(M.pol(A, d, RN - 0.25, -27.9), M.wall_basis(d), Vector3(2.3, 2.6, 0.5), "soot")           # the hole it was driven through
		for f: float in [0.38, 0.74]:                                                     # trestles
			var p := top + run * f
			for s: float in [-1.0, 1.0]:
				var foot := Vector3(p.x, FLOOR, p.z) + M.tdir(d) * (s * 1.3)
				var headp := p + M.tdir(d) * (s * 0.6) - Vector3(0, 0.1, 0)
				k.obox((foot + headp) / 2.0, Basis.looking_at((headp - foot).normalized(), M.rdir(d)), Vector3(0.18, 0.18, foot.distance_to(headp)), "iron")
			k.obox(Vector3(p.x, (p.y + FLOOR) / 2.0, p.z), M.wall_basis(d), Vector3(1.9, 0.14, 0.14), "iron")
		k.anchor("prop", bot, -M.rdir(d), "feed chute %d of 4, iron, on trestles: what comes down it is already broken small. Splintered board, torn cloth, flakes of gilt on the lip. No whole object" % n)

# ---------------- the Last Word ----------------
static func _bell(k) -> void:
	var bell: Node3D = Th.dyn(k, "Bell", Vector3(0, BELL_TOP, -46))
	var up := Basis(Vector3.RIGHT, -PI / 2)
	var h := BELL_TOP - LIP                                     # 30.5 m from the yoke to the lip
	var out := [Vector2(8.2, 0.0), Vector2(9.0, 0.0), Vector2(9.08, 0.45), Vector2(8.85, 1.3), Vector2(8.95, 1.45), Vector2(8.95, 1.7), Vector2(8.6, 1.85),
		Vector2(8.0, 3.2), Vector2(7.15, 6.0), Vector2(6.5, 9.6), Vector2(6.62, 9.75), Vector2(6.62, 10.1), Vector2(6.42, 10.25),
		Vector2(5.95, 15.0), Vector2(5.65, 20.0), Vector2(5.77, 20.15), Vector2(5.77, 20.5), Vector2(5.6, 20.65), Vector2(5.5, 24.0),
		Vector2(5.2, 26.0), Vector2(4.4, 27.5), Vector2(3.0, 28.5), Vector2(1.9, 28.9), Vector2(1.9, 29.6), Vector2(0.0, 29.6)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, -h, 0)), out, 56)
	st.generate_tangents()
	var shell := MeshInstance3D.new()
	shell.name = "Bronze"
	shell.mesh = st.commit()
	var sh := Shader.new()
	sh.code = BELL_SHADER
	var bronze := ShaderMaterial.new()
	bronze.shader = sh
	shell.material_override = bronze
	bell.add_child(shell)
	bell.set_meta("bronze", bronze)
	# inside: dark, lit only by the fire under it
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.lathe(st, Transform3D(up, Vector3(0, -h, 0)), [Vector2(0.0, 27.6), Vector2(3.6, 26.8), Vector2(4.6, 24.0), Vector2(4.9, 20.0), Vector2(5.2, 15.0), Vector2(5.7, 10.0), Vector2(6.35, 6.0), Vector2(7.15, 3.2), Vector2(7.9, 1.2), Vector2(8.2, 0.0)], 56)
	st.generate_tangents()
	var inner := MeshInstance3D.new()
	inner.name = "Inside"
	inner.mesh = st.commit()
	var dark := Util.mat(Color(0.2, 0.13, 0.08), 0.0, false)
	dark.roughness = 0.8
	dark.metallic = 0.3
	Looks.made.append(dark)
	inner.material_override = dark
	bell.add_child(inner)
	# headstock and the loops it hangs by
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshGen.box(st, Transform3D(Basis(), Vector3(0, 0.1, 0)), Vector3(7.4, 1.5, 2.6))
	for sx: float in [-1.0, 1.0]:
		MeshGen.box(st, Transform3D(Basis(Vector3.BACK, sx * 0.5), Vector3(sx * 1.2, -0.75, 0)), Vector3(0.7, 1.5, 1.4))
		MeshGen.box(st, Transform3D(Basis(Vector3.RIGHT, sx * 0.5), Vector3(0, -0.75, sx * 1.0)), Vector3(1.4, 1.5, 0.7))
	st.generate_tangents()
	var hs := MeshInstance3D.new()
	hs.name = "Headstock"
	hs.mesh = st.commit()
	hs.material_override = Kit.mat("iron")
	bell.add_child(hs)
	# shots stop on it
	var body := StaticBody3D.new()
	body.name = "Col"
	for c in [[9.0, 0.0, 3.0], [7.6, 3.0, 7.0], [6.4, 7.0, 15.0], [5.8, 15.0, 26.0], [3.6, 26.0, 29.4]]:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = c[0]
		cyl.height = c[2] - c[1]
		cs.shape = cyl
		cs.position = Vector3(0, -h + (c[1] + c[2]) / 2.0, 0)
		body.add_child(cs)
	bell.add_child(body)
	k.anchor("prop", Vector3(0, LIP + 15.0, -46), Vector3.DOWN, "the Last Word: a bell 18 m across the mouth and 30 m tall, one casting, plain: three raised bands and nothing else. No clapper, no rope. Bronze, streaked, green in patches")
