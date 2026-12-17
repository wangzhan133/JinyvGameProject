extends SceneTree
## 皇城和旷野共用跟随镜头，家园和竞技场分别固定。切换地图、操作相机和家园，
## 同时核对地形逻辑与水面着色器。图形模式还校验实际提交给渲染器的树根位置。
const Capital := preload("res://tools/capital.gd")
const Yard := preload("res://tools/world/yard.gd")
const Land := preload("res://tools/world/land.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const FRAME := Vector2(Lens.FRAME)
var stage: Node
var game: Node
var hero: CharacterBody2D
var graphics := false
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)


func _initialize() -> void:
	await process_frame
	graphics = DisplayServer.get_name()!="headless"
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	game._restore({"caught":[],"world_seed":19527,"home_buildings":[]})
	var input := root.get_node("InputConfig")
	input.sandbox = true
	input.reset_defaults()
	root.get_node("Combat").set_volume(0)
	var weather := root.get_node("Weather")
	weather.set_process(false)
	weather.waterline = 1.
	weather._rain = 1.
	stage = root.get_node("PixelStage")
	stage.debug_layer = 6
	var lens: Lens = stage.lens
	await _enter("wild")
	hero.position = Vector2(-258,-98)-Capital.FEET
	_wheel()
	_key(KEY_X)
	lens.step_zoom(1.)
	lens.aim(hero.position,1.)
	var view := lens.bearing
	var step := lens.zoom_step
	_check(step==Lens.DEFAULT_STEP-1 and is_equal_approx(view,PI*.75),"野外滚轮和转向生效")
	if graphics:
		await _water_mask("wild")
	await _moat(view,step)
	await _fixed("home",Yard.SIZE)
	await _yard()
	await _fixed("arena",FRAME)
	await _enter("city")
	hero.position = Capital.EXIT.at-Capital.FEET
	_key(KEY_F)
	for frame in 6:
		await process_frame
		if stage.zone=="wild": break
	_check(stage.zone=="wild", "在望潮桥用交互键进入旷野")
	_check(lens.room_size==Vector2.ZERO and lens.zoom_step==step and is_equal_approx(lens.zoom,Lens.ZOOM_STEPS[step])
		and is_equal_approx(lens.bearing,view), "经过家园与竞技场后，皇城和旷野保留同一倍率和朝向")
	_trees()
	stage.debug_layer = 0
	weather.set_process(true)
	print("[check_rooms] %d / %d %s (%s)" % [checks-failures,checks,"FAIL" if failures else "PASS",DisplayServer.get_name()])
	quit(1 if failures else 0)


func _enter(area: String) -> void:
	change_scene_to_file("res://scenes/"+area+".tscn")
	await scene_changed
	hero = current_scene.get_node("Player")
	hero.set_physics_process(false)
	for actor in get_nodes_in_group("monsters"): actor.set_physics_process(false)
	await process_frame
	_check(stage.zone==area,"已切换场景 "+area)


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)


func _wheel() -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(320,192)
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	root.push_input(event,true)


func _fixed(area: String, size: Vector2) -> void:
	await _enter(area)
	var lens: Lens = stage.lens
	var ground: Ground = stage._ground if graphics else Ground.new(area,current_scene)
	var saved := lens.world_to_view
	var zoom := lens.zoom
	var step := lens.zoom_step
	var at := hero.position
	_wheel()
	_key(KEY_Z)
	var framed := true
	var stable := true
	for corner in [Vector2.ZERO,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE]:
		var screen: Vector2 = FRAME*corner
		var edge: Vector2 = size*corner
		hero.position = edge.lerp(size*.5,.16)-Capital.FEET
		lens.aim(hero.position,1.,Vector2(70,-85))
		await process_frame
		framed = framed and (root.canvas_transform*edge).is_equal_approx(screen) and lens.unproject(screen).is_equal_approx(edge)
		stable = stable and root.canvas_transform.is_equal_approx(saved) and lens.residual==Vector2.ZERO
	hero.position = at
	_check(framed and Vector2(ground.size)==size and lens.room_size==size,area+" 四角与屏幕一一对应")
	_check(stable and zoom==lens.zoom and step==lens.zoom_step and lens.bearing==0.,area+" 移动、转向、滚轮和震屏不露出地图外")
	var dry := true
	for y in range(0,ground.size.y+1,Ground.SAMPLE):
		for x in range(0,ground.size.x+1,Ground.SAMPLE):
			var p := Vector2(x,y)
			var edge := p.min(size-p)
			var rain := 1. if minf(edge.x,edge.y)<12. or area=="arena" else 0.
			dry = dry and not ground.wet(p,1.,rain) and ground.immersion(p,1.)==0.
	_check(dry,area+" 最高潮时无天然水域，暴雨也不淹没边界")
	if graphics:
		await _water_mask(area)
		for item in stage._scenery._items:
			if item.kind in Land.WOODY:
				_check(area=="home" and Yard.grass_at(item.at),area+" 树根只在草地")


