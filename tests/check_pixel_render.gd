extends SceneTree
## Godot --path . --script res://tests/check_pixel_render.gd
## 无界面模式检查几何、地表和交互。图形模式还会回读每个视口的渲染结果。
const Lens := preload("res://tools/pixel/lens.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const Land := preload("res://tools/world/land.gd")
const Clock := preload("res://tools/sky_clock.gd")
const Stride := preload("res://tools/pixel/stride.gd")
const Art := preload("res://tools/tide_art.gd")
const Rules := preload("res://tools/combat/trial_rules.gd")
var stage: Node
var gs: Node
var weather: Node
var player: Node2D
var graphics := false
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	graphics = DisplayServer.get_name() != "headless"
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	gs.sandbox = true
	gs.world_seed = 19527
	gs._restore({"caught":[],"gold":100,"home_buildings":[]})
	gs.equipped_weapon = "wood_bow"
	stage = root.get_node("PixelStage")
	weather = root.get_node("Weather")
	var keys := root.get_node("InputConfig")
	keys.sandbox = true
	keys.reset_defaults()
	_projection()
	_diagonal_pan()
	_seasons()
	await _enter("wild")
	var terrain := stage._ground as Ground if graphics else Ground.new("wild",current_scene)
	_shore(terrain)
	await _orientation()
	await _zoom()
	await _close_quarters()
	if graphics:
		_footsteps(terrain)
		await _passes(terrain)
	await _home()
	await _enter("city")
	_check(current_scene._nearest(Ground.Capital.EXIT.at-Ground.Capital.FEET).get("action") == "wild","望潮桥通往旷野")
	await _enter("wild")
	_check(stage._views.size()==(3 if graphics else 0),"切图后只有当前视口的渲染层")
	await _arena()
	print("[check_pixel_render] %d / %d %s (%s)" % [
		checks-failures,checks,"PASS" if not failures else "FAIL",DisplayServer.get_name()])
	quit(0 if not failures else 1)


func _check(ok: bool, description: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("[FAIL] "+description)


func _enter(area: String) -> void:
	var err := change_scene_to_file("res://scenes/%s.tscn" % area)
	_check(err==OK,"加载 "+area)
	await scene_changed
	await process_frame
	player = current_scene.get_node("Player")
	player.set_physics_process(false)
	for actor in get_nodes_in_group("monsters"):
		actor.set_physics_process(false)
	await process_frame
	_check(stage.zone==area and stage.lens.world_to_view.is_equal_approx(root.canvas_transform),
			"投影接管 "+area)


func _projection() -> void:
	var lens := Lens.new()
	var focus := Vector2(413.5,291.5)
	lens.aim(focus,0.)
	var initial := lens.world_to_view
	_check(initial.basis_xform(Vector2(16,0)).is_equal_approx(Vector2(16,8)) and
		initial.basis_xform(Vector2(0,16)).is_equal_approx(Vector2(-16,8)),"默认 32×16 的等距格")
	for step in 4:
		lens.turn(1)
		var stable := true
		var axis_ok := true
		for tick in 24:
			lens.aim(focus,1./60.)
			var probe := Vector2(tick*23,step*119)
			stable = stable and lens.unproject(lens.world_to_view*probe).distance_to(probe)<.001
			for input in [Vector2.UP,Vector2.LEFT,Vector2(1,1)]:
				var forward := lens.world_to_view.basis_xform(lens.axis(input))
				axis_ok = axis_ok and forward.normalized().dot(input.normalized())>.9999
		_check(stable,"旋转过程中地图坐标可逆 %d" % step)
		_check(axis_ok,"屏幕方向和移动方向一致 %d" % step)
	_check(initial.is_equal_approx(lens.world_to_view),"连续四次转向回到同一机位")


func _seasons() -> void:
	for age in [0., 60., 600., 3600., 86400.]:
		var smooth := true
		for i in 240:
			var start: float = age+i/30.
			var velocity: float = (weather.drift_at(start+1./30.)-weather.drift_at(start))*30.
			smooth = smooth and velocity >= -.531 and velocity <= -.109
		_check(smooth, "第 %.0f 秒阵风不倒退、不随运行时间加速" % age)
	_check(Clock.snowfall(1800)>0.99 and Clock.snowfall(900)==0,"三天预报包含雪天")
	_check(Clock.cover(1760)==0 and Clock.cover(1800)<Clock.cover(1900) and
		Clock.cover(2090)>Clock.cover(2220) and Clock.cover(2290)==0,"先积雪再消融")
	_check(Clock.waterline(900)>Clock.waterline(540)+.5,"潮汐和半小时前的降雨改变水位")
	for slot in Clock.FORECAST.size():
		var minute := float(slot*180)-30.
		_check(absf(Clock.cover(minute-.01)-Clock.cover(minute+.01))<.001 and
				absf(Clock.waterline(minute-.01)-Clock.waterline(minute+.01))<.001,
				"跨天气段无跳变 %d" % slot)
	for family in PetData.families():
		for rank in 3:
			var frames := Art.gait(family.id,rank,32+rank*4)
			_check(frames.size()==6 and frames[0].region!=frames[1].region and
				frames[0].atlas.get_image().get_used_rect().has_area(),family.id+" 运行时绘制形态 %d" % rank)


func _shore(land: Ground) -> void:
	var p := land.deck.get_center()
	_check(not land.wet(p,1.,1.),"涨水和下雨都不会淹桥")
	var low := 0
	var high := 0
	var tones := {}
	var pooling := 0
	var previous := 0
	for y in range(42,195,3):
		for x in range(-410,-110):
			var q := Vector2(x,y)
			low += int(land.wet(q,.3,0.))
			high += int(land.wet(q,.93,0.))
			tones[land.window.land.climate(x,y).r8] = true
	for y in range(0,512,2):
		for x in range(0,512,2):
			pooling += int(Ground.puddle_at(Vector2(x,y),1.))
			previous += int(Ground._basin_image.get_pixel(x,y).r*.92+Ground._noise_image.get_pixel(x,y).r*.08 >= .495)
	print("puddle coverage ",pooling*100./65536.,"%, previously ",previous*100./65536.,"%")
	_check(pooling>512 and pooling<previous*.48,"缩减积水，保留局部雨洼")
	_check(low>0 and high>low+600,"高水位覆盖更多浅滩")
	_check(tones.size() >= 64,"河道保留足够的岸高层")
	var seamless := true
	for focus in [Vector2.ZERO,Vector2(-2304,0),Vector2(2304,-2304),Vector2(-65536,65536)]:
		land.window.project(focus,.385)
		for j in range(-25,26):
			for axis in [Vector2.RIGHT,Vector2.DOWN]:
				var q: Vector2 = focus+axis*j*Land.SAMPLE
				var here: Color = land.window.read(q)
				var source: Color = land.window.land.climate(q.x,q.y)
				seamless = seamless and absf(here.r-source.r)<.004 and absf(here.g-source.g)<.004
	_check(seamless,"环形缓冲跨正负边界共享格点")
	land.window.project(Vector2.ZERO,1.)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)


func _diagonal_pan() -> void:
	var lens := Lens.new()
	for scale in [Vector2(1.5,1.5), Vector2(2,2), Vector2(1365./640.,768./360.), Vector2(3,3), Vector2(6,6)]:
		lens.density = scale
		var consistent := true
		for step in Lens.ZOOM_STEPS:
			lens.zoom = step
			for direction in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
				var feet := Vector2(432.25, 378.5)
				lens.aim(feet,0.)
				var last := lens.world_to_view.origin
				var velocity := lens.axis(direction)*Stride.BASE_SPEED
				for i in 48:
					feet += velocity/120.
					lens.aim(feet,1./120.)
					var travel: Vector2 = (last-lens.world_to_view.origin)*direction
					last = lens.world_to_view.origin
					consistent = consistent and travel.x >= -.0001 and travel.y >= -.0001 \
						and lens.project(feet).distance_to(lens.snap_pixel(lens.pivot)) < .001 \
						and (lens.world_to_view.origin-lens.residual).is_equal_approx(lens.world_to_view.origin.round())
		_check(consistent,"%s 倍显示下四个斜向平移不回跳，脚底与离屏分层对齐" % scale)


func _wheel(button: MouseButton, down := true) -> void:
	var scroll := InputEventMouseButton.new()
	scroll.position = Vector2(320,192)
	scroll.pressed = down
	scroll.button_index = button
	root.push_input(scroll,true)


func _zoom() -> void:
	var lens: Lens = stage.lens
	var start := player.global_position
	var ui_scale: float = root.get_node("DisplayConfig").ui_scale
	_check(player.anim.scale == Vector2.ONE and player.anim.material is ShaderMaterial, "人物原画逐像素绘制，保留暗部细节")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN,false)
	_check(lens.zoom_step == Lens.DEFAULT_STEP,"滚轮弹起不重复缩放")
	paused = true
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	paused = false
	gs.active_panel = current_scene
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	gs.active_panel = null
	_check(lens.zoom_step == Lens.DEFAULT_STEP,"暂停或背包占用滚轮")
	var target: Node2D = get_first_node_in_group("monsters")
	var sprite := target.get_node("Upright").get_child(0) as Node2D
	var pivot := player.get_node("Upright") as Node2D
	var previous := target.position
	target.position = player.position+Vector2(45,0)
	for direction in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		for i in 14:
			_wheel(direction)
		var level: float = Lens.ZOOM_STEPS[0 if direction == MOUSE_BUTTON_WHEEL_DOWN else -1]
		await create_timer(.5).timeout
		var t := pivot.get_global_transform_with_canvas()
		_check(is_equal_approx(lens.zoom,level) and absf(t.x.length()-level)<.001,"滚轮边界及角色等比缩放 %.3f" % level)
		_check(lens.project(player.position+Vector2(0,8)).distance_to(t*Vector2(0,8))<.001,"缩放不改变落脚点")
		var point := sprite.get_global_transform_with_canvas().origin
		_check(stage.aim_point(player,point).is_equal_approx(target.position),"缩放后点击精灵仍返回逻辑中心")
		_check(player.global_position==start and root.get_node("DisplayConfig").ui_scale==ui_scale,"视野变化不修改物理位置或 HUD")
		_check(absf(target._nameplate.get_global_transform_with_canvas().x.length()-ui_scale)<.001,"精灵名牌保持界面字号")
		if graphics:
			var copy: Node2D = stage._copies[player.get_instance_id()].root
			_check(is_equal_approx(copy.scale.y,-level) and stage._ground.window._radius>=ceili(350./level/256.),"倒影、野外加载窗口同步缩放")
	target.position = previous
	lens.scroll(Lens.DEFAULT_STEP-lens.zoom_step)
	await create_timer(.4).timeout


