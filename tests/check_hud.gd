extends SceneTree
## 用游戏实际 HUD 和出战记录验证头像、换宠、进化与力竭回场。
const Art := preload("res://tools/tide_art.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.guest_inventory = true
	var cat := PetData.make_instance("watercat", 0, 11, "renzhen")
	var fox := PetData.make_instance("emberfox", 1, 14, "renzhen")
	gs._restore({"caught": [cat, fox], "pet_index": 0})
	for zone in ["plain", "forest", "arena"]:
		change_scene_to_file("res://scenes/" + zone + ".tscn")
		await scene_changed
		var pet := current_scene.get_node("Pet")
		var hero := current_scene.get_node("Player")
		var hud := current_scene.get_node("HUD")
		for enemy in get_nodes_in_group("monsters"):
			enemy.set_physics_process(false)
		hero.set_physics_process(false)
		pet.set_physics_process(false)
		hero.shield = 25.0
		hero.hp = hero.max_hp / 2.0
		hero.tide = 24
		await process_frame
		await process_frame
		_check(hud._hero_face.picture.texture.atlas == Art.HERO_SHEET and hud._hero_face.is_visible_in_tree(),
			zone + " 主角头像")
		_check(hud._pet_face.is_visible_in_tree() and hud._pet_face.picture.texture != null, zone + " 伙伴头像")
		_check(hud._hero_face.get_rect().end.x < hud._health.position.x
			and hud._pet_face.get_rect().end.x < hud._partner.position.x
			and not hud._hero_face.get_rect().intersects(hud._pet_face.get_rect()), zone + " 头像不遮挡血条")
		_check(hud._health.size.x == hud.BAR_WIDTH * 0.5 and hud._shield_text.text == "护盾 25"
			and is_equal_approx(hud._tide.size.x, hud.TIDE_WIDTH * 0.24), zone + " 生命、护盾和潮汐")
		_check(hud._health.get_rect().end.y <= hud._tide_text.position.y
			and hud._tide_text.get_rect().end.y <= hud._pet_value.position.y
			and hud._pet_value.get_rect().end.y <= hud._partner.position.y, zone + " 潮汐与生命行间距")
		var panel: Panel = hud._hero_face.get_parent()
		_check(Rect2(Vector2.ZERO, panel.size).encloses(hud._hero_face.get_rect())
			and Rect2(Vector2.ZERO, panel.size).encloses(hud._pet_face.get_rect()), zone + " 头像落在面板内")
		if zone == "plain":
			_switch(gs, hud, pet)
		if zone == "forest":
			_all_forms(hud, pet)
	print("[check_hud] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(1 if failures else 0)


func _switch(gs: Node, hud: Node, pet: Node) -> void:
	var face: Node = hud._pet_face
	var first: Texture2D = face.picture.texture
	gs.pet_inst.level = 12
	PetData.refresh_growth(gs.pet_inst)
	pet._physics_process(1.0 / 60.0)
	hud._update_partner()
	_check(face.picture.texture != first and hud._pet_text.text.begins_with("潮汐猫"), "原地进化换头像")
	var evolved: Texture2D = face.picture.texture
	hud._update_partner()
	_check(is_same(evolved, face.picture.texture), "普通帧复用贴图")
	gs.select_pet(1)
	pet._physics_process(1.0 / 60.0)
	hud._update_partner()
	_check(face.picture.texture != evolved and hud._pet_text.text.begins_with("焰尾狐"), "换宠同步")
	pet.take_damage(100000)
	hud._update_partner()
	_check(face.visible and face.picture.modulate != Color.WHITE and hud._partner.size.x == 0
		and hud._cmd.text.contains("力竭"), "力竭保留暗色头像和倒计时")
	pet.restore_for_wave()
	hud._update_partner()
	_check(face.picture.modulate == Color.WHITE and hud._partner.size.x == hud.BAR_WIDTH, "回场恢复头像和血条")
	gs.select_pet(-1)
	pet._physics_process(1.0 / 60.0)
	hud._update_partner()
	_check(not face.visible and face.picture.texture == null and hud._pet_value.text.is_empty(), "撤下伙伴清除头像和生命")
	gs.select_pet(0)
	pet._physics_process(1.0 / 60.0)
	hud._update_partner()
	_check(face.visible and face.picture.texture.region == evolved.region, "重新出战时恢复正确头像")


func _all_forms(hud: Node, pet: Node) -> void:
	for family in PetData.families():
		var regions := {}
		for stage in 3:
			pet._deploy(PetData.make_instance(family.id, stage, [5, 12, 24][stage], "renzhen"))
			hud._update_partner()
			var tile := hud._pet_face.picture.texture as AtlasTexture
			var sheet := Art.REEF_SHEET if family.id in ["jelly", "sandcrab"] else Art.PET_SHEET
			_check(tile != null and tile.atlas == sheet and Rect2(Vector2.ZERO, sheet.get_size()).encloses(tile.region)
				and not regions.has(tile.region), pet.instance.form_name + " 头像取样")
			if tile:
				regions[tile.region] = true


func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", title)
