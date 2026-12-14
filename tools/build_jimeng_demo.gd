# -*- coding: utf-8 -*-
## 生成即梦角色独立演示场景
## 用法：godot --headless --path . --script res://tools/build_jimeng_demo.gd
extends SceneTree


func _init() -> void:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 24.0)
	sf.set_animation_loop("idle", true)
	for i in range(1, 30):
		var tex := load("res://assets/pixels/jimeng/frame_%02d.png" % i) as Texture2D
		if tex:
			sf.add_frame("idle", tex)

	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = sf
	sprite.animation = "idle"
	sprite.autoplay = "idle"
	sprite.position = Vector2(320, 200)
	sprite.scale = Vector2(4, 4)

	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.17, 0.21)
	bg.size = Vector2(640, 360)

	var label := Label.new()
	label.text = "Jimeng character demo: 12 frames @ 8fps"
	label.position = Vector2(12, 8)

	var root := Node2D.new()
	root.name = "Demo"
	root.add_child(bg)
	root.add_child(sprite)
	root.add_child(label)
	_set_owners(root, root)

	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://scenes/jimeng_demo.tscn")
	print("save jimeng_demo.tscn: ", err)
	quit(0)


func _set_owners(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_set_owners(ch, o)