func _close_quarters() -> void:
	var foe := get_first_node_in_group("monsters") as Node2D
	var plate: Control = foe._nameplate
	var start := foe.position
	var at := player.position
	var lens: Lens = stage.lens
	player.locked_enemy = foe
	foe.position = at + lens.axis(Vector2.RIGHT)*8.
	await create_timer(.26).timeout
	var bar := plate.get_global_transform_with_canvas()*plate.pivot_offset
	_check(bar.x>lens.project(at+Vector2(0,8)).x+30., "贴身精灵的名牌和血条避开旅人身体")
	foe.position = at + lens.axis(Vector2.LEFT)*.5
	await create_timer(.23).timeout
	_check(plate.position.x>0., "脚点轻微交错时名牌不跳到另一侧")
	foe.position = at + lens.axis(Vector2.LEFT)*100.
	await create_timer(.26).timeout
	_check(is_zero_approx(plate.position.x), "离开遮挡范围名牌回到精灵正上方")
	player.locked_enemy = null
	foe.position = start


func _footsteps(land: Ground) -> void:
	var input := root.get_node("InputConfig")
	var sound := root.get_node("Combat")
	var rain: Node = stage._rain
	var volume: int = input.sound_level
	var start := player.position
	input.sound_level = 50
	for name in ["puddle","wade"]:
		var streams := {}
		for i in range(1,4):
			var clip: AudioStreamWAV = sound.CUES[name+"_"+str(i)]
			streams[clip] = true
			_check(clip.mix_rate == 44100 and clip.get_length() >= .28,"完整落水与飞沫 "+name)
		_check(streams.size()==3,"三种采样 "+name)
		var water: bool = name=="wade"
		var point := Vector2.INF
		for y in range(72,190,3):
			for x in range(-476,440):
				var pos := Vector2(x,y)
				if land.wet(pos,weather.waterline,1.) and land.wet(pos,weather.waterline,0.)==water \
						and not land.wet(pos-Vector2.RIGHT,weather.waterline,1.):
					point = pos
					break
			if point.is_finite():
				break
		_check(point.is_finite(),"找到实际水面边缘 "+name)
		if not point.is_finite():
			continue
		rain._feet.clear()
		rain._step_cd = 0.
		player.position = point-Vector2(1,8)
		rain._footfall(player,1.)
		player.position += Vector2.RIGHT
		rain._footfall(player,1.)
		var key: String = name+"_"+str(rain._sample+1)
		_check(sound._voices.has(key) and sound._voices[key].stream == sound.CUES[key],"接触水面播放对应脚步 "+name)
		var size: int = rain._waves.size()
		rain._footfall(player,1.)
		player.position = land.deck.get_center()-Vector2(0,8)
		rain._footfall(player,1.)
		_check(rain._waves.size()==size,"停步、传送到木桥不重复触发 "+name)
		if water:
			# 沿河岸内侧折返，分别走完两步。检测行进距离，不依赖实际图形帧率。
			var inside := point-Vector2(0,8)
			for stride in ["walk","run"]:
				var length := 38.4 if stride=="run" else 30.
				player.show_motion(stride,0.)
				player.position = inside
				rain._feet.clear()
				rain._footfall(player,1.)
				var count: int = rain._waves.size()
				var cadence := true
				for step in range(1,ceili(length*4)+1):
					player.position = inside + Vector2.RIGHT * (.5 if step%2 else 0.)
					rain._footfall(player,1.)
					cadence = cadence and rain._waves.size() == count+floori(float(step)/(length*2))
				_check(cadence, "涉水时按实际步幅产生水花 "+stride)
			player.show_motion("idle",0.)
	sound.set_volume(0)
	_check(sound._voices.values().all(func(voice): return not voice.playing),"设置为静音立即停止水声")
	sound.set_volume(volume)
	player.position = start