func _moat(view: float, step: int) -> void:
	await _enter("city")
	var lens: Lens = stage.lens
	var ground: Ground = stage._ground if graphics else Ground.new("city",current_scene)
	_check(lens.room_size==Vector2.ZERO and lens.zoom_step==step and is_equal_approx(view,lens.bearing),
		"城内沿用野外投影、缩放与角色大小")
	var far := Capital.SIZE
	for p: Vector2 in [Vector2(-45,640),Vector2(960,-45),Vector2(far.x+45,640),Capital.BRIDGE_CENTER+Vector2(129,0)]:
		_check(ground.wet(p,.1,0.),"低潮时环城河仍有水 "+str(p))
	_check(not ground.wet(Capital.BRIDGE_CENTER,1.,1.),"高潮和暴雨不淹没望潮桥")
	for area in Capital.POOLS:
		_check(ground.wet(area.get_center(),.5,0.),"两座月池保留水面")
	_check(not ground.wet(Capital.CENTER,1.,0.),"广场无水")
	lens.scroll(-10)
	lens.step_zoom(1.)
	hero.position = Capital.SPAWN
	await process_frame
	_check(is_equal_approx(lens.zoom,.385) and lens.project(hero.position+Capital.FEET).distance_to(Lens.CENTER)<1.,
		"皇城支持最远档与人物跟随")
	if graphics:
		await _water_mask("city")
	lens.scroll(step)
	lens.step_zoom(1.)


## 红为水域，绿为岩岸，蓝为雨洼。野外先做正对照，避免空视口误通过。
func _water_mask(area: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var mask: Image = stage._views.Terrain.get_texture().get_image()
	mask.convert(Image.FORMAT_RGBA8)
	var data := mask.get_data()
	var water := 0
	var rim := 0
	var edge_rain := 0
	for y in mask.get_height():
		for x in mask.get_width():
			var index := (y*mask.get_width()+x)*4
			water += int(data[index]>127)
			rim += int(data[index+1]>127)
			if x<4 or y<4 or x>=mask.get_width()-4 or y>=mask.get_height()-4:
				edge_rain += int(data[index+2]>0)
	_check(mask.get_size()==Lens.FRAME,area+" 水面掩码完整")
	if area=="city":
		_check(water>1000 and rim==0,"皇城画面包含实际环城河水面")
	elif area=="wild":
		_check(water>1000 and rim>100,"河流正对照显示水面与石岸")
	else:
		_check(water==0 and rim==0 and edge_rain==0,area+" 无水面、岩岸及边缘积水")


func _click(cell: Vector2i, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = stage.lens.project(Yard.center(cell))
	event.button_index = button
	event.pressed = true
	root.push_input(event,true)


func _yard() -> void:
	var home := current_scene
	home._select(4)
	var count := 0
	var matched := true
	for y in Yard.LOTS.y:
		for x in Yard.LOTS.x:
			var cell := Vector2i(x,y)
			var can_place: bool = home._can_build(cell)
			if can_place: count += 1
			matched = matched and can_place==Yard.LAND.has_point(cell) and home._cell_at(Yard.center(cell))==cell
	_check(matched and Yard.LAND.size==Vector2i(78,40) and count==3120,"整片 78×40 地块连续可建，四周围墙除外")
	for cell in [Vector2i(1,1),Vector2i(78,1),Vector2i(1,40),Vector2i(78,40)]:
		_click(cell,MOUSE_BUTTON_LEFT)
		_check(home._is_plot(cell),"点按家园边角放置农田 "+str(cell))
		_click(cell,MOUSE_BUTTON_RIGHT)
		_check(not home._occupied.has(cell),"点按家园边角移除农田 "+str(cell))
	home._select(3)
	_check(not home._can_build(Vector2i(0,4)) and home._can_build(Vector2i(77,37)),"树不能种在院墙，新扩建草地可以种树")
	home._select(0)
	var anchor := Vector2i(64,29)
	var corner := Yard.footprint(anchor,"house").position
	_check(not home._can_build(Vector2i(1,1)) and home._can_build(anchor),"新院落需要整块地基")
	home._place(anchor)
	home._select(4)
	_check(not home._can_build(corner) and home._can_build(corner-Vector2i.ONE),"屋基内禁止重叠，外侧可以耕种")
	home._remove(corner)
	_check(home._occupied.is_empty() and game.home_buildings.is_empty(),"点击地基边角可整体移除院落")
	var old := [{"id":"house","gx":9,"gy":8},{"id":"farm","gx":12,"gy":8,"crop":"growing"},{"id":"tree","gx":38,"gy":20}]
	game._restore({"home_buildings":old.duplicate(true)})
	await _enter("home")
	var intact: bool = game.home_buildings==old and current_scene._occupied.size()==old.size()
	for entry in old:
		var cell := Vector2i(entry.gx,entry.gy)
		var part: Sprite2D = current_scene._occupied.get(cell)
		intact = intact and part!=null and part.position==Yard.center(cell) and part.get_meta("building")==entry
	_check(intact,"旧档房屋、邻格作物和树的格位及生长进度保留")


func _trees() -> void:
	for seed_id in [1,19527,815613]:
		var land := Land.new(seed_id)
		var roots := 0
		var legal := true
		for y in range(-14,15):
			for x in range(-14,15):
				for item in land.props(Vector2i(x,y)):
					if item.kind not in Land.WOODY: continue
					roots += 1
					legal = legal and land.grass_at(item.at)
					for offset in Land.FOOTPRINT:
						legal = legal and land.biome_at(item.at+offset) in [Land.PLAIN,Land.JUNGLE,Land.FOREST]
		_check(roots>100 and legal,"种子 %d 的 %d 棵树根均避开水岸、沙漠和道路" % [seed_id,roots])
