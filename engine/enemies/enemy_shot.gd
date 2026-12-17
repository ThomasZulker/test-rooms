extends Node3D
## A slow enemy bolt: flies straight, hurts the hunter on contact, bursts on
## the first wall. Enemies fire it with Enemy.shoot(); anything else can too:
##   var s := Node3D.new(); s.set_script(preload("res://engine/enemies/enemy_shot.gd"))
##   s.dir = ...; s.speed = 12.0; s.dmg = 8; s.exclude = [get_rid()]; s.position = from
##   Game.inst.world.fx.add_child(s)
## The wall it will hit is found with one ray when it is fired, so a bolt in
## flight costs a distance test per tick and nothing else.

const RADIUS := 0.22

var dir := Vector3.FORWARD
var speed := 12.0
var dmg := 8
var life := 4.0
var color := Color(1.0, 0.35, 0.25)
var exclude := []            # RIDs the bolt passes through (the shooter)

var _pl: Player
var _left := -1.0            # metres to the wall, found on the first tick

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = EnemyLook.mesh("bolt", func(st: SurfaceTool): EnemyLook.ball(st, Vector3.ZERO, Vector3.ONE * RADIUS, 6, 3))
	mi.material_override = EnemyLook.glow("bolt_" + color.to_html(false), color.lerp(Color.WHITE, 0.35), 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	BeamFX.sprite(self, color, RADIUS * 5.0)

func _physics_process(delta: float) -> void:
	if _pl == null:
		_pl = Ent.player()
		if _pl == null:
			return
	if _pl.cutscene:
		return
	if _left < 0.0:
		_find_wall()
	life -= delta
	var step := speed * delta
	_left -= step
	if life <= 0.0 or _left <= 0.0:
		_burst(global_position + dir * maxf(_left + step, 0.0))
		return
	global_position += dir * step
	if Util.touching(_pl, global_position, RADIUS + 0.03):
		_pl.hurt(dmg, global_position)
		_burst(global_position)

func _find_wall() -> void:
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * speed * life, Enemy.WORLD)
	var skip: Array[RID] = [_pl.get_rid()]
	for r in exclude:
		skip.append(r)
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_left = from.distance_to(hit.position) if hit else speed * life + 1.0

func _burst(at: Vector3) -> void:
	Util.flash(get_parent(), at, color, 0.8)
	queue_free()
