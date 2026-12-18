extends SceneTree
## 验证真实攻击事件、屏幕准星、箭尖落点、近战边界和受击结算，覆盖等距和固定相机。
const Shot := preload("res://tools/combat/shot.gd")
const Targeting := preload("res://tools/combat/targeting.gd")
var arrow_script
const Lens := preload("res://tools/pixel/lens.gd")
var replica_script
const FEET := Vector2(0,8)
var gs: Node
var stage: Node
var hero: Node2D
var pose: Node2D
var lens: Lens
var foe: Node2D
var foes: Array[Node]
var checks := 0
var failed := 0
var max_error := 0.


class Dummy extends Node2D:
	var hp := 1000.
	var hit_radius := 2.
	var hits := 0
	var family_id := "wood"
	func take_hit(damage: float,_from: Vector2,_assist := false) -> void:
		hp-=damage
		hits+=1


func _initialize() -> void:
	await process_frame
	arrow_script=load("res://tools/arrow.gd")
	replica_script=load("res://tools/lan/replicas.gd")
	gs=root.get_node("GameState")
	gs.guest_inventory=true
	gs.sandbox=true
	gs._restore({"world_seed":19527,"caught":[],"sky_minutes":573.,"equipped_weapon":"wood_bow"})
	root.get_node("InputConfig").sandbox=true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Combat").set_volume(0)
	root.get_node("Music").set_volume(0)
	stage=root.get_node("PixelStage")
	_skill_visibility()
	_boundaries()
	for area in ["wild","arena"]:
		change_scene_to_file("res://scenes/"+area+".tscn")
		await scene_changed
		if area=="arena": current_scene._start_wave()
		current_scene.set_process(false)
		current_scene.set_physics_process(false)
		hero=current_scene.get_node("Player")
		hero.set_physics_process(false)
		hero.peaceful=false
		hero.position=Vector2(0,0) if area=="wild" else Vector2(320,190)
		pose=hero.weapon_pose
		lens=stage.lens
		foes=get_nodes_in_group("monsters")
		foe=foes[0]
		for m in foes:
			m.set_physics_process(false)
			m.set_process(false)
			m.position=hero.position+Vector2(214,78)
			m.hide()
		await _pump()
		await _projection(area)
		await _targeting(area)
		await _moving_bow(area)
		await _areas(area)
		_contact_checks()
		if area=="wild":
			await _swept()
			await _client()
	print("[check_strikes] %d / %d %s (%s) max tip deviation %.3f px"%[checks-failed,checks,"FAIL" if failed else "PASS",DisplayServer.get_name(),max_error])
	quit(int(failed>0))


func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<16: printerr("[FAIL] ",label)


func _pump() -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw


func _skill_visibility() -> void:
	var previous: float = stage.lens.zoom
	var label := Label.new()
	label.size = Vector2(48,18)
	for scale in [.8,1.,1.5]:
		label.scale = Vector2.ONE * scale
		for zoom in Lens.ZOOM_STEPS:
			stage.lens.zoom = zoom
			for feet in [Vector2(320,191), Vector2(36,79), Vector2(604,79)]:
				var at: Vector2 = stage._skill_label(feet,label)
				var half := label.size.x * label.scale.x / 2.
				var top := at.y - 22. + minf(0.,1.-label.scale.y)*label.size.y
				var space: bool = at.y + label.size.y < feet.y - 87.*zoom
				var offset: bool = absf(at.x-feet.x) >= half + 25.*zoom
				_check((space or offset) and top >= 0., "战技名避开头部和上沿 %s/%s/%s" % [scale,zoom,feet])
	stage.lens.zoom = previous
	label.free()


