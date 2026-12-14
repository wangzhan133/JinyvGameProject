# -*- coding: utf-8 -*-
## 生成平原副本场景 plain.tscn
## 用法：godot --headless --path . --script res://tools/build_plain.gd
extends SceneTree


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes")
	var hero_tex := load("res://assets/pixels/hero_sheet.png") as Texture2D
	if hero_tex == null:
		print("ERROR: assets missing, run --import first")
		quit(1)
		return

	var ground := TileMapLayer.new()
	ground.name = "Ground"

	# 玩家
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.position = Vector2(30 * 16, 20 * 16)
	player.set_script(load("res://tools/hero.gd"))
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	anim.sprite_frames = _make_sprite_frames(hero_tex)
	anim.animation = "idle_S"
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
	player.add_child(cam)

	# 宠物
	var pet := CharacterBody2D.new()
	pet.name = "Pet"
	pet.position = Vector2(30 * 16 - 30, 20 * 16 + 10)
	pet.set_script(load("res://tools/pet.gd"))
	var pet_sprite := Sprite2D.new()
	pet_sprite.texture = load("res://assets/pixels/pet_watercat.png") as Texture2D
	pet.add_child(pet_sprite)
	pet.collision_layer = 0
	pet.collision_mask = 0
	pet.set_meta("instance", PetData.make_instance("watercat", 1, 10, "guzhi"))

	# HUD
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://tools/hud.gd"))
	var label := Label.new()
	label.name = "Label"
	label.position = Vector2(8, 8)
	hud.add_child(label)

	# 主体
	var main := Node2D.new()
	main.name = "Main"
	main.set_script(load("res://tools/plain.gd"))
	main.add_child(ground)
	main.add_child(player)
	main.add_child(pet)
	main.add_child(hud)
	var bag_scene := load("res://scenes/bag_ui.tscn") as PackedScene
	main.add_child(bag_scene.instantiate())

	_set_child_owners(main, main)
	var packed := PackedScene.new()
	packed.pack(main)
	var err := ResourceSaver.save(packed, "res://scenes/plain.tscn")
	print("save plain.tscn: ", err)
	quit(0)


func _make_sprite_frames(tex: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var dirs := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
	for di in dirs.size():
		var idle_name: String = "idle_" + str(dirs[di])
		var walk_name: String = "walk_" + str(dirs[di])
		sf.add_animation(idle_name)
		sf.add_animation(walk_name)
		sf.set_animation_speed(walk_name, 8.0)
		sf.set_animation_loop(walk_name, true)
		for f in 5:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(f * 16, di * 24, 16, 24)
			if f == 0:
				sf.add_frame(idle_name, at)
			sf.add_frame(walk_name, at)
	return sf


func _set_child_owners(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_child_owners(ch, o)