func _orientation() -> void:
	var start := player.global_position
	var pivot := player.get_node("Upright") as Node2D
	var old: float = stage.lens.bearing
	_key(KEY_X)
	await create_timer(.4).timeout
	_check(absf(angle_difference(old,stage.lens.bearing)-PI/2.)<.002,"视角右转键")
	_check(start==player.global_position,"旋转不移动玩家")
	var t := pivot.get_global_transform_with_canvas()
	_check(t.x.is_equal_approx(Vector2.RIGHT) and t.y.is_equal_approx(Vector2.DOWN),"转向后角色仍直立")
	_check((t*Vector2(0,8)).distance_to(stage.lens.project(start+Vector2(0,8))) < .001,"角色脚底固定")
	var enemy: Node2D = get_first_node_in_group("monsters")
	var sprite: Node2D = enemy.get_node("Upright").get_child(0)
	var at := sprite.get_global_transform_with_canvas().origin
	_check(stage.aim_point(player,at).is_equal_approx(enemy.global_position),"转向后点击身体得到正确逻辑目标")
	var chest: Vector2 = t*player.weapon_pose.WORLD_CHEST
	var right: Vector2 = stage.aim_point(player,chest+Vector2(1200,0))-start
	_check(root.canvas_transform.basis_xform(right).normalized().dot(Vector2.RIGHT)>.999,"向屏幕右侧瞄准")
	var combat := root.get_node("Combat")
	combat.damage_number(current_scene,start,19)
	await process_frame
	await process_frame
	var pin := get_first_node_in_group("damage_numbers") as Node2D
	_check(pin!=null and pin.get_global_transform_with_canvas().x.is_equal_approx(Vector2.RIGHT),
			"伤害数字不跟随地面倾斜")
	_key(KEY_Z)
	await create_timer(.4).timeout
	_check(is_equal_approx(old,stage.lens.bearing),"视角左转键")


