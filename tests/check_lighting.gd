extends SceneTree
## 无头检查光向、投影、灯位分配及色表，图形模式再回读屋架、水面、最终画面。
const Clock := preload("res://tools/sky_clock.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const Lamps := preload("res://tools/pixel/lamps.gd")
const Capital := preload("res://tools/capital.gd")
const Halls := preload("res://tools/pixel/halls.gd")
const Palette := preload("res://tools/build_pixel_palette.gd")
const HOURS := [6,9,12,18,22,2]
const CLIMATE := [Vector3.ZERO,Vector3(.8,0,0),Vector3(1,1,0),Vector3(.62,0,1)]
var batches: Script
var checks := 0
var failures := 0
var game: Node
var stage: Node
var weather: Node
var colors := {}
var graphics := false


func _initialize() -> void:
	await process_frame
	graphics = DisplayServer.get_name()!="headless"
	batches = load("res://tools/pixel/batches.gd")
	stage = root.get_node("PixelStage")
	game = root.get_node("GameState")
	weather = root.get_node("Weather")
	game.sandbox = true
	game.guest_inventory = true
	game._restore({"world_seed":19527,"caught":[],"gold":100,"home_buildings":[],"sky_minutes":1320.})
	_clock()
	_projection()
	_budget()
	_palette()
	await _scenes()
	print("[check_lighting] %d / %d %s (%s)" % [checks-failures,checks,"PASS" if not failures else "FAIL",DisplayServer.get_name()])
	quit(int(failures>0))


func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("[FAIL] ",label)


func _natural(at: float) -> Vector3:
	var c := Clock.conditions(at)
	return Clock.sunlight(at,c.x,c.y,Clock.snowfall(at))


func _clock() -> void:
	var last := _natural(0.)
	var peak := 0.
	var finite := true
	for i in range(1,Clock.CYCLE*4+1):
		var now := _natural(i*.25)
		peak = maxf(peak,last.distance_to(now))
		finite = finite and now.is_finite() and now.z>0. and now.z<=1. and Vector2(now.x,now.y).length()>.02
		last = now
	_check(finite and peak<.025,"三日每四分之一分钟连续，含换天气、日月交接、跨午夜")
	_check(last.is_equal_approx(_natural(0.)),"三天循环无接缝")
	for hour: int in HOURS:
		var at := hour*60.
		var clear := Clock.sunlight(at,0.,0.,0.)
		var ray := Vector2(clear.x,clear.y)
		var expected := Vector2.from_angle(deg_to_rad((hour-6)*15.))
		_check(ray.normalized().dot(expected)>.99999 and clear.is_finite(),"日月朝向 "+str(hour))
		_check(is_equal_approx(clear.z,lerpf(1.,Clock.MOON_STRENGTH,Clock.darkness(at))),"强度 "+str(hour))
		for climate: Vector3 in CLIMATE:
			var c := Clock.sunlight(at,climate.x,climate.y,climate.z)
			var projected := Vector2(c.x,c.y)
			_check(projected.length()<=ray.length()+.0001 and projected.normalized().dot(expected)>.9999
				and (climate==Vector3.ZERO or c.z<clear.z),"雨雪仅缩短、减淡 "+str(hour)+str(climate))
	_check(absf(Clock.sunlight(360,0,0,0).x)>2.*Clock.sunlight(720,0,0,0).y,"晨影明显长于午影")
	_check(Clock.sunlight(0,0,0,0).y<0. and Clock.sunlight(0,0,0,0).z<.65,"夜半转冷月")
	print("Sky quarter-minute maximum change ",peak)


func _projection() -> void:
	var lens := Lens.new()
	var foot := Vector2(886.27,407.68)
	lens.density = Vector2(2,2)
	for step in [0,5,9]:
		lens.zoom_step = step
		lens.step_zoom(1.)
		lens.aim(foot,0.)
		for turn in 4:
			lens.turn(1)
			var valid := true
			for tick in 21:
				lens.aim(foot+Vector2(.13,-.51)*tick,1./60.)
				for hour in HOURS:
					for c: Vector3 in CLIMATE:
						var sun := Clock.sunlight(hour*60.,c.x,c.y,c.z)
						var source := Vector2(sun.x,sun.y)
						var basis: Transform2D = batches.cast_basis(lens,source)
						var cast := -basis.y*52.*lens.zoom
						var end := lens.project(foot)+cast
						var delta := lens.unproject(end)-lens.unproject(lens.project(foot))
						valid = valid and basis.is_finite() and absf(basis.determinant())>.001 \
							and delta.distance_to(-source*52.)<.001
			_check(valid,"连续转镜及斜向跟随，世界影长与方向不漂移 %d/%d"%[step,turn])
	var wall := [Rect2(5,-4,2,8)]
	_check(is_equal_approx(batches.clip_cast(Vector2.ZERO,Vector2(10,0),wall),.5),"横向投影在墙前终止")
	_check(is_equal_approx(batches.clip_cast(Vector2(12,2),Vector2(-10,-1),wall),.5),"反向投影在墙前终止")
	_check(batches.clip_cast(Vector2.ZERO,Vector2(0,20),wall)==1.,"沿墙行走不会被误裁剪")
	# 用屋架全部真实顶点校验任意方位的外接范围，防止纹理格间串影。
	var model := Halls.Model.new()
	model.build()
	var bound := Vector2.ZERO
	for p: Vector3 in model._points:
		bound = bound.max((Vector2(p.x,p.y).abs()+Vector2.ONE*absf(p.z)*Clock.LOW_CAST)*Halls.SUN_SCALE)
	var margin := Vector2(Halls.SLOT)*.5-bound
	_check(margin.x>2. and margin.y>2.,"所有檐口和桥栏均留出自遮挡采样余量 "+str(margin))
	print("Minimum sun map padding ",margin)


func _offer(bank: Lamps,reverse: bool) -> void:
	for index in 48:
		var n := 47-index if reverse else index
		var point := Vector2(100+n*8,185)
		var kind := Lamps.EFFECT if n==0 else Lamps.MAIN if n==7 else Lamps.LANTERN
		bank.offer(Vector3(point.x,point.y,24),point,24.,52.,-.7 if n==0 else 1.,kind)


func _budget() -> void:
	var a := Lamps.new()
	var b := Lamps.new()
	var pan := Vector2(.5,-.25)
	for bank in [a,b]:
		bank.begin(Vector2(320,185),pan,1.,1./60.,true)
		_offer(bank,bank==b)
		bank.finish()
	_check(a.lights==b.lights and a.lights.size()==32 and a.reflections==b.reflections,"48 盏逆序输入得到相同 32 个灯位")
	_check(a.lights[0].w<0. and a.lights[1].x==316. and a.lights[2].x==324.,"战斗、近处、等距离灯座排序")
	var paired := true
	for i in a.lights.size():
		var p := a.lights[i]
		var q := a.reflections[i]
		paired = paired and p.is_finite() and q.is_finite() and p.z>0. and q.z==p.z and q.w==p.w \
			and Vector2(q.x-p.x,q.y-p.y).is_equal_approx(Vector2(0,48)-pan)
	_check(paired,"镜面灯芯沿基座翻转，保留平移余量和能量")
	a.begin(Vector2(320,185),pan,1.,1./60.,false)
	_offer(a,false)
	a.finish()
	_check(not a.changed,"不移动时不重新上传灯表")
	var smooth := true
	var old := {}
	for p in a.lights: old[p.x]=p.w
	for tick in 32:
		a.begin(Vector2(116,185),pan,1.,1./60.,false)
		_offer(a,tick%2==1)
		a.finish()
		var next := {}
		for p in a.lights: next[p.x]=p.w
		for id in old:
			smooth = smooth and absf(old[id]-next.get(id,0.))<=1./(60.*Lamps.FADE)+.0001
		for id in next:
			smooth = smooth and absf(next[id]-old.get(id,0.))<=1./(60.*Lamps.FADE)+.0001
		smooth = smooth and next.size()<=32
		old=next
	_check(smooth and old.has(116.) and not old.has(452.),"预算交替无突亮、无超限")
	# 前 31 盏靠近玩家。主灯比第 32 个灯座再远 17 像素，仍应入选。
	for tick in 2:
		b.begin(Lamps.CENTER,Vector2.ZERO,1.,1./60.,tick==0)
		for i in 32:
			var p := Lamps.CENTER+Vector2(i*3,0)
			b.offer(Vector3(p.x,p.y,10),p,10.,36.,1.)
		b.offer(Vector3(430,180,10),Vector2(430,180),10.,36.,.75,Lamps.MAIN)
		if tick==1:
			b.offer(Vector3(91,0,-1),Vector2(16,88),8.,40.,-.95,Lamps.EFFECT)
		b.finish()
		if tick==0:
			_check(b.lights.has(Vector4(430,170,36,.75)) and not b.lights.has(Vector4(413,170,36,1)),"同一预算优先保留主灯")
		else:
			_check(b.lights.size()==32 and b.lights[0]==Vector4(16,80,40,-.95)
				and b.lights[1]==Vector4(320,170,36,1),"满灯时命中闪光首帧可见且玩家近灯不灭")
	a.begin(Vector2.ZERO,Vector2.ZERO,1.,1./60.,false)
	a.finish()
	_check(a.lights.is_empty() and a.reflections.is_empty() and not a.enabled,"移除全部光源时同时清空倒影")


func _palette() -> void:
	for rgb: int in Palette.PALETTE: colors[rgb]=true
	var image := Image.new()
	var status := image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/pixel/tidelight.png"))
	_check(status==OK and image.get_size()==Vector2i(512,512) and colors.size()==256,"64³ 色表尺寸与 256 个目标色")
	if status!=OK: return
	var valid := true
	for y in 512:
		for x in 512:
			var c := image.get_pixel(x,y)
			if c.a!=1. or not colors.has(c.to_rgba32()>>8): valid=false
	_check(valid,"查找表全部 262144 项均在色域内")


func _scenes() -> void:
	var former: WeakRef
	var swept := false
	for zone in ["city","wild","garden","home","arena","city"]:
		_check(change_scene_to_file("res://scenes/%s.tscn"%zone)==OK,"加载 "+zone)
		await scene_changed
		var hero := current_scene.get_node("Player") as Node2D
		hero.set_physics_process(false)
		for mob in get_nodes_in_group("monsters"): mob.set_physics_process(false)
		if zone=="city":
			hero.position=Capital.BRIDGE_CENTER-Capital.FEET
			stage.lens.zoom_step=5
			stage.lens.step_zoom(1.)
		await process_frame
		await process_frame
		_check(stage.zone==zone,"换图 "+zone)
		if not graphics:
			_check(stage._views.is_empty() and not stage._scenery,"无头不分配灯表与离屏画布 "+zone)
			continue
		await RenderingServer.frame_post_draw
		if former: _check(former.get_ref()==null,"前一场景的灯表已释放 "+zone)
		var bank: Lamps = stage._scenery.lamps
		former=weakref(bank)
		var n := bank.lights.size()
		_check(n<=32 and bank.reflections.size()==n,"切换后灯表成对 "+zone)
		if zone in ["home","arena"]:
			_check(n==0 and not bank.enabled,"空家园与演武场无前图残灯 "+zone)
		elif zone=="city":
			_check(n>=4 and stage._scenery._deck.multimesh.visible_instance_count>=1,"桥面独立脚影和四盏石灯")
			await _bridge()
			if not swept:
				await _sweep(hero)
				swept=true
		elif zone=="wild":
			await _frame_colors()
		bank=null


## 落到真正提交的材质和 MultiMesh 上再检查一次，防止只在数学推导里成立。
func _sweep(hero: Node2D) -> void:
	var lens: Lens = stage.lens
	var paving: ShaderMaterial = stage._ground._tiles.material
	var scenery = stage._scenery
	var peak := 0.
	var steps := 0
	var valid := true
	var paired := true
	for step in [0,5,9]:
		lens.zoom_step=step
		lens.step_zoom(1.)
		for k in 8:
			lens.bearing=PI*.25+k*PI*.25
			var foot := Capital.BRIDGE_CENTER+Vector2(.23,.41)*(k-4)
			hero.position=foot-Capital.FEET
			await process_frame
			await RenderingServer.frame_post_draw
			var source: Vector3 = scenery.sunlight
			var v := Vector2(source.x,source.y)
			var view := lens.world_to_view
			var edge: Vector3 = paving.get_shader_parameter("key_light")
			var projected := view.basis_xform(v)*Vector2(1.,1./Lens.PITCH)
			valid = valid and edge.is_finite() and is_equal_approx(edge.z,source.z) \
				and projected.normalized().dot(Vector2(edge.x,edge.y).normalized())>.99999 \
				and view.x.is_equal_approx(paving.get_shader_parameter("east")*lens.zoom) \
				and view.y.is_equal_approx(paving.get_shader_parameter("south")*lens.zoom)
			var body: Transform2D = scenery._deck.multimesh.get_instance_transform_2d(0)
			var end := Capital.project_feet(lens,foot-v*batches.TRAVELER_HEIGHT)
			peak = maxf(peak,(body.origin+body.y*.5).distance_to(end))
			var bank: Lamps = scenery.lamps
			var visible := 0
			for i in bank.lights.size():
				var front := bank.lights[i]
				if not is_equal_approx(front.z,batches.BRIDGE_RADIUS*lens.zoom): continue
				var mirror := bank.reflections[i]
				var height: float = batches.Bridge.LAMP_Z*lens.zoom
				paired = paired and Vector2(mirror.x-front.x,mirror.y-front.y).is_equal_approx(Vector2(0,2.*height)-lens.residual)
				visible+=1
			paired = paired and visible>=2
			steps+=1
	_check(valid,"24 个实际镜头的地砖方向及光向与屋顶一致")
	_check(peak<.01,"斜移、转镜和缩放时脚影终点贴住拱面 "+str(peak))
	_check(paired,"转镜中石灯与倒影保持同一脚点")
	print("Bridge views ",steps," peak projected shadow error ",peak)
	lens.zoom_step=5
	lens.step_zoom(1.)
	lens.bearing=PI*.25
	hero.position=Capital.BRIDGE_CENTER-Capital.FEET


func _bridge() -> void:
	var terrain: SubViewport = stage._views.Terrain
	var material: ShaderMaterial = stage._shaders.water
	var light: ShaderMaterial = stage._shaders.sky_light
	var halls: Halls = stage._scenery._halls
	var v: Vector3 = stage._scenery.sunlight
	_check(halls._shadow.get_shader_parameter("SUN")==Vector3(v.x,v.y,1.)
		and halls._shader.get_shader_parameter("SUN")==halls._reflected.get_shader_parameter("SUN"),
		"屋檐、镜面和地表的日照一致")
	_check(material.get_shader_parameter("light_count")==light.get_shader_parameter("light_count"),"正面与倒影灯表数量一致")
	paused=true
	stage.set_process(false)
	stage._rain.hide()
	await RenderingServer.frame_post_draw
	var wet := terrain.get_texture().get_image()
	material.set_shader_parameter("light_count",0)
	await RenderingServer.frame_post_draw
	var off := terrain.get_texture().get_image()
	var warm := 0
	var leak := 0
	for y in wet.get_height():
		for x in wet.get_width():
			var c := wet.get_pixel(x,y)
			if c.r-off.get_pixel(x,y).r>.06:
				if c.a<.95: warm+=1
				else: leak+=1
	_check(warm>30 and leak==0,"亮斑仅在水面、雨洼 "+str(Vector2i(warm,leak)))
	print("Mirror highlights ",warm," outside water ",leak)
	material.set_shader_parameter("light_count",light.get_shader_parameter("light_count"))
	# 在右岸灯影上加一盏仅供测试的正面强灯，覆盖明水和桥头。水面不得再吃一遍灯光。
	light.set_shader_parameter("light_count",0)
	await RenderingServer.frame_post_draw
	var first := root.get_texture().get_image()
	light.set_shader_parameter("lights",PackedVector4Array([Vector4(487,195,127,1)]))
	light.set_shader_parameter("light_count",1)
	await RenderingServer.frame_post_draw
	var second := root.get_texture().get_image()
	var duplicate := 0
	var lit := 0
	var samples := 0
	for y in range(76,213):
		for x in range(432,505):
			var q := Vector2i((Vector2(x,y)+Vector2(.5,.5))*Vector2(first.get_size())/Vector2(Lens.FRAME))
			var changed := first.get_pixelv(q)!=second.get_pixelv(q)
			if y>192 and x>=480 and wet.get_pixel(x,y).a<.51:
				samples+=1
				if changed: duplicate+=1
			elif changed: lit+=1
	print("Front light on open water ",duplicate,"/",samples," lit nearby ",lit)
	_check(samples>100 and duplicate==0 and lit>50,"桥面和岸上受光，开阔水面只接受倒影")
	light.set_shader_parameter("lights",stage._scenery.lights)
	light.set_shader_parameter("light_count",stage._scenery.lights.size())
	stage._rain.show()
	stage.set_process(true)
	paused=false


func _frame_colors() -> void:
	var hero := current_scene.get_node("Player") as Node2D
	hero.position=Vector2(-152,32)
	for mob in get_nodes_in_group("monsters"): mob.hide()
	# HUD 在 _process 中恢复可见性，取样前单独冻结它。抗锯齿文字位于调色之后。
	for overlay in current_scene.find_children("*","CanvasLayer",true,false):
		overlay.set_process(false)
		overlay.hide()
	weather.set_process(false)
	weather._badge.hide()
	for tick in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var outside := 0
	var observed := {}
	for y in range(0,image.get_height(),3):
		for x in range(0,image.get_width(),3):
			var rgb := image.get_pixel(x,y).to_rgba32()>>8
			if not colors.has(rgb): outside+=1
			observed[rgb]=true
	print("World palette ",observed.size()," outside ",outside)
	_check(outside==0 and observed.size()>20,"实际夜景输出仍然只使用既有 256 色")
	hero.flood_t=3.
	await process_frame
	await RenderingServer.frame_post_draw
	var bank: Lamps = stage._scenery.lamps
	_check(not bank.lights.is_empty() and bank.lights[0].w<0. and bank.reflections[0].w==bank.lights[0].w,
		"涨潮冷光使用同一份正面和镜面能量")
	hero.flood_t=0.
	await process_frame
	await RenderingServer.frame_post_draw
	var released := true
	for lamp in bank.lights: released = released and lamp.w>=0.
	_check(released,"涨潮结束当帧释放冷光")
	weather.set_process(true)
