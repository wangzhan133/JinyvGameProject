extends "res://tools/field.gd"
## 每位玩家周围保留 5×5 个活动区块。房主模拟所有玩家的并集，客机只生成眼前的地形。
const Land := preload("res://tools/world/land.gd")
const TYPES := preload("res://tools/monster.gd").TYPES
const AFFIXES := preload("res://tools/combat/trial_rules.gd").AFFIXES
const SPAWN := Vector2.ZERO
const GOAL := 6
const RADIUS := 2
const RARE := [Land.JELLY, Land.CRAB]
var world_seed := 0
var land: Land
var chunks := {}
var resolved := {}
var progress := 0
var completed := 0
var hunt_name := ""
var hunt_started := false
var _hunt_type := -1
var _hunt_effect := ""
var _quarry: Node2D
var _centers := {}
var _tick := 0.
var _rng := RandomNumberGenerator.new()
var _landing := {}
var _roaming := {} # 原生区块已卸载，但仍在玩家附近的精灵，按原区块去重。
var _nav := AStarGrid2D.new()


func _ready() -> void:
	if world_seed == 0:
		world_seed = Lan.room_seed if Lan.active else GameState.world_seed
	land = Land.new(world_seed)
	_rng.seed = world_seed ^ 0x54dbf
	_nav.cell_size = Vector2(16,16)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	setup_player()
	# 桥上下游保留两个栖息点，新存档不必赌随机数才能做第一件胸甲。
	for kind in RARE:
		var point := habitat_near(Vector2(-258,-127) if kind == Land.JELLY else Vector2(-186,138),kind,0.)
		if point != Vector2.INF:
			_landing[Land.key(point)] = {"at":point,"kind":kind}
	_refresh(true)


func setup_player() -> void:
	$Player.position = SPAWN
	$Pet.position = SPAWN + Vector2(-30,10)
	$Player/Camera2D.enabled = false
	field_name = Land.TITLES[land.biome_at(SPAWN)]


## 对实际位移做扫掠，帧率低和高速闪避也不能跨过狭窄海湾。
## 坐标是角色节点原点，碰撞以脚底为准。斜撞海岸时向切线滑动。
func constrain_travel(start: Vector2, goal: Vector2) -> Vector2:
	if start==goal:
		return goal
	var feet := start+Vector2(0,8)
	var delta := goal-start
	var count := maxi(1,ceili(delta.length()/1.5))
	var at := feet
	var blocked := false
	for i in count:
		# 按原线段插值，长距离移动和大坐标下也会验证实际终点。
		var next := (at+delta/count) if blocked else start.lerp(goal,float(i+1)/count)+Vector2(0,8)
		var step := next-at
		if land.can_stand(next):
			at = next
			continue
		blocked = true
		# 严格限制在这一步的包围盒内，不绕过已有树木碰撞。
		var dx := at+Vector2(step.x,0)
		var dy := at+Vector2(0,step.y)
		if absf(step.x)>.0001 and land.can_stand(dx):
			at = dx
		elif absf(step.y)>.0001 and land.can_stand(dy):
			at = dy
		else:
			break
	return at-Vector2(0,8) if blocked else goal


func _unhandled_input(event: InputEvent) -> void:
	if GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	if not hunt_name.is_empty() and not hunt_started and InputConfig.pressed_event(event,"interact"):
		if Lan.is_guest():
			Lan.send_action("hunt", Vector2.ZERO)
		else:
			_start_hunt()
	else:
		super(event)


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.:
		_tick = .125
		_refresh()


func _refresh(force := false) -> void:
	var player := get_node_or_null("Player")
	if player:
		field_name = Land.TITLES[land.biome_at(player.position+Vector2(0,8))]
	if Lan.is_guest():
		return
	var centers := {}
	for hero in Lan.members(self,"player"):
		if hero.get_parent() == self:
			centers[Land.key(hero.position)] = true
	if not force and centers == _centers:
		return
	_centers = centers
	var active := {}
	for center in centers:
		for y in range(-RADIUS,RADIUS+1):
			for x in range(-RADIUS,RADIUS+1):
				active[center+Vector2i(x,y)] = true
	# 卸载绝不触发 resolved，战斗经验、探索奖励和掉落只在击败/捕捉结算。
	for k in _roaming.keys():
		var visitor: Node2D = _roaming[k]
		if not is_instance_valid(visitor):
			_roaming.erase(k)
		elif not active.has(Land.key(visitor.position)) and not active.has(k):
			_discard(visitor)
			_roaming.erase(k)
	for k in chunks.keys():
		if not active.has(k):
			var old: Dictionary = chunks[k]
			old.body.queue_free()
			if is_instance_valid(old.mob):
				if active.has(Land.key(old.mob.position)):
					_roaming[k] = old.mob
				else:
					_discard(old.mob)
			chunks.erase(k)
	for k in active:
		if not chunks.has(k):
			_load_chunk(k)
	if is_instance_valid(_quarry) and not active.has(Land.key(_quarry.position)):
		_discard(_quarry)
		_quarry = null
		hunt_started = false
	land.trim(active)


