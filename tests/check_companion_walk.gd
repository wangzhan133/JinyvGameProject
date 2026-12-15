extends SceneTree
## 在游戏实际的同伴、野怪和联机插值使用的画面更新路径上检查动画。

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.sandbox = true
	gs.pet_inst = PetData.make_instance("watercat", 0, 5, "renzhen")
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	var pet := current_scene.get_node("Pet")
	var hero := current_scene.get_node("Player")
	hero.external_move = Vector2.DOWN
	var seen := {}
	for i in 62:
		await physics_frame
		seen[pet._walk.frame] = true
	hero.external_move = Vector2.ZERO
	_check(seen.size() == 6, "自然跟随时完整换帧")
	for i in 18:
		await physics_frame
	_check(pet._walk.frame == 0, "原地停步")
	hero.set_physics_process(false)
	pet.set_physics_process(false)
	# 只改变坐标，验证关闭物理模拟的联机客机也会换帧。
	for family in PetData.families():
		for stage in 3:
			var record := PetData.make_instance(family.id, stage, [5, 12, 24][stage], "renzhen")
			pet._deploy(record)
			_check_cycle(pet, pet._sprite, record.form_name)
	pet._deploy(PetData.make_instance("sandcrab", 1, 12, "renzhen"))
	pet.set_buried(true)
	pet.position += Vector2(16, 0)
	pet._process(0.1)
	_check(pet._walk.frame == 0 and pet._sprite.modulate.a < 0.5, "潜沙隐藏脚步")
	pet._deploy(PetData.make_instance("treant", 0, 5, "guzhi"))
	_check(pet._sprite.modulate.a == 1 and pet._sprite.offset == Vector2.ZERO, "换宠重置姿态")
	change_scene_to_file("res://scenes/plain.tscn")
	await scene_changed
	for enemy in get_nodes_in_group("monsters"):
		enemy.set_physics_process(false)
		enemy._spotted = true
		_check_cycle(enemy, enemy._body_sprite, enemy.monster_name)
	var tree: Node = current_scene._make_monster(Vector2(410, 324), 4)
	current_scene.add_child(tree)
	tree._begin_attack(current_scene.get_node("Player"))
	tree._process(0.1)
	_check(tree._anim2.visible and not tree._body_sprite.visible, "树妖拍地显示攻击帧")
	tree._cancel_attack()
	tree._process(0.1)
	_check(not tree._anim2.visible and tree._body_sprite.visible, "树妖攻击结束切回常态")
	print("[check_companion_walk] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check_cycle(actor: Node2D, sprite: Sprite2D, title: String) -> void:
	var poses := {}
	var bounds_ok := true
	for i in 72:
		actor.position.x += 1.0
		actor._process(1.0 / 60)
		var tile := sprite.texture as AtlasTexture
		if not tile or not tile.atlas:
			bounds_ok = false
			break
		poses[tile.region] = true
		bounds_ok = bounds_ok and Rect2(Vector2.ZERO, tile.atlas.get_size()).encloses(tile.region)
	_check(poses.size() == 6 and bounds_ok, title + " 六帧取样")
	_check(sprite.flip_h, title + " 右行")
	actor.position.x -= 4
	actor._process(1.0 / 60)
	_check(not sprite.flip_h, title + " 左行")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[FAIL] ", message)
