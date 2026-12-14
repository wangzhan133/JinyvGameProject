# -*- coding: utf-8 -*-
## 生成树妖演示场景（idle 31 帧 + attack 81 帧）
## 用法：godot --headless --path . --script res://tools/build_tree_demo.gd
extends SceneTree


func _init() -> void:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 24.0)
	sf.set_animation_loop("idle", true)
	for i in range(1, 32):
		var tex := load("res://assets/pixels/tree/idle_%02d.png" % i) as Texture2D
		if tex:
			sf.add_frame("idle", tex)
	sf.add_animation("attack")
	sf.set_animation_speed("attack", 24.0)
	sf.set_animation_loop("attack", false)
	for i in range(1, 82):
		var tex := load("res://assets/pixels/tree/atk_%02d.png" % i) as Texture2D
		if tex:
			sf.add_frame("attack", tex)

	var root := Node2D.new()
	root.name = "Demo"
	root.set_script(load("res://tools/tree_demo.gd"))

	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.17, 0.21)
	bg.size = Vector2(640, 360)
	root.add_child(bg)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = sf
	sprite.animation = "idle"
	sprite.position = Vector2(320, 190)
	sprite.scale = Vector2(3, 3)
	root.add_child(sprite)

	var label := Label.new()
	label.text = "Tree spirit: idle loop + ground-spike attack"
	label.position = Vector2(12, 8)
	root.add_child(label)

	_set_owners(root, root)
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://scenes/tree_demo.tscn")
	print("save tree_demo.tscn: ", err)
	quit(0)


func _set_owners(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_owners(ch, o)
