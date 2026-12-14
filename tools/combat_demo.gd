extends Node2D
## M1 战斗演示：自动走位、普攻、闪避、战技，用来录 GIF 验收。
## 运行：
##   godot --path "F:\Game porject\whale_realm" res://scenes/combat_demo.tscn

const T := 16
const MAP_W := 40
const MAP_H := 23

var astar: AStarGrid2D
var player: CharacterBody2D
var _atk_t := 0.0
var _dash_t := 0.0
var _skill_t := 0.0
var _elapsed := 0.0
var _wave2_done := false


func _ready() -> void:
	y_sort_enabled = true
	var gs := get_node_or_null("/root/GameState")
	if gs:
		gs.sandbox = true
	_build_ground()
	_build_astar()
	_build_player()
	_build_pet()
	_build_monsters()
	_build_hud()
	_build_props()


func _build_ground() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/pixels/tiles3.png")
	src.texture_region_size = Vector2i(T, T)
	for ty in 6:
		for tx in 4:
			src.create_tile(Vector2i(tx, ty))
	ts.add_source(src, 0)

	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = ts
	ground.z_index = -20
	for y in MAP_H:
		for x in MAP_W:
			var h := (x * 73856093 + y * 19349663) % 100
			if h < 0:
				h = -h
			var tile := Vector2i(0, 0)
			if h < 10:
				tile = Vector2i(2, 0)
			elif h < 20:
				tile = Vector2i(3, 0)
			elif h < 55:
				tile = Vector2i(1, 0)
			ground.set_cell(Vector2i(x, y), 0, tile)
	add_child(ground)

	var sea := Polygon2D.new()
	sea.polygon = PackedVector2Array([
		Vector2(-40, -40), Vector2(MAP_W * T + 40, -40),
		Vector2(MAP_W * T + 40, MAP_H * T + 40), Vector2(-40, MAP_H * T + 40)
	])
	sea.color = Color(0.06, 0.12, 0.18)
	sea.z_index = -30
	add_child(sea)


func _build_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, MAP_W, MAP_H)
	astar.cell_size = Vector2i(T, T)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()


func _build_player() -> void:
	player = CharacterBody2D.new()
	player.name = "Player"
	player.position = Vector2(MAP_W * T * 0.5, MAP_H * T * 0.5)
	player.set_script(load("res://tools/hero.gd"))
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	player.add_child(anim)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	player.add_child(shape)
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.zoom = Vector2(1.0, 1.0)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP_W * T
	cam.limit_bottom = MAP_H * T
	player.add_child(cam)
	add_child(player)


func _build_pet() -> void:
	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = player.position + Vector2(-30, 10)
	pet.set_script(load("res://tools/pet.gd"))
	pet.set_meta("demo_instance", PetData.make_instance("watercat", 0, 5, "guzhi"))
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/pixels/pet_watercat.png")
	pet.add_child(sprite)
	pet.collision_layer = 0
	pet.collision_mask = 0
	add_child(pet)


func _build_monsters() -> void:
	var spots := [
		[Vector2(200, 160), 0],
		[Vector2(430, 130), 1],
		[Vector2(370, 270), 3],
		[Vector2(160, 300), 2],
	]
	for s in spots:
		_spawn_monster(s[0], int(s[1]))


func _spawn_monster(pos: Vector2, ti: int) -> void:
	var m := CharacterBody2D.new()
	m.position = pos
	m.set_script(load("res://tools/monster.gd"))
	m.set("type_index", ti)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 10)
	shape.shape = rect
	m.add_child(shape)
	add_child(m)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://tools/hud.gd"))
	add_child(hud)


func _build_props() -> void:
	for p in [Vector2(40, 40), Vector2(600, 40), Vector2(40, 330), Vector2(600, 330),
			Vector2(320, 40), Vector2(320, 330)]:
		var tree := Sprite2D.new()
		tree.texture = load("res://assets/pixels/props/tree.png")
		tree.position = p
		tree.z_index = -5
		add_child(tree)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_elapsed += delta
	if not _wave2_done and _elapsed > 6.0:
		_wave2_done = true
		_spawn_monster(player.position + Vector2(150, -60), 0)
		_spawn_monster(player.position + Vector2(-150, 70), 1)
	_atk_t -= delta
	_dash_t -= delta
	_skill_t -= delta

	var nearest: Node2D = null
	var bd := 1e9
	for m in get_tree().get_nodes_in_group("monsters"):
		if not is_instance_valid(m):
			continue
		var d: float = player.global_position.distance_to(m.global_position)
		if d < bd:
			bd = d
			nearest = m

	if nearest == null:
		player.set("external_move", Vector2.ZERO)
		return

	var dir := (nearest.global_position - player.global_position).normalized()
	player.set("external_aim", dir)
	if bd > 52.0:
		player.set("external_move", dir)
	else:
		player.set("external_move", Vector2.ZERO)

	if _atk_t <= 0.0:
		_atk_t = 0.45
		player.call("_attack_at", dir)
	if _dash_t <= 0.0:
		_dash_t = 2.4
		player.call("try_dash", dir.rotated(PI * 0.5))
	if _skill_t <= 0.0:
		_skill_t = 5.5
		player.call("_use_skill")
