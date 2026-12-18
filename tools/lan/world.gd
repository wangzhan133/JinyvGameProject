extends RefCounted
## 一张地图内的队员。只有房主的角色参与物理模拟，客机按快照更新原有精灵和 HUD。

const UI := preload("res://tools/harbor_ui.gd")
const Replicas := preload("res://tools/lan/replicas.gd")
const CITY_SPAWNS := [Vector2(54, 4), Vector2(-54, 4), Vector2(0, 47)]
const FIELD_SPAWNS := [Vector2(64, -32), Vector2(-64, -32), Vector2(0, 68)]
const Lens := preload("res://tools/pixel/lens.gd")
const Stride := preload("res://tools/pixel/stride.gd")
# 协议 12 的 foot 字段沿用原动作表长度，避免新旧客户端把半步误读成整步。
const WIRE_FRAMES := {"walk": 8, "run": 6, "dash": 5}

var scene: Node2D
var zone := "city"
var _background: SubViewport
var heroes := {}
var pets := {}
var _tags := {}
var _directions: CanvasLayer
var _markers := {}
var _destinations := {}
var _replicas
var _local_layer: int
var _local_mask: int


func setup(map: Node2D, area: String, remote_only := false) -> void:
	zone = area
	scene = map
	if remote_only:
		_background = _new_viewport()
		_background.add_child(scene)
		_remove_local_nodes()
	_directions = CanvasLayer.new()
	_directions.layer = 2
	scene.add_child(_directions)
	if not remote_only:
		_attach_player()


func _attach_player() -> void:
	var hero := scene.get_node("Player") as CharacterBody2D
	var pet := scene.get_node("Pet") as CharacterBody2D
	heroes[Lan.local_id] = hero
	pets[Lan.local_id] = pet
	_local_layer = hero.collision_layer
	_local_mask = hero.collision_mask
	# 角色之间可穿过，仍受地图静态碰撞约束。
	hero.collision_layer = 0
	if Lan.is_guest():
		hero.collision_mask = 0
		hero.set_physics_process(false)
		pet.set_physics_process(false)
		_replicas = Replicas.new()
		scene.add_child(_replicas)
	_add_tag(Lan.local_id)


# 每个后台地图都有独立的物理空间。移交视口时保留原有怪物、攻击、队员及探索进度。
func _new_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.gui_disable_input = true
	Lan.add_child(viewport)
	return viewport


func _remove_local_nodes() -> void:
	scene.set_process_unhandled_input(false)
	if zone != "wild":
		scene.set_physics_process(false)
		if zone=="garden": scene.park_local()
	else:
		scene.get_node("HUD").free()
		scene.get_node("Bag").free()
	scene.get_node("Pet").free()
	scene.get_node("Player").free()


func park() -> void:
	_clear_attacks(1)
	heroes.erase(1)
	pets.erase(1)
	_tags.erase(1)
	if zone == "wild":
		scene.marked_monster = GameState.marked_monster
	_remove_local_nodes()
	_background = _new_viewport()
	_move_scene(_background)


func _move_scene(parent: Node) -> void:
	scene.set_meta("moving_viewport", true)
	scene.reparent(parent, false)
	scene.remove_meta("moving_viewport")


func resume_local() -> void:
	var root := Lan.get_tree().root
	_move_scene(root)
	_background.queue_free()
	_background = null
	scene.set_process_unhandled_input(true)
	if zone != "wild":
		scene._build_actors()
		scene.set_physics_process(true)
		if not GameState.return_message.is_empty():
			scene._show_toast(GameState.return_message, 5.5)
			GameState.return_message = ""
	else:
		GameState.marked_monster = scene.marked_monster
		scene.marked_monster = null
		# 归队时只重建房主的角色、伙伴和界面，不能让上一次出城的冷却及状态带过来。
		var fresh: Node = load(scene.scene_file_path).instantiate()
		for key in ["Player", "Pet", "HUD", "Bag"]:
			scene.add_child(fresh.get_node(key).duplicate())
		fresh.free()
		scene.setup_player()
	_attach_player()


func close_map() -> void:
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	if _background:
		_background.queue_free()
	else:
		scene.queue_free()


