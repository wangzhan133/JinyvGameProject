extends Node2D
## 野怪与投射物使用房主的实例编号。每帧完整描述存活对象，丢包后也能自动补齐和移除。

const Arrow := preload("res://tools/arrow.gd")
const Bolt := preload("res://tools/skills/water_bolt.gd")
const Telegraph := preload("res://tools/combat/telegraph.gd")
const Trap := preload("res://tools/skills/spore_trap.gd")
const Ball := preload("res://tools/ball.gd")

var monsters := {}
var _effects := {}
var _destinations := {}


static func capture(field: Node) -> Dictionary:
	var enemies := {}
	var effects := {}
	for m in Lan.members(field, "monsters"):
		if m.is_queued_for_deletion():
			continue
		enemies[m.get_instance_id()] = {
			"type": m.type_index, "pos": m.position, "hp": m.hp, "max": m.max_hp,
			"affix": m.affix, "barrier": m.barrier, "status": m.statuses,
			"alert": m._spotted, "marked": Lan.marks(field).marked_monster == m,
			"anim": m._anim2.animation if m._is_treant else &"",
			"frame": m._anim2.frame if m._is_treant else 0
		}
		if is_instance_valid(m._tele):
			_record_warning(effects, m._tele)
	for fx in Lan.members(field, "wave_effects"):
		if fx.is_queued_for_deletion():
			continue
		if fx is Arrow:
			var owner_id := int(fx.archer.peer_id) if is_instance_valid(fx.archer) else -1
			effects[fx.get_instance_id()] = ["arrow",fx.position,fx.rotation,fx.origin,fx.path,owner_id if fx.show_point else -1]
		elif fx is Bolt:
			effects[fx.get_instance_id()] = ["bolt", fx.position, fx.skill_id]
		elif fx is Telegraph:
			_record_warning(effects, fx)
	for trap in Lan.members(field, "spore_traps"):
		effects[trap.get_instance_id()] = ["trap", trap.position, trap._age, trap._mature]
	for ball in Lan.members(field, "capture_balls"):
		effects[ball.get_instance_id()] = ["ball", ball.position]
	return {"enemies": enemies, "effects": effects, "hunt": field.hunt_name, "started": field.hunt_started,
		"progress": field.progress, "completed": field.completed, "hunt_type": field._hunt_type}


static func _record_warning(effects: Dictionary, tele: Node) -> void:
	effects[tele.get_instance_id()] = ["warning", tele.position, tele.kind, tele.dir,
		tele.radius, tele.length, tele.duration, tele.color, tele._t]


func _prune(nodes: Dictionary, present: Dictionary) -> void:
	for id in nodes.keys():
		if not present.has(id):
			var node: Node = nodes[id]
			_destinations.erase(node)
			if node.is_in_group("monsters"):
				node.remove_from_group("monsters")
			node.queue_free()
			nodes.erase(id)


func apply_state(state: Dictionary) -> void:
	var field := get_parent()
	field.monsters_left = state.enemies.size()
	field.hunt_name = state.hunt
	field.hunt_started = state.started
	field.progress = state.progress
	field.completed = state.completed
	field._hunt_type = state.hunt_type
	GameState.marked_monster = null
	_prune(monsters, state.enemies)
	for id in state.enemies:
		var data: Dictionary = state.enemies[id]
		if not monsters.has(id):
			var enemy: Node = field._make_monster(data.pos, data.type)
			enemy.affix = data.affix
			enemy.is_hunt = not data.affix.is_empty()
			enemy.collision_layer = 0
			enemy.collision_mask = 0
			field.add_child(enemy)
			enemy.set_physics_process(false)
			enemy.hp = data.hp
			enemy.max_hp = data.max
			monsters[id] = enemy
		var m: Node = monsters[id]
		_destinations[m] = data.pos
		if m.hp > data.hp:
			Combat.damage_number(field, m.position, m.hp - data.hp)
			Combat.flash(m)
		elif m.hp < data.hp:
			Combat.damage_number(field, m.position, data.hp - m.hp, "heal")
		m.hp = data.hp
		m._fill.size.x = 26.0 * m.hp / m.max_hp
		if m._barrier_fill:
			m.barrier = data.barrier
			m._barrier_fill.size.x = 26.0 * data.barrier / ceilf(m.max_hp * 0.30)
		if data.marked:
			GameState.marked_monster = m
		if m._is_treant:
			m._anim2.animation = data.anim
			m._anim2.frame = data.frame
		m._spotted = data.alert
		m._alert.visible = data.alert and not m.is_hunt
		m.statuses = data.status
		m._update_status_ui()
		m._update_labels()
	_prune(_effects, state.effects)
	for id in state.effects:
		var fx: Array = state.effects[id]
		if not _effects.has(id):
			_effects[id] = _create_effect(fx)
		var node: Node = _effects[id]
		_destinations[node] = fx[1]
		if fx[0] == "warning":
			node._t = fx[8]
		elif fx[0] == "trap":
			node._age = fx[2]
			node._mature = fx[3]
			node.queue_redraw()


func _create_effect(data: Array) -> Node2D:
	var node: Node2D
	match data[0]:
		"warning":
			node = Telegraph.new()
			node.managed = true
			node.color = data[7]
			node.setup(data[2], data[3], data[4], data[5], data[6])
		"trap":
			node = Trap.new()
		"bolt":
			node = Bolt.new()
			node.skill_id = data[2]
		"ball":
			node = Node2D.new()
			node.z_index = 10
			Ball.draw_ball(node)
		_:
			node = Arrow.new()
			node.rotation = data[2]
			node.dir=Vector2.from_angle(node.rotation)
			node.origin=data[3]
			node.path=data[4]
			node.show_point=data[5]==Lan.local_id
	node.position = data[1]
	add_child(node)
	node.set_physics_process(false)
	return node


func interpolate(blend: float) -> void:
	for node in _destinations:
		node.position = node.position.lerp(_destinations[node], blend)
