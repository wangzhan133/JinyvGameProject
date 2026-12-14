extends "res://tools/field.gd"

@export var world_seed: int = 777


func _ready() -> void:
	generate()


func generate() -> void:
	field_name = "树林"
	var grid := _ground(world_seed)
	# 树林：随机 18-26 棵（树精灵 + 碰撞）
	var tree_count := rng.randi_range(18, 26)
	var placed := 0
	var tries := 0
	while placed < tree_count and tries < 400:
		tries += 1
		var tx := rng.randi_range(2, map_w - 5)
		var ty := rng.randi_range(2, map_h - 5)
		if absi(tx - map_w / 2) < 6 and absi(ty - map_h / 2) < 6:
			continue
		var free := true
		for dy in 3:
			for dx in 3:
				if grid[(ty + dy) * map_w + (tx + dx)] == 0:
					free = false
			if not free:
				break
		if not free:
			continue
		for dy in 3:
			for dx in 3:
				grid[(ty + dy) * map_w + (tx + dx)] = 0
		add_child(_make_tree(Vector2(tx * 16 + 24, ty * 16 + 16)))
		placed += 1

	_populate(grid, [[2, 2], [4, 4], [1, 5]])


func _make_tree(pos: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = pos + Vector2(0, 24)
	body.collision_layer = 1
	body.collision_mask = 0
	var sprite := Sprite2D.new()
	sprite.position.y = -24
	sprite.texture = load("res://assets/pixels/props/tree.png")
	body.add_child(sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 8)
	shape.shape = rect
	body.add_child(shape)
	return body