func _passes(land: Ground) -> void:
	var mirror: SubViewport = stage._views.Mirror
	var surface: SubViewport = stage._views.Terrain
	var ripples: SubViewport = stage._views.Waves
	for view in [mirror,surface,ripples]:
		_check(view.disable_3d and view.size==Lens.FRAME and view.world_2d!=root.world_2d,
				view.name+" 离屏视口独立")
	player.position = Vector2(-258,-88)
	gs.sky.local_minutes = 900.
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(land.wet(player.position+Vector2(0,8),weather.waterline,weather._rain),"玩家站在河中")
	var hero_view: Node2D = stage._copies[player.get_instance_id()].root
	_check(hero_view.scale.y<0 and hero_view.get_parent()==mirror and hero_view.get_child(0).visible,
			"镜像包含当前身体帧")
	var frame: Node2D = stage._frame
	var upright := frame.get_node("Scenery") as MultiMeshInstance2D
	var reflected := mirror.get_node("InvertedScenery") as MultiMeshInstance2D
	_check(upright.texture==reflected.texture and upright.multimesh.get_instance_transform_2d(0).y.y>0
			and reflected.multimesh.get_instance_transform_2d(0).y.y<0,"场景和镜像共享材质、竖轴相反")
	var wave: Image = ripples.get_texture().get_image()
	var crests := 0
	var normals := 0
	for y in wave.get_height():
		for x in wave.get_width():
			var c := wave.get_pixel(x,y)
			if c.r>.12:
				crests+=1
				normals+=int(absf(c.g-c.b)>.05)
	_check(crests>=30 and normals>=10,"落雨视口存在波峰和不同法向")
	var day := mirror.get_texture().get_image()
	var terrain := surface.get_texture().get_image()
	var reflection_pixels := 0
	var solid_pixels := 0
	for y in range(0,terrain.get_height(),4):
		for x in range(0,terrain.get_width(),4):
			var alpha := terrain.get_pixel(x,y).a
			reflection_pixels+=int(absf(alpha-.5)<.01)
			solid_pixels+=int(alpha>.99)
	_check(reflection_pixels>100 and solid_pixels>100,"地表 A 通道区分水域和干地，保留正面物件的独立受光")
	_check(stage._scenery._bodies.multimesh.visible_instance_count>=1,"脚点投影已加入地表批次")
	gs.sky.local_minutes = 2800.
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var night := mirror.get_texture().get_image()
	_check(day.compute_image_metrics(night,false).mean>.04,"镜像中的天空随昼夜变化")
	_check(terrain.compute_image_metrics(surface.get_texture().get_image(),false).mean>.01,
			"水面实际采样镜像")
	gs.sky.local_minutes = 2060.
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var snow := surface.get_texture().get_image()
	_check(snow.compute_image_metrics(terrain,false).mean>.08 and weather.cover>.99,
			"雪层真正覆盖地面")
	var flakes: GPUParticles2D = stage._rain.flakes
	var material := flakes.material as CanvasItemMaterial
	_check(flakes.emitting and flakes.texture.get_size()==Vector2(9,9) and
		material.particles_anim_h_frames*material.particles_anim_v_frames==9,"雪花使用九帧粒子材质")
	var heading: Vector3 = stage._rain._snow_material.direction
	var status: bool = flakes.local_coords
	for v in [Vector2(1,1), Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1)]:
		player.position += v*7.
		await process_frame
		status = status and stage._rain._snow_material.direction==heading
		var spot: Vector2 = stage._rain.rain_pixel(Vector3(92,132,.63))
		status = status and spot==Vector2(109,74)
	_check(status,"斜向奔跑不会改变空中雨雪的轨迹")
	await _count_snow(frame)
	gs.sky.local_minutes = 540.