func _discard(mob: Node) -> void:
	if mob.is_queued_for_deletion():
		return
	mob.remove_from_group("monsters")
	mob.set_physics_process(false)
	mob.queue_free()
	monsters_left -= 1


func _load_chunk(k: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.position = Vector2(k*Land.CHUNK)
	body.collision_mask = 0
	for prop in land.props(k):
		if prop.solid:
			var hit := CollisionShape2D.new()
			hit.position = prop.at-body.position
			hit.shape = RectangleShape2D.new()
			hit.shape.size = Vector2(16,10)
			body.add_child(hit)
	add_child(body)
	var chunk := {"body":body,"mob":null}
	chunks[k] = chunk
	if resolved.has(k):
		return
	if _roaming.has(k):
		chunk.mob = _roaming[k]
		_roaming.erase(k)
		return
	var info: Dictionary = _landing[k] if _landing.has(k) else land.encounter(k)
	if info.is_empty():
		return
	var mob := _make_monster(info.at,info.kind)
	mob.resolved.connect(_on_resolved.bind(k,info.kind),CONNECT_ONE_SHOT)
	chunk.mob = mob
	add_child(mob)
	monsters_left += 1


func _on_resolved(k: Vector2i, kind: int) -> void:
	if resolved.has(k):
		return
	resolved[k] = true
	_roaming.erase(k)
	if chunks.has(k):
		chunks[k].mob = null
	monsters_left -= 1
	progress += 1
	if progress < GOAL:
		return
	progress = 0
	completed += 1
	if Lan.active:
		Lan.team_reward(self,false,true)
	else:
		GameState.complete_field()
	if Lan.can_hunt(self) and hunt_name.is_empty():
		_hunt_type = kind
		_hunt_effect = AFFIXES[_rng.randi_range(0,AFFIXES.size()-1)]
		var form := PetData.get_form(TYPES[kind].family,1)
		hunt_name = "%s · %s" % [_hunt_effect,form.name]


func habitat_near(at: Vector2, kind: int, preferred := 165.) -> Vector2:
	# 按目标半径向外、向内交替搜索。不跨越栖息地规则做保底。
	var start := _rng.randf_range(0.,TAU)
	for i in 36:
		var radius := preferred + 16. * ((i+1)/2) * (-1 if i%2 else 1)
		if radius < (88. if preferred>0. else 0.):
			continue
		var total := maxi(1,ceili(radius*TAU/17.))
		for j in total:
			var p := at + Vector2.from_angle(start+TAU*j/total)*radius
			p = (p/16.).floor()*16.+Vector2(8,8)
			if land.habitat(p,kind) and land.open_at(p):
				return p
	return Vector2.INF


func _start_hunt(hero: Node = null) -> void:
	if not hero:
		hero = get_node_or_null("Player")
	if not hero or hero.hp<=0. or hunt_started or hunt_name.is_empty() or _hunt_type<0:
		return
	var point := habitat_near(hero.position,_hunt_type)
	if point == Vector2.INF:
		var notice := "请靠近%s再开始追猎" % habitat_label(_hunt_type)
		if Lan.active: Lan.notify(notice)
		else: GameState.rewarded.emit(notice)
		return
	hunt_started = true
	_quarry = _make_monster(point,_hunt_type)
	_quarry.is_hunt = true
	_quarry.affix = _hunt_effect
	_quarry.resolved.connect(_hunt_complete,CONNECT_ONE_SHOT)
	add_child(_quarry)
	monsters_left += 1
	_quarry.prepare_elite({"hp":3.6,"power":1.5,"speed":1.25})


static func habitat_label(kind: int) -> String:
	return ["平原或沙漠","平原、森林或丛林","草地或树林","平原或沙漠","森林或丛林","河流","沙滩"][kind]


func _hunt_complete() -> void:
	monsters_left -= 1
	hunt_name = ""
	hunt_started = false
	_hunt_type = -1
	_quarry = null


## 怪物的寻路窗跟随当前坐标，含负数格子。对射程内的目标无需构造全世界网格。
func route(from: Vector2i, to: Vector2i, kind: int) -> Array:
	var extent := Vector2i(14,14)
	to = to.clamp(from-extent,from+extent)
	var rect := Rect2i(from,Vector2i.ONE).expand(to).grow(3)
	_nav.region = rect
	_nav.update()
	_nav.fill_solid_region(rect,false)
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var cell := Vector2i(x,y)
			var p := Vector2(cell*16)+Vector2(8,8)
			if cell != from and (not land.open_at(p) or land.is_sea(p) or (kind in RARE and not land.habitat(p,kind))):
				_nav.set_point_solid(cell,true)
	return _nav.get_id_path(from,to,true)
