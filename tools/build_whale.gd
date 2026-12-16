# -*- coding: utf-8 -*-
## M0a-01/02/03/04：构建鲸域 2D 工程骨架
## 用法（在项目目录）：
##   godot --headless --path . --script res://tools/build_whale.gd
extends SceneTree

func _init() -> void:
	print("building whale_realm skeleton ...")
	DirAccess.make_dir_recursive_absolute("res://scenes")
	var ground := TileMapLayer.new()
	ground.name = "Ground"

	# ---- 玩家 ----
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = Vector2(20 * 16, 12 * 16)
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

	# ---- 相机 ----
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.position_smoothing_enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 40 * 16
	cam.limit_bottom = 23 * 16
	player.add_child(cam)

	# ---- 出战宠物（跟随） ----
	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = Vector2(20 * 16, 12 * 16)
	pet.set_script(load("res://tools/pet.gd"))
	var pet_tex := load("res://assets/pixels/pet_watercat.png") as Texture2D
	var pet_sprite := Sprite2D.new()
	pet_sprite.texture = pet_tex
	pet.add_child(pet_sprite)
	# 宠物不参与碰撞（没有碰撞体，layer/mask 也清掉）
	pet.collision_layer = 0
	pet.collision_mask = 0
	var inst: Dictionary = PetData.make_instance("watercat", 1, 10, "guzhi")
	pet.set_meta("instance", inst)

	# ---- HUD ----
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://tools/hud.gd"))
	var label := Label.new()
	label.name = "Label"
	label.position = Vector2(8, 8)
	hud.add_child(label)

	# ---- 主体 ----
	var main := Node2D.new()
	main.name = "Main"
	main.set_script(load("res://tools/dungeon.gd"))
	main.add_child(ground)
	main.add_child(player)
	main.add_child(pet)
	main.add_child(hud)
	# 背包（Tab）
	var bag_scene := load("res://scenes/bag_ui.tscn") as PackedScene
	var bag := bag_scene.instantiate()
	main.add_child(bag)

	var packed := PackedScene.new()
	_set_child_owners(main, main)
	packed.pack(main)
	var err := ResourceSaver.save(packed, "res://scenes/main.tscn")
	print("save main.tscn: ", err)
	quit(0)


func _set_child_owners(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_child_owners(ch, o)
