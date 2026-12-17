class_name ArtEnv
## The look of the air in a v2 art room: background, ambient (for props, the arm
## cannon and enemies: baked walls ignore it), fog, glow, exposure, sun.
## A room's build script writes it into the sidecar ("env" in
## assets/art2/rooms/<room>[_alarm].json); rooms without art return {} and keep
## the engine's default.
##
##   ArtEnv.preset(room_id) -> Dictionary     keys: bg_color, ambient_color, ambient_energy, fog_color,
##       fog_density, glow_intensity, glow_bloom, glow_threshold, exposure, sun_color, sun_energy, sun_dir
##   ArtEnv.apply(environment, sun, room_id)  for code that owns no preset table of its own

const KEYS_COLOR := ["bg_color", "ambient_color", "fog_color", "sun_color"]
## Interiors are lit by their bake and their lamps: no sun unless the room asks for one.
const INDOORS := {"sun_color": Color(1, 1, 1), "sun_energy": 0.0, "sun_dir": Vector3(-0.3, -0.87, -0.4)}

static func alarm_on() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var game: Node = tree.get_first_node_in_group("game")
	if game != null and game.has_method("flag"):
		return bool(game.flag("lv_escape"))
	var st: Node = tree.root.get_node_or_null("State")
	if st != null and st.has_method("flag"):
		return bool(st.flag("lv_escape"))
	return false

static func preset(room_id: String, alarm = null) -> Dictionary:
	if not Art2.has_room(room_id):
		return {}
	var esc: bool = alarm_on() if alarm == null else bool(alarm)
	var name := room_id + "_alarm" if esc and Art2.has_room(room_id + "_alarm") else room_id
	var raw: Dictionary = Art2.sidecar(name).get("env", {})
	var out := INDOORS.duplicate()
	for k: String in raw:
		var v = raw[k]
		if v is Array and v.size() >= 3:
			out[k] = Color(v[0], v[1], v[2]) if k in KEYS_COLOR else Vector3(v[0], v[1], v[2])
		else:
			out[k] = float(v)
	return out

static func apply(env: Environment, sun: DirectionalLight3D, room_id: String, alarm = null) -> void:
	var e := preset(room_id, alarm)
	if e.is_empty() or env == null:
		return
	if e.has("bg_color"):
		env.background_mode = Environment.BG_COLOR
		env.background_color = e.bg_color
	if e.has("ambient_color"):
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = e.ambient_color
	if e.has("ambient_energy"):
		env.ambient_light_energy = e.ambient_energy
	if e.has("fog_color"):
		env.fog_light_color = e.fog_color
	if e.has("fog_density"):
		env.fog_enabled = e.fog_density > 0.0
		env.fog_density = e.fog_density
	env.glow_enabled = true
	if e.has("glow_intensity"):
		env.glow_intensity = e.glow_intensity
	if e.has("glow_bloom"):
		env.glow_bloom = e.glow_bloom
	if e.has("glow_threshold"):
		env.glow_hdr_threshold = e.glow_threshold
	if e.has("exposure"):
		env.tonemap_exposure = e.exposure
	if sun != null:
		sun.light_color = e.sun_color
		sun.light_energy = e.sun_energy
		sun.visible = e.sun_energy > 0.0