func _add_tag(id: int) -> void:
	var hero: Node = heroes[id]
	var color := UI.SEA if id == Lan.local_id else UI.GOLD if id == 1 else Color("b5d9ff")
	var label := UI.label(hero.get_node("Upright"), Rect2(-72, -93, 144, 17), "", 10, color, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(label, Vector2(0.5, 1))
	label.z_as_relative = false
	label.z_index = 3320
	label.add_theme_color_override("font_outline_color", Color("0b1828"))
	label.add_theme_constant_override("outline_size", 3)
	_tags[id] = label
	if id != Lan.local_id:
		var marker := UI.label(_directions, Rect2(8, 0, 181, 17), "", 10, color)
		DisplayConfig.adapt(marker, Vector2.ZERO)
		marker.add_theme_stylebox_override("normal", UI.box(Color("0b2132e6"), UI.EDGE, 2))
		marker.hide()
		_markers[id] = marker
	_update_tag(id)


func _update_tag(id: int) -> void:
	var hero: Node = heroes[id]
	var title: String = ("房主 · " if id == 1 else "") + str(Lan.roster[id])
	if hero.revive_time > 0.0:
		title += "  复起 %ds" % ceili(hero.revive_time)
	elif zone == "wild" and id != Lan.local_id:
		title += "  %d HP" % ceili(hero.hp)
	_tags[id].text = title
	hero.anim.modulate.a = 0.4 if hero.revive_time > 0.0 else 1.0


func update_directions() -> void:
	var top := 38 if zone != "wild" else 119
	for id in _markers:
		var hero: Node2D = heroes[id]
		var marker: Label = _markers[id]
		var screen := hero.get_global_transform_with_canvas().origin
		marker.visible = not Rect2(0, 0, 640, 360).has_point(screen)
		if not marker.visible:
			continue
		var offset: Vector2 = hero.position - heroes[Lan.local_id].position
		var direction := Lens.arrow(hero.get_canvas_transform().basis_xform(offset))
		marker.text = "  %s    %s  %d 格" % [Lan.roster[id], direction, ceili(offset.length() / 16.0)]
		marker.position.y = top
		top += 19


func _add_member(id: int) -> void:
	var hero = load("res://tools/hero.gd").new()
	hero.name = "Crew%d" % id
	hero.peer_id = id
	hero.net_buttons = hero.INPUT_BLOCKED
	hero.net_input_time = Time.get_ticks_msec()
	hero.peaceful = zone != "wild"
	hero.collision_layer = 0
	hero.collision_mask = 1 if Lan.hosting else 0
	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	hero.add_child(anim)
	var inventory = GameState.get_script().new()
	inventory.guest_inventory = true
	hero.inventory = inventory
	hero.add_child(inventory)
	if Lan.hosting:
		var slot := Lan.roster.keys().find(id) - 1
		if zone == "wild":
			hero.position = scene.SPAWN + FIELD_SPAWNS[slot]
		else:
			hero.position = scene._spawn + CITY_SPAWNS[slot]
		var collider := CollisionShape2D.new()
		collider.shape = RectangleShape2D.new()
		collider.shape.size = Vector2(10, 6)
		collider.position.y = 8
		hero.add_child(collider)
		hero.add_to_group("lan_allies")
	scene.add_child(hero)
	hero.set_process_unhandled_input(false)
	hero.set_physics_process(Lan.hosting)
	var pet = load("res://tools/garden_companion.gd" if zone=="garden" else "res://tools/pet.gd").new()
	pet.name = "Companion%d" % id
	pet.collision_layer = 0
	pet.collision_mask = 0
	pet.inventory = inventory
	pet.target = hero
	if Lan.hosting:
		pet.add_to_group("lan_allies")
	scene.add_child(pet)
	pet.set_physics_process(Lan.hosting)
	heroes[id] = hero
	pets[id] = pet
	_add_tag(id)


func equip(id: int, profile: Dictionary) -> void:
	if not heroes.has(id):
		_add_member(id)
	var inventory: Node = heroes[id].inventory
	inventory.hunts_unlocked = profile.hunts
	inventory.player_skills.restore(profile.skills)
	update_equipment(id, profile.weapon, profile.gear, profile.charm)
	inventory.balls = profile.balls
	inventory.dewfruit = profile.fruit
	if inventory.pet_inst != profile.pet:
		inventory.pet_inst = profile.pet
		pets[id]._deploy(profile.pet)


func update_equipment(id: int, weapon: String, gear: Dictionary, charm: String) -> void:
	var inventory: Node = heroes[id].inventory
	inventory.equipped_weapon = weapon
	inventory.restore_gear(gear)
	inventory.equipped_charm = charm if charm in GameState.CHARMS else ""
	heroes[id].refresh_gear()


func _clear_attacks(id: int) -> void:
	for effect in Lan.members(scene, "wave_effects"):
		if effect.get("archer") == heroes[id] or effect.get("owner_pet") == pets[id]:
			effect.set_physics_process(false)
			effect.queue_free()
	for ball in Lan.members(scene, "capture_balls"):
		if ball.thrower == heroes[id]:
			ball.set_physics_process(false)
			ball.queue_free()
	for trap in Lan.members(scene, "spore_traps"):
		if trap.caster == pets[id]:
			trap.set_physics_process(false)
			trap.queue_free()


func remove_member(id: int) -> void:
	if not heroes.has(id):
		return
	_clear_attacks(id)
	for actor in [heroes[id], pets[id]]:
		actor.hide()
		if actor.is_in_group("player"):
			actor.remove_from_group("player")
		_destinations.erase(actor)
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		if actor.is_in_group("lan_allies"):
			actor.remove_from_group("lan_allies")
		actor.queue_free()
	heroes.erase(id)
	pets.erase(id)
	_tags.erase(id)
	_markers[id].queue_free()
	_markers.erase(id)


func dispose() -> void:
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return
	for id in heroes.keys():
		if id != Lan.local_id:
			remove_member(id)
	var hero: Node = heroes[Lan.local_id]
	hero.collision_layer = _local_layer
	hero.collision_mask = _local_mask
	hero.cancel_attack()
	hero.set_physics_process(true)
	pets[Lan.local_id].set_physics_process(true)
	_tags[Lan.local_id].queue_free()
	_directions.queue_free()
	if _replicas:
		_replicas.queue_free()


static func _frame_scale(clip: String) -> float:
	if not WIRE_FRAMES.has(clip):
		return 1.
	return float(Stride.CLIPS[clip].size()) / WIRE_FRAMES[clip]


func snapshot() -> Array:
	var crew := {}
	for id in heroes:
		_update_tag(id)
		var h: Node = heroes[id]
		var p: Node = pets[id]
		var clip: String = h.anim.animation.get_slice("_", 0)
		crew[id] = {
			"sky_minutes": GameState.sky.local_minutes,
			"lock": h.locked_enemy.get_instance_id() if is_instance_valid(h.locked_enemy) else 0,
			"facing": h.facing_vec, "pace": h.anim.speed_scale, "travel": h.weapon_pose.travel,
			"pos": h.position, "dir": h._last_dir, "walk": h.velocity != Vector2.ZERO,
			"stride": clip, "foot": (h.anim.frame + h.anim.frame_progress) / _frame_scale(clip),
			"hp": h.hp, "capacity": h.max_hp, "revive": h.revive_time, "shield": h.shield, "tide": h.tide,
			"flood": h.flood_t, "cmd": h.pet_cmd, "fruit": h.used_fruit,
			"dash": h._dash_cd, "skill": h._skill_cd, "ball": h._catch_cd,
			"balls": h.inventory.available_balls(), "weapon": h.weapon_pose.weapon,
			"attack": h._attack_cd, "aim": h.weapon_pose.aim, "flight": h.weapon_pose.flight,
			"strike": h.strike_area.snapshot(),
			"motion": h.weapon_pose.action, "elapsed": h.weapon_pose.elapsed, "cut": h.weapon_pose.cut,
			"pet": p.position, "moving": p.velocity, "family": p.instance.get("family_id", ""),
			"stage": p._stage, "level": p._last_level, "health": p.hp, "max": p.max_hp,
			"down": p._downed_t, "cooldown": p._skill_cd, "buried": p.concealed()
		}
	return [crew, Replicas.capture(scene) if zone == "wild" else {}]


func apply_snapshot(state: Array) -> void:
	# 即使房主身处另一张地图，客机自己的记录中也有同一个房间时钟。
	var at = state[0].get(Lan.local_id, {}).get("sky_minutes")
	if GameState.sky.valid(at):
		GameState.sky.remote_minutes = at
	for id in heroes.keys():
		if id != Lan.local_id and not state[0].has(id):
			remove_member(id)
	for id in state[0]:
		if not Lan.roster.has(id) or Lan.locations.get(id) != zone:
			continue
		var fresh := not heroes.has(id)
		if fresh:
			_add_member(id)
		var data: Dictionary = state[0][id]
		var h: Node = heroes[id]
		var p: Node = pets[id]
		var same_capacity := is_equal_approx(h.max_hp, data.capacity)
		if not fresh and same_capacity and h.hp > data.hp:
			Combat.damage_number(scene, h.position, h.hp - data.hp, "player")
			Combat.flash(h, Color(2.2, 0.8, 0.8))
		elif not fresh and same_capacity and zone == "wild" and h.hp < data.hp:
			Combat.damage_number(scene, h.position, data.hp - h.hp, "heal")
		if not fresh and h.shield < data.shield:
			p._spawn_ring_fx(data.pos, 27, Color("99e7ff"))
		if id != Lan.local_id:
			h.inventory.equipped_weapon = data.weapon
		h._last_dir = data.dir
		h.facing_vec = data.facing
		h.anim.speed_scale = data.pace
		h.weapon_pose.travel = data.get("travel", Vector2.ZERO)
		var clip: String = data.get("stride", "walk" if data.walk else "idle")
		h.show_motion(clip, data.get("foot", -1.) * _frame_scale(clip))
		if data.dash > h._dash_cd and not fresh:
			h._spawn_afterimage()
		if h.inventory.equipped_weapon == data.weapon:
			h.weapon_pose.flight=data.flight
			h.weapon_pose.pose_at(data.motion, data.aim, data.elapsed, data.get("cut", 0))
			h.strike_area.replay(data.strike)
		# 客机刚换装时可能收到旧快照。保留本地新上限，只同步房主计算的生命比例。
		if id != Lan.local_id:
			h.hp = data.hp
			h.max_hp = data.capacity
		elif zone == "wild":
			h.hp = data.hp if same_capacity else h.max_hp * data.hp / data.capacity
		h.revive_time = data.revive
		h.shield = data.shield
		h.tide = data.tide
		if data.flood > h.flood_t and data.family in ["jelly", "sandcrab"]:
			var jelly: bool = data.family == "jelly"
			var surge := SkillData.get_skill("whale_light" if jelly else "sandstorm")
			p._spawn_ring_fx(data.pet, surge.radius, Color("89f8ea") if jelly else Color("ffc361"))
			Combat.popup_text(scene, data.pet, surge.name, UI.SEA if jelly else UI.GOLD)
		h.flood_t = data.flood
		h.pet_cmd = data.cmd
		h.used_fruit = data.fruit
		h._attack_cd = data.attack
		h._dash_cd = data.dash
		h._skill_cd = data.skill
		h._catch_cd = data.ball
		h.display_balls = data.balls
		_update_tag(id)
		var changed: bool = not data.family.is_empty() and (p._stage != data.stage or p._last_level != data.level)
		if p.instance.get("family_id", "") != data.family or changed:
			var record := PetData.make_instance(data.family, data.stage, data.level, "renzhen")
			p._deploy(record)
		p.visible = not data.family.is_empty() and data.down <= 0
		p.hp = data.health
		p.max_hp = data.max
		p._downed_t = data.down
		p._downed = data.down > 0
		if p.concealed() and not data.buried and data.cooldown > 5.0:
			p._spawn_ring_fx(data.pet, SkillData.get_skill("sand_ambush").radius, Color("ffc361"))
		p.set_buried(data.buried)
		p._skill_cd = data.cooldown
		p.velocity = data.moving
		if not _destinations.has(h):
			h.position = data.pos
			p.position = data.pet
		_destinations[h] = data.pos
		_destinations[p] = data.pet
	if not state[1].is_empty():
		_replicas.apply_state(state[1])
		for id in heroes:
			heroes[id].locked_enemy = _replicas.monsters.get(state[0].get(id, {}).get("lock", 0))


func interpolate(delta: float) -> void:
	# 两次快照间只补画姿态，箭和伤害由房主统一生成。
	for h in heroes.values():
		h.weapon_pose.advance(delta)
	var blend := minf(1.0, delta * 30.0)
	for node in _destinations:
		var goal: Vector2 = _destinations[node]
		if node.position.distance_squared_to(goal) > 6400.0:
			node.position = goal
		else:
			var draw_at: Vector2 = node.position.lerp(goal, blend)
			# 两个合法快照连成的弦也可能穿过凹进的海湾。这时用房主已验证的终点。
			if zone=="wild" and node.is_in_group("player") and not scene.land.can_stand(draw_at+Vector2(0,8)):
				draw_at = goal
			node.position = draw_at
	_replicas.interpolate(blend)
