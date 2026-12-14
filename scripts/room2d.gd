extends Node2D
## 2D greybox test room built from the ASCII map below (one character = one 32 px tile).
##   #  solid      M  missile block      B  bomb block
##   P  start      T  drone target       S  missile expansion
## Edit the map and press play to try a new layout.

const TILE := 32
const MAP := [
	"################################################################################",
	"#.......................................................#......................#",
	"#.......................................................#......................#",
	"#.............................................T.........M......................#",
	"#.......................................................M......................#",
	"#.......................................................M..................S...#",
	"#.............T...................#####...######################################",
	"#.................................#............................................#",
	"#.............................#...#............................................#",
	"#.............................#...#...................................T........#",
	"############..................#...#............................................#",
	"#.....................#####...#...#...######...................................#",
	"#.............................#...#...........................######...........#",
	"#.............................#...#............................................#",
	"#..............######.........#...#............................................#",
	"#.............................#...#...........######..................######...#",
	"#.............................#...#.....................T......................#",
	"#......######.................#...#............................................#",
	"#.............................#...#............................................#",
	"#.............................#...#..######...........#####.####################",
	"#................######...T...#...#.........................####################",
	"#.............................#...#.........................####################",
	"#.............................#...#.........................#############.....##",
	"#........######...............#...#.........######..........#############.....##",
	"#.............................#...#.........................#############.....##",
	"#.................................#.........................#############.....##",
	"#...P.............................#...............................B........S...#",
	"################################################################################",
	"################################################################################",
	"################################################################################",
]

var player: CharacterBody2D
var hud: Control
var solid := {}

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.045))
	_background()
	var tiles := Node2D.new()
	tiles.set_script(preload("res://scripts/tiles2d.gd"))
	add_child(tiles)
	var start := Vector2.ZERO
	for r in MAP.size():
		var row: String = MAP[r]
		var c := 0
		while c < row.length():
			var ch := row[c]
			var pos := Vector2(c * TILE, r * TILE)
			if ch == "#":
				var run := 1
				while c + run < row.length() and row[c + run] == "#":
					run += 1
				_solid(pos, Vector2(run * TILE, TILE))
				for i in run:
					tiles.cells.append(Vector2i(c + i, r))
				c += run
				continue
			elif ch == "M" or ch == "B":
				var b := StaticBody2D.new()
				b.set_script(preload("res://scripts/breakable2d.gd"))
				b.need = "missile" if ch == "M" else "bomb"
				b.position = pos + Vector2(TILE, TILE) / 2.0
				add_child(b)
			elif ch == "T":
				var t := StaticBody2D.new()
				t.set_script(preload("res://scripts/target2d.gd"))
				t.center = pos + Vector2(TILE, TILE) / 2.0
				t.position = t.center
				add_child(t)
			elif ch == "S":
				var s := Area2D.new()
				s.set_script(preload("res://scripts/pickup2d.gd"))
				s.position = pos + Vector2(TILE / 2.0, TILE / 2.0)
				add_child(s)
			elif ch == "P":
				start = pos + Vector2(TILE / 2.0, TILE)
			c += 1
	tiles.queue_redraw()
	player = CharacterBody2D.new()
	player.set_script(preload("res://scripts/player2d.gd"))
	player.position = start
	add_child(player)
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP[0].length() * TILE
	cam.limit_bottom = MAP.size() * TILE
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	cam.zoom = Vector2(1.5, 1.5)
	cam.set_script(preload("res://scripts/cam2d.gd"))
	cam.target = player
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(preload("res://scripts/hud2d.gd"))
	hud.player = player
	layer.add_child(hud)
	player.hud = hud
	var touch := Control.new()
	touch.set_script(preload("res://scripts/touch.gd"))
	touch.stick_actions = ["p2_left", "p2_right", "p2_up", "p2_down"]
	touch.buttons = [
		{"label": "JUMP", "action": "p2_jump", "pos": Vector2(0.9, 0.8), "r": 50.0},
		{"label": "FIRE", "action": "p2_fire", "pos": Vector2(0.78, 0.86), "r": 44.0},
		{"label": "ANGLE", "action": "p2_angle", "pos": Vector2(0.8, 0.64), "r": 36.0},
		{"label": "MSL", "action": "p2_missile", "pos": Vector2(0.92, 0.58), "r": 36.0},
		{"label": "MENU", "action": "menu", "pos": Vector2(0.95, 0.08), "r": 30.0},
	]
	layer.add_child(touch)
	hud.message("Down twice = Morph Ball. Hold RB + fire = missile.")

func _solid(pos: Vector2, size: Vector2) -> void:
	var b := StaticBody2D.new()
	b.position = pos + size / 2.0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	b.add_child(cs)
	add_child(b)

func _background() -> void:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(0.4, 0.4)
	p.z_index = -10
	var bg := Node2D.new()
	bg.set_script(preload("res://scripts/bg2d.gd"))
	p.add_child(bg)
	add_child(p)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_tree().change_scene_to_file("res://menu.tscn")
