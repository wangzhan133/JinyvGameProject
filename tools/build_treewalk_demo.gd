# -*- coding: utf-8 -*-
## 生成树妖走路演示场景（30 帧 24fps 循环）
## 用法：godot --headless --path . --script res://tools/build_treewalk_demo.gd
extends SceneTree


func _init() -> void:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("walk")
	sf.set_animation_speed("walk", 24.0)
	sf.set_animation_loop("walk", true)
	for i in range(1, 31):
		var tex := load("res://assets/pixels/treewalk/walk_%02d.png" % i) as Texture2D
		if tex:
			sf.add_frame("walk", tex)

	var root := Node2D.new()
	root.name = "Demo"

	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.17, 0.21)
	bg.size = Vector2(640, 360)
	root.add_child(bg)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = sf
	sprite.animation = "walk"
	sprite.autoplay = "walk"
	sprite.position = Vector2(320, 190)
	sprite.scale = Vector2(4, 4)
	root.add_child(sprite)

	var label := Label.new()
	label.text = "Tree spirit: walk loop (30 frames @ 24fps)"
	label.position = Vector2(12, 8)
	root.add_child(label)

	_set_owners(root, root)
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://scenes/treewalk_demo.tscn")
	print("save treewalk_demo.tscn: ", err)
	quit(0)


func _set_owners(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_owners(ch, o)