func _boundaries() -> void:
	_check(Targeting.reach("twin_lance",false)==80. and Targeting.half_width(false)==14.,"普攻长 80，宽 28")
	_check(Targeting.reach("twin_lance",true)==136. and Targeting.half_width(true)==9.,"破晓长 136，宽 18")
	for w in ["tide_sword","twin_lance"]:
		for special in [true,false]:
			var shape := Targeting.outline(w,special)
			var reach := Targeting.reach(w,special)
			var inside := true
			var outside := true
			for vertex in shape:
				if vertex.length_squared()>.1 and vertex.x>.1:
					inside=inside and Targeting.touches(w,vertex*.998,.0,Vector2.RIGHT,special)
			for j in 48:
				var origin := Vector2.from_angle(j*TAU/48.)
				outside=outside and not Targeting.touches(w,origin*(reach+17.),1.,Vector2.RIGHT,special)
			_check(inside and outside,"形状与命中 "+w+str(special))
			_check(Targeting.touches(w,Vector2(reach+3.99,0),4.,Vector2.RIGHT,special)
				and not Targeting.touches(w,Vector2(reach+4.01,0),4.,Vector2.RIGHT,special),"尖端与目标半径相交")
			if w=="twin_lance":
				var half := Targeting.half_width(special)
				_check(Targeting.touches(w,Vector2(10,half+1.9),2.,Vector2.RIGHT,special)
					and not Targeting.touches(w,Vector2(10,half+2.1),2.,Vector2.RIGHT,special),"枪杆侧缘")
				_check(not Targeting.touches(w,Vector2(reach+1.9,half+1.9),2.,Vector2.RIGHT,special),"斜角不虚增命中")
			elif not special:
				_check(Targeting.touches(w,Vector2.from_angle(deg_to_rad(63.))*33.,.1,Vector2.RIGHT,false)
					and not Targeting.touches(w,Vector2.from_angle(deg_to_rad(74.))*33.,.1,Vector2.RIGHT,false),"剑尖覆盖前方扇区")
			_check(Targeting.touches(w,Vector2(-20,0),2.,Vector2.RIGHT,special)==(special and w=="tide_sword"),"只有回旋斩击中身后")
	_check(Shot.entry(Vector2.ZERO,Vector2.RIGHT,200.,Vector2(68,0),9.)==59.,"本步最早交点")
	_check(is_inf(Shot.entry(Vector2.ZERO,Vector2.RIGHT,200.,Vector2(68,20),9.)),"相离路径不击中")
	_check(is_inf(Shot.entry(Vector2.ZERO,Vector2.RIGHT,8.,Vector2(68,0),9.)),"远处目标不提前扣血")
	_check(is_inf(Shot.entry(Vector2.ZERO,Vector2.RIGHT,38.,Vector2(-7,0),14.)),"近身射击不打到背后")


func _projection(area: String) -> void:
	gs.equipped_weapon="wood_bow"
	var array := []
	if area=="wild":
		for i in 16: array.append([i*TAU/16.,(i*3+1)%10])
	else: array.append([0.,5])
	for pair in array:
		if area=="wild":
			lens.bearing=pair[0]
			lens._time=Lens.TURN_SECONDS
			lens.zoom_step=pair[1]
			lens.step_zoom(1.)
		await _pump()
		var launch: Vector2=stage.shoulder(hero)
		for i in 8:
			var cursor := launch+Vector2.from_angle(i*TAU/8.+.07)*72.
			var ray: Vector4=stage.bow_ray(hero,cursor)
			var d := Vector2(ray.x,ray.y)
			var path := Vector2(ray.z,ray.w)
			var aim: Vector2=Shot.view_leg(d,pose.plane(),path,path.x)
			_check((launch+aim*lens.zoom).distance_to(cursor)<.03,"弓弦指向准星 "+area+" "+str(pair))
			var arrow := _arrow(d,path)
			arrow.position=hero.position+d*path.x
			# 用实际显示节点的变换验证箭尖，而非仅检查物理方向。
			stage._actors()
			var tip: Vector2=arrow._shaft.get_global_transform_with_canvas()*Vector2(Shot.TIP,0.)
			var err := tip.distance_to(cursor)
			max_error=maxf(err,max_error)
			_check(err<.002,"箭尖偏差 %.3f 像素 %s %s/%d"%[err,area,pair,i])
			arrow.free()
	if area=="wild":
		lens.bearing=PI*.25
		lens._target=lens.bearing
		lens.zoom_step=5
		lens.step_zoom(1.)
	await _pump()


func _arrow(d: Vector2,path: Vector2) -> Node2D:
	var a: Node2D=arrow_script.new()
	a.archer=hero
	a.dir=d
	a.origin=hero.position
	a.position=a.origin+d*Shot.START
	a.rotation=d.angle()
	a.path=path
	a.add_to_group("wave_effects")
	current_scene.add_child(a)
	a.set_physics_process(false)
	return a


