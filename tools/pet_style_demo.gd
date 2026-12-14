extends Node2D
## 第一批精灵战斗风格演示：每 5 秒换一只，自动战斗，用来录 GIF。
## 运行：godot --path "F:\Game porject\whale_realm" res://scenes/pet_style_demo.tscn

const T := 16
const MAP_W := 40
const MAP_H := 23

var astar: AStarGrid2D
var player: CharacterBody2D
var pet: CharacterBody2D

var _families := ["watercat", "emberfox", "rock", "treant"]
var _names := ["水滴猫", "小火狐", "岩壳虫", "树妖"]
var _roles := ["风筝炮台", "突进刺客", "嘲讽坦克", "阵地控制"]
var _types := [[4, 0, 1], [2, 4, 3], [0, 3, 2], [1, 0, 2]]
var _idx := -1
var _elapsed := 0.0
var _atk_t := 0.0
var _dash_t := 0.0
var _skill_t := 0.0
var _banner: Label


func _ready() -> void:
	y_sort_enabled = true
	var gs := get_node_or_null("/root/GameState")
	if gs:
		gs.sandbox = true
		gs.respawn_pos = Vector2(MAP_W * T * 0.5, MAP_H * T * 0.5)
	_build_ground()
	_build_astar()
	_build_player()
	_build_pet()
	_build_hud()
	_build_props()
	_switch(0)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_elapsed += delta
	_atk_t -= delta
	_dash_t -= delta
	_skill_t -= delta

	if _elapsed >= 5.0:
		_switch((_idx + 1) % _families.size())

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
	player.set("external_move", Vector2.ZERO)
	player.set("_invuln", 0.5)
	if _atk_t <= 0.0:
		_atk_t = 1.0
		player.call("_attack_at", dir)
	if _dash_t <= 0.0:
		_dash_t = 2.6
		player.call("try_dash", dir.rotated(PI * 0.5))
	if _skill_t <= 0.0:
		_skill_t = 7.0
		player.call("_use_skill")


func _switch(i: int) -> void:
	_idx = i
	_elapsed = 0.0
	var gs := get_node_or_null("/root/GameState")
	if gs:
		gs.pet_inst = PetData.make_instance(_families[i], 0, 5, "guzhi")
		gs.pet_index = 0
	player.pet_cmd = 1
	if pet and is_instance_valid(pet):
		pet.set("_downed", false)
		pet.set("_downed_t", 0.0)
		pet.visible = true
		pet.set("_skill_cd", 0.0)
		pet.set("_rooted", false)
		pet.position = player.position + Vector2(-30, 10)
	for m in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(m):
			m.queue_free()
	for ti in _types[i]:
		var off := Vector2(randf_range(-150, 150), randf_range(-110, 110))
		if off.length() < 95.0:
			off = off.normalized() * 120.0 if off.length() > 1.0 else Vector2(120, 0)
		_spawn_monster(player.position + off, int(ti))
	Combat.popup_text(self, player.position + Vector2(0, -54),
		"%s · %s" % [_names[i], _roles[i]], Color(0.75, 0.95, 1.0), 18)
	if _banner:
		_banner.text = "%s · %s" % [_names[i], _roles[i]]


func _spawn_monster(pos: Vector2, ti: int) -> void:
	var m := CharacterBody2D.new()
	m.position = Vector2(
		clampf(pos.x, 32.0, MAP_W * T - 32.0),
		clampf(pos.y, 32.0, MAP_H * T - 32.0)
	)
	m.set_script(load("res://tools/monster.gd"))
	m.set("type_index", ti)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 10)
	shape.shape = rect
	m.add_child(shape)
	add_child(m)


# ---------------------------------------------------------------- 场景搭建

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
	player.set("speed", 0.0)
	player.set("dash_speed", 0.0)
	player.collision_layer = 0
	player.collision_mask = 0
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	player.add_child(anim)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	player.add_child(shape)
	add_child(player)

	var cam := Camera2D.new()
	cam.name = "ArenaCamera"
	cam.position = Vector2(MAP_W * T * 0.5, MAP_H * T * 0.5)
	cam.zoom = Vector2(1.5, 1.5)
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP_W * T
	cam.limit_bottom = MAP_H * T
	add_child(cam)


func _build_pet() -> void:
	pet = CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = player.position + Vector2(-30, 10)
	pet.set_script(load("res://tools/pet.gd"))
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/pixels/pet_watercat.png")
	pet.add_child(sprite)
	pet.collision_layer = 0
	pet.collision_mask = 0
	add_child(pet)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://tools/hud.gd"))
	add_child(hud)

	_banner = Label.new()
	_banner.position = Vector2(210, 4)
	_banner.size = Vector2(220, 22)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei"])
	f.font_weight = 700
	_banner.add_theme_font_override("font", f)
	_banner.add_theme_font_size_override("font_size", 16)
	_banner.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	_banner.add_theme_constant_override("outline_size", 4)
	_banner.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.08, 0.95))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_banner)


func _build_props() -> void:
	for p in [Vector2(40, 40), Vector2(600, 40), Vector2(40, 330), Vector2(600, 330),
			Vector2(320, 40), Vector2(320, 330)]:
		var tree := Sprite2D.new()
		tree.texture = load("res://assets/pixels/props/tree.png")
		tree.position = p
		tree.z_index = -5
		add_child(tree)
