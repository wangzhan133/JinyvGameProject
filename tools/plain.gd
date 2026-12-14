extends "res://tools/field.gd"

@export var world_seed: int = 1234


func _ready() -> void:
	generate()


func generate() -> void:
	field_name = "平原"
	var grid := _ground(world_seed)
	# 石头（精灵 + 碰撞），偶尔几个
	var stones := rng.randi_range(5, 8)
	for i in stones:
		var sx := rng.randi_range(3, map_w - 5)
		var sy := rng.randi_range(3, map_h - 5)
		if absi(sx - map_w / 2) < 5 and absi(sy - map_h / 2) < 5:
			continue
		for dy in 2:
			for dx in 2:
				grid[(sy + dy) * map_w + (sx + dx)] = 0
		add_child(_make_rock(Vector2(sx * 16 + 16, sy * 16 + 16)))

	_populate(grid, [[0, 0], [3, 3], [1, 6]])


func _make_rock(pos: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/pixels/props/rock.png")
	body.add_child(sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 10)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	body.add_child(shape)
	return body