func _count_snow(frame: Node2D) -> void:
	# 在雨雪层后方临时铺黑，排除已积雪的地面和所有场景颜色。
	var backdrop := ColorRect.new()
	backdrop.size = Lens.FRAME
	backdrop.color = Color.BLACK
	backdrop.z_index = stage._rain.z_index-1
	frame.add_child(backdrop)
	for m in get_nodes_in_group("monsters"):
		m.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.resize(640,360,Image.INTERPOLATE_NEAREST)
	var bright := 0
	for y in range(124,275):
		for x in range(110,532):
			bright+=int(shot.get_pixel(x,y).get_luminance()>.45)
	print("snow samples: %d" % bright)
	_check(bright>12,"雪粒实际到达屏幕")
	backdrop.queue_free()


func _home() -> void:
	await _enter("home")
	_key(KEY_B)
	_key(KEY_5)
	var cell := Vector2i(24,11)
	for turn in 4:
		_key(KEY_X)
		await create_timer(.40).timeout
		var at: Vector2 = stage.lens.project(Ground.Yard.center(cell))
		var click := InputEventMouseButton.new()
		click.position = at
		click.pressed = true
		click.button_index = MOUSE_BUTTON_LEFT
		current_scene._unhandled_input(click)
		_check(current_scene._is_plot(cell),"家园固定视角下按鼠标位置放置农田 %d" % turn)
		click.button_index = MOUSE_BUTTON_RIGHT
		current_scene._unhandled_input(click)
		_check(not current_scene._occupied.has(cell),"同格移除 %d" % turn)
	_key(KEY_B)


func _arena() -> void:
	await _enter("arena")
	var visible := Rect2(12,40,616,298)
	var all_inside := true
	for i in 4:
		stage.lens.turn(1)
		for j in 20:
			stage.lens.aim(Rules.PLAY_AREA.get_center(),.02)
			for k in 4:
				var point := Rules.PLAY_AREA.position+Rules.PLAY_AREA.size*Vector2(k%2,k/2)
				all_inside = all_inside and visible.has_point(stage.lens.project(point))
	_check(all_inside,"竞技场四角始终可见")
