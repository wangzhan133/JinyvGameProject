extends RefCounted
## 皇城和精灵花园共用非战斗旅人。物理碰撞盒始终位于脚下。

static func traveler(origin: Vector2, bounds: Vector2) -> CharacterBody2D:
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = origin
	player.set_script(load("res://tools/hero.gd"))
	player.set("peaceful", true)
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
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(bounds.x)
	cam.limit_bottom = int(bounds.y)
	cam.position = Vector2(0, -64)
	var zs := OS.get_environment("WL_ZOOM")
	if zs != "":
		cam.zoom = Vector2(float(zs), float(zs))
	player.add_child(cam)
	return player