func _move_cursor(to: Vector2, click := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position=to
	move.relative=to-(hero._bow_cursor if hero._bow_cursor.is_finite() else Vector2.ZERO)
	move.screen_relative=move.relative
	root.push_input(move,true)
	if click:
		for down in [true,false]:
			var press := InputEventMouseButton.new()
			press.button_index=MOUSE_BUTTON_LEFT
			press.position=to
			press.pressed=down
			root.push_input(press,true)


func _targeting(area: String) -> void:
	var chest: Vector2=stage.shoulder(hero)
	var click := chest+Vector2(104,-12)
	var release := chest+Vector2(-107,35)
	hero._attack_cd=0.
	hero.external_aim=Vector2.INF
	hero.cancel_attack()
	_move_cursor(click,true)
	hero._physics_process(.01)
	_check(pose.action==pose.BASIC,"快速点击未被吞掉 "+area)
	_move_cursor(release)
	var stale := InputEventMouseMotion.new()
	stale.position=click
	root.push_input(stale,true)
	_check(hero._bow_cursor==release,"无位移的悬停事件不覆盖新的鼠标坐标")
	hero._physics_process(.15)
	hero._physics_process(.02)
	var fired := get_nodes_in_group("wave_effects").filter(func(f):return f.get_script()==arrow_script)
	_check(fired.size()==1,"一次点击只射一箭")
	for a in fired:
		var visual: Vector2=lens.world_to_view.basis_xform(a.dir)
		_check(visual.normalized().dot((release-chest).normalized())>.99999,"松弦使用最新鼠标方向")
		a.free()
	hero.cancel_attack()
	foe.position=hero.position+Vector2(76.,24.)
	foe.show()
	foe.hp=500.
	foe.max_hp=500.
	await _pump()
	var body := foe.get_node("Upright") as Node2D
	var point := body.get_global_transform_with_canvas()*Vector2(0,-7)
	var ray: Vector4=stage.bow_ray(hero,point)
	var direction := Vector2(ray.x,ray.y)
	var path := Vector2(ray.z,ray.w)
	var shot := _arrow(direction,path)
	shot.position=hero.position+direction*path.x
	stage._actors()
	var tip: Vector2=shot._shaft.get_global_transform_with_canvas()*Vector2(Shot.TIP,0.)
	_check(path.y>0. and tip.distance_to(point)<1.,"点选精灵的箭尖到达身体")
	_check(direction.dot(hero.position.direction_to(foe.position))>.9999,"箭路同时穿过逻辑碰撞圆")
	shot.free()
	foe.hide()
	hero._use_skill(Vector2.RIGHT)
	hero._advance_attack(.25)
	var arrows := get_nodes_in_group("wave_effects").filter(func(f):return f.get_script()==arrow_script)
	_check(arrows.size()==5,"箭雨五发")
	for i in arrows.size():
		var direction_at: Vector2=arrows[i].dir
		_check(is_equal_approx(direction_at.angle(),(i-2)*Shot.SPREAD),"箭雨方向 "+str(i))
		arrows[i].free()
	hero.cancel_attack()

func _moving_bow(area: String) -> void:
	var at := hero.position
	hero._attack_cd=0.
	hero.external_move=Vector2.RIGHT
	var cursor := Vector2(494,145)
	_move_cursor(cursor,true)
	hero._physics_process(.01)
	if area=="wild":
		lens.turn(1)
		lens.scroll(2)
	for j in 9:
		await physics_frame
		cursor+=Vector2(-8.,7.)
		_move_cursor(cursor)
		hero._physics_process(1./60.)
	_check(at.distance_to(hero.position)>1.,"拉弓期间允许移动 "+area)
	hero._physics_process(.017)
	var arrows := get_nodes_in_group("wave_effects").filter(func(f):return f.get_script()==arrow_script)
	_check(arrows.size()==1,"移动并转镜只发一箭")
	for arrow in arrows:
		arrow.set_physics_process(false)
		_check(arrow.origin.is_equal_approx(hero.position),"发射点是松弦当步移动后的坐标")
		stage._actors()
		var mark: Node2D=arrow._point
		_check(is_instance_valid(mark) and mark.visible and
			mark.get_global_transform_with_canvas().origin.distance_to(cursor)<.002,"瞄准点留在松弦时的位置")
		arrow.position=arrow.origin+arrow.dir*arrow.path.x
		stage._actors()
		var actual: Vector2=arrow._shaft.get_global_transform_with_canvas()*Vector2(Shot.TIP,0.)
		_check(actual.distance_to(cursor)<.002,"移动中发射的箭尖经过松弦时的光标")
		arrow.position+=arrow.dir*3.
		stage._actors()
		_check(is_instance_valid(mark) and not mark.visible,"箭尖通过后隐去标记")
		var old: Vector2=arrow.dir
		_move_cursor(cursor-Vector2(107,73))
		hero._physics_process(.04)
		_check(old==arrow.dir,"松弦后箭矢不受光标牵引")
		arrow.free()
	hero.cancel_attack()
	hero.velocity=Vector2.ZERO
	hero.external_move=Vector2.ZERO
	hero.position=at
	if area=="wild":
		lens.turn(-1)
		lens.aim(at+FEET,1.)
		lens.scroll(-2)
		lens.step_zoom(1.)
	await _pump()
	hero.peer_id=21
	hero.external_aim=Vector2.RIGHT
	hero.net_flight=Vector2(135.,37.)
	hero._attack_cd=0.
	hero.receive_controls(hero.ATTACK | hero.MANUAL_AIM)
	hero.receive_controls(0)
	hero._physics_process(.016)
	_check(pose.action==pose.BASIC and pose.flight==hero.net_flight,"联机同帧收到按下松开仍保留一次点击")
	hero.cancel_attack()
	hero.receive_controls(hero.ATTACK | hero.MANUAL_AIM)
	hero.receive_controls(hero.INPUT_BLOCKED)
	hero._attack_cd=0.
	hero._physics_process(.016)
	_check(pose.action==pose.IDLE and not hero._pointer_tap,"切到菜单不会补射")
	# 模拟一帧短按丢失，只剩后续松开快照。连续两份相同编号不能重复射击。
	hero.receive_controls(0,1)
	hero._physics_process(.016)
	_check(pose.action==pose.BASIC,"仅收到松开状态时恢复一次新点击")
	hero.cancel_attack()
	hero._attack_cd=0.
	hero.receive_controls(0,1)
	hero._physics_process(.016)
	_check(pose.action==pose.IDLE,"相同编号不重发")
	hero.receive_controls(hero.INPUT_BLOCKED,2)
	hero.receive_controls(0,2)
	hero._physics_process(.016)
	_check(pose.action==pose.IDLE,"界面占用时消费旧编号")
	hero.peer_id=1
	hero.net_flight=Vector2.ZERO
	hero.external_aim=Vector2.INF
	hero.cancel_attack()


func _areas(area: String) -> void:
	var directions := [Vector2.RIGHT,Vector2.UP,Vector2(-1,1).normalized(),Vector2(.3,.8).normalized()]
	for w in ["tide_sword","twin_lance"]:
		gs.equipped_weapon=w
		for kind in [pose.BASIC,pose.SPECIAL]:
			for d: Vector2 in directions:
				hero.cancel_attack()
				var special: bool=kind==pose.SPECIAL
				hero._begin_attack(kind,d)
				var hit: float=pose.contact_time()
				hero._advance_attack(hit-.008)
				await _pump()
				var zone=hero.strike_area
				_check(zone.visible and zone._shape==Targeting.outline(w,special),"起手显示同一判定轮廓")
				hero._advance_attack(.010)
				await _pump()
				var point: Vector2=Vector2.RIGHT*Targeting.reach(w,special)
				var shown: Vector2=zone.get_global_transform_with_canvas()*point
				var expected: Vector2=lens.project(hero.position+FEET+d*point.x)
				_check(shown.distance_to(expected)<1.1,"实际边缘与脚下投影一致 "+area+" "+w)
				var planted: Vector2=zone.global_position
				hero.position+=Vector2(2.,-2.)
				await _pump()
				_check(zone.global_position==planted,"命中后余光不随角色滑动")
				hero.position-=Vector2(2.,-2.)
				hero.cancel_attack()
				_check(not zone.visible and hero.anim.visible,"中断清理范围并恢复原画")


func _swept() -> void:
	gs.equipped_weapon="wood_bow"
	var near: Node2D=foes[1]
	for m in [near,foe]:
		m.hp=500.
		m.max_hp=500.
		m.family_id="emberfox"
		m.show()
	near.position=hero.position+Vector2(45,0)
	foe.position=hero.position+Vector2(84,0)
	var arrow := _arrow(Vector2.RIGHT,Vector2.ZERO)
	arrow._physics_process(.49)
	_check(near.hp==482. and foe.hp==500.,"低帧率整段扫掠只命中最近者")
	_check(arrow.is_queued_for_deletion(),"碰撞后箭消失")
	for m in [near,foe]: m.hide()
	await _pump()


func _contact_checks() -> void:
	# 在实际场景中摆放不同半径的靶子，以扣血为准，分别从八个朝向检查攻击带。
	var data := [
		["tide_sword",false,[Vector2(22,0),Vector2(36.9,0),Vector2(13,25)],
			[Vector2(-11,0),Vector2(38.4,0),Vector2(5,28)]],
		["tide_sword",true,[Vector2(-34.2,0),Vector2(0,-35.4),Vector2(16,16)],
			[Vector2(36.4,0),Vector2(0,36.4),Vector2(-27,28)]],
		["twin_lance",false,[Vector2(25,15),Vector2(60,0),Vector2(81.6,0),Vector2(78,-14)],
			[Vector2(-6,0),Vector2(82.5,0),Vector2(72,16.4),Vector2(81.8,15.6)]],
		["twin_lance",true,[Vector2(137.5,0),Vector2(38,10),Vector2(112,-8),Vector2(88,0)],
			[Vector2(-8,0),Vector2(138.1,0),Vector2(122,-11.4),Vector2(137.7,10.7)]]
	]
	for sample in data:
		gs.equipped_weapon=sample[0]
		for i in 8:
			var angle := i*PI/4.
			var d := Vector2.from_angle(angle)
			var victims: Array[Dummy] = []
			for pos: Vector2 in sample[2]+sample[3]:
				var dummy := Dummy.new()
				dummy.position=hero.position+pos.rotated(angle)
				current_scene.add_child(dummy)
				dummy.add_to_group("monsters")
				victims.append(dummy)
			hero.cancel_attack()
			hero.tide=0.
			hero.flood_t=0.
			hero._begin_attack(pose.SPECIAL if sample[1] else pose.BASIC,d)
			hero._advance_attack(pose.contact_time()-.001)
			_check(victims.all(func(v):return v.hits==0),"前摇无误伤")
			hero._advance_attack(.002)
			var landed: Array = hero.strike_area.snapshot()
			_check(landed.size()==2 and landed[1].size()==sample[2].size(),"受击亮弧与实际伤害人数一致")
			hero._advance_attack(1.)
			for k in victims.size():
				var v := victims[k]
				var should_hit: bool=k<sample[2].size()
				_check(v.hits==int(should_hit) and (v.hp<1000.)==should_hit,
					"命中对照 %s %s 朝向 %d 靶 %d"%[sample[0],sample[1],i,k])
				v.free()
			hero.tide=0.


func _client() -> void:
	var replicas: Node2D=replica_script.new()
	current_scene.add_child(replicas)
	var d := Vector2(.6,.8)
	var profile := Vector2(125.,31.)
	var arrow := _arrow(d,profile)
	arrow.position=hero.position+d*55.
	var data: Dictionary=replica_script.capture(current_scene)
	var packet: Array=data.effects[arrow.get_instance_id()]
	var clone=replicas._create_effect(packet)
	await _pump()
	_check(clone.dir.is_equal_approx(d) and clone.path==profile and clone.origin==arrow.origin,"同步世界箭路和高度")
	var local: Vector2=arrow._shaft.get_global_transform_with_canvas()*Vector2(Shot.TIP,0.)
	var remote: Vector2=clone._shaft.get_global_transform_with_canvas()*Vector2(Shot.TIP,0.)
	_check(local.distance_to(remote)<.01 and not clone.is_physics_processing(),"客机和房主箭尖对齐，伤害由房主结算")
	arrow.free()
	replicas.queue_free()
