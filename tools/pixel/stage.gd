extends Node2D
## 主视口的等距 2D 渲染图。逻辑地图保持原坐标，UI 的 CanvasLayer 不参与投影。
##   天空 + 倒置实例 + 角色 -> 镜像纹理 ┐
##   落雨与脚步 -> RGB 扰动纹理       ├-> 水面 -> 直立实例和动作 -> 日照与灯火
##   地形或庭院 + 铺装 + 接触阴影 -> 拷贝 ┘
const Lens := preload("res://tools/pixel/lens.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const Batches := preload("res://tools/pixel/batches.gd")
const Rain := preload("res://tools/pixel/precipitation.gd")
const Shot := preload("res://tools/combat/shot.gd")
const Weapon := preload("res://tools/combat/weapon_pose.gd")

var lens := Lens.new()
@export_enum("最终画面", "地形深度与高光", "天空与倒影", "水波", "照明", "调色前", "水域、岩岸和雨洼") var debug_layer := 0
var zone := ""
var _current: Node2D
var _frame: Node2D
var _ground
var _scenery
var _rain
var _views := {}
var _shaders := {}
var _copies := {}
var _present: ShaderMaterial
var _reticle: Node2D
var _step := 0.0
var _actor_list: Array = []
var _outside_lens


func _ready() -> void:
	process_priority = 100
	process_mode = PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_tree().scene_changed.connect(_watch)


func _watch() -> void:
	var scene := get_tree().current_scene
	if is_instance_valid(_current) and scene == _current and _frame:
		return
	if _frame:
		_frame.hide()
		_frame.queue_free()
		_frame = null
	_views.clear()
	_shaders.clear()
	_copies.clear()
	_actor_list.clear()
	_scenery = null
	_rain = null
	_ground = null
	_current = scene as Node2D
	var next := scene.scene_file_path.get_file().get_basename() if scene else ""
	# 花园自带较宽的取景。离园时完整恢复皇城的倍率与转向。
	if zone=="garden" and next!="garden" and _outside_lens:
		lens=_outside_lens
		_outside_lens=null
	if next=="garden" and zone!="garden":
		_outside_lens=lens
		lens=Lens.new()
		lens.zoom_step=2
		lens.zoom=Lens.ZOOM_STEPS[2]
	zone=next
	if zone not in Ground.ZONES or not _current:
		get_viewport().canvas_transform = Transform2D.IDENTITY
		return
	match zone:
		"home": lens.frame_room(Ground.Yard.SIZE,.4375)
		"arena": lens.frame_room(Vector2(Lens.FRAME),.6875)
		_: lens.open_field()
	_frame = Node2D.new()
	_frame.name = "PixelWorld"
	add_child(_frame)
	# 场景重入时，消除旧 Camera2D 的滚动坐标。背景联机地图无本地相机。
	_current.y_sort_enabled = false
	var player := _current.get_node_or_null("Player") as Node2D
	if not player:
		return
	_camera(player)
	# 无显示服务器时仍运行投影和输入，不在多人后台房间分配任何离屏渲染目标。
	if DisplayServer.get_name()=="headless":
		return
	_ground = Ground.new(zone,_current)
	var mirror := _viewport("Mirror")
	var waves := _viewport("Waves")
	var terrain := _viewport("Terrain")
	_pass(mirror,"sky",preload("res://tools/pixel/firmament.gdshader"))
	var soil := _pass(terrain,"soil",preload("res://tools/pixel/soil.gdshader"))
	if zone=="home":
		var lot_start := Ground.Yard.ORIGIN+Vector2(Ground.Yard.LAND.position*Ground.Yard.CELL)
		var lot_end := lot_start+Vector2(Ground.Yard.LAND.size*Ground.Yard.CELL)
		soil.set_shader_parameter("lots",Vector4(lot_start.x,lot_start.y,lot_end.x,lot_end.y))
		soil.set_shader_parameter("lot_size",float(Ground.Yard.CELL))
	_ground.make_tiles(terrain)
	_scenery = Batches.new(_frame,_ground,_current,mirror,terrain)
	var water := _pass(terrain,"water",preload("res://tools/riverbank.gdshader"),1)
	water.set_shader_parameter("mirror_view",mirror.get_texture())
	water.set_shader_parameter("wave_view",waves.get_texture())
	var base := Sprite2D.new()
	base.name = "TerrainView"
	base.texture = terrain.get_texture()
	base.centered = false
	base.z_index = -3500
	_present = ShaderMaterial.new()
	_present.shader = preload("res://tools/pixel/present.gdshader")
	base.material = _present
	_frame.add_child(base)
	_reticle = Node2D.new()
	_reticle.name = "LockOn"
	_reticle.z_index = 2940
	_reticle.draw.connect(_draw_lock)
	_reticle.hide()
	_frame.add_child(_reticle)
	_rain = Rain.new()
	_frame.add_child(_rain)
	_rain.build(_ground,lens,waves)
	var illumination := _pass(_frame,"sky_light",preload("res://tools/sky_light.gdshader"),3000)
	illumination.set_shader_parameter("palette",preload("res://assets/pixel/tidelight.png"))
	illumination.set_shader_parameter("pass_view",terrain.get_texture())


func _viewport(title: String) -> SubViewport:
	var view := SubViewport.new()
	view.name = title
	view.size = Lens.FRAME
	# Terrain 的 A 通道在水面合成后记录反光遮罩，贴回主画面时恢复不透明。
	view.transparent_bg = title=="Waves" or title=="Terrain"
	view.world_2d = World2D.new()
	view.disable_3d = true
	view.gui_disable_input = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frame.add_child(view)
	_views[title] = view
	return view


func _pass(parent: Node, title: String, effect: Shader, z := 0) -> ShaderMaterial:
	var rect := ColorRect.new()
	rect.name = title
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Lens.FRAME
	rect.z_index = z
	var mat := ShaderMaterial.new()
	mat.shader = effect
	_ground.bind(mat)
	rect.material = mat
	parent.add_child(rect)
	_shaders[title] = mat
	return mat


## 给角色的显示节点一个独立的局部坐标系。碰撞、AI 和联网位置永远留在原父节点。
static func mount(actor: Node2D, visuals: Array) -> Node2D:
	var display := Node2D.new()
	display.name = "Upright"
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.add_to_group("upright")
	actor.add_child(display)
	for part in visuals:
		if part:
			part.reparent(display,false)
	return display


## 屏幕上的身体有高度。点到精灵时返回它真实的逻辑中心，
## 其余位置以相同的投影逆矩阵求解，联机只传与相机无关的坐标。
func aim_point(actor: Node2D, screen: Vector2) -> Vector2:
	var canvas := actor.get_canvas_transform()
	var inverse := canvas.affine_inverse()
	if not _frame or actor.get_viewport()!=get_viewport():
		return inverse*screen
	var hit := _under_pointer(actor,screen)
	if hit: return hit.global_position
	var chest := shoulder(actor)
	return actor.global_position+inverse.basis_xform(screen-chest)


func shoulder(actor: Node2D) -> Vector2:
	return lens.project(actor.visual_position()+Shot.FEET)+(Weapon.WORLD_CHEST-Shot.FEET)*lens.zoom


func _under_pointer(actor: Node2D,screen: Vector2) -> Node2D:
	var closest := INF
	var target: Node2D
	for creature in Lan.members(actor,"monsters"):
		if not creature.is_visible_in_tree() or creature.is_queued_for_deletion() or creature.hp<=0.:
			continue
		var root := creature.get_node_or_null("Upright") as Node2D
		if not root:
			continue
		for part in root.get_children():
			if not part.visible:
				continue
			var texture: Texture2D
			if part is Sprite2D:
				texture = part.texture
			elif part is AnimatedSprite2D:
				texture = part.sprite_frames.get_frame_texture(part.animation,part.frame)
			if not texture:
				continue
			var local: Vector2 = part.get_global_transform_with_canvas().affine_inverse()*screen-part.offset
			var dist := (local/(texture.get_size()*.5)).length_squared()
			if dist<=1. and dist<closest:
				target = creature
				closest = dist
			break
	return target


## xy 是世界方向，zw 是高度补偿。只调整可见的箭路，碰撞仍按物理坐标计算。
func bow_ray(actor: Node2D,screen: Vector2,at_release := false) -> Vector4:
	var canvas := actor.get_canvas_transform()
	var inverse := canvas.affine_inverse()
	if not _frame or actor.get_viewport()!=get_viewport():
		var d := inverse*screen-actor.global_position
		var unit := d.normalized()
		return Vector4(unit.x,unit.y,d.length(),0.)
	# 物理发射点用本步移动后的实际坐标。两步之间的预览仍使用插值肩线。
	var chest := shoulder(actor)
	if at_release:
		chest=lens.project(actor.global_position+Shot.FEET)+(Weapon.WORLD_CHEST-Shot.FEET)*lens.zoom
	var diff := screen-chest
	var flat := inverse.basis_xform(diff)
	var fall := 0.
	var target := _under_pointer(actor,screen)
	if target:
		# 点击身体时，将准星在身高方向的偏移分给箭路。水平偏移留在碰撞圆内。
		var delta := diff-canvas.basis_xform(target.global_position-actor.global_position)
		var side := inverse.basis_xform(Vector2(delta.x,0.)).limit_length(float(target.hit_radius)*.94)
		flat=target.global_position-actor.global_position+side
		fall=clampf(delta.y/lens.zoom,0.,64.)
	var dir := flat.normalized()
	if flat.length_squared()<.0001:
		dir=actor.facing_vec.normalized() if actor.facing_vec else Vector2.DOWN
	return Vector4(dir.x,dir.y,flat.length(),fall)


func _unhandled_input(event: InputEvent) -> void:
	if not _frame or zone not in ["city","wild","garden"] or get_tree().paused or GameState.bag_open or PauseMenu.is_open() or Lan.typing():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		lens.scroll(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		get_viewport().set_input_as_handled()
		return
	var direction := int(InputConfig.pressed_event(event,"turn_right"))-int(InputConfig.pressed_event(event,"turn_left"))
	if direction:
		lens.turn(direction)
		get_viewport().set_input_as_handled()


func _camera(player: Node2D) -> void:
	var follow := player.get_node_or_null("Camera2D") as Camera2D
	if follow and follow.enabled:
		follow.enabled = false
	# 1366×768 等窗口会留一列边，分别取内容区两个轴的实际倍率。
	lens.density = get_viewport().get_stretch_transform().get_scale().max(Vector2.ONE)
	lens.step_zoom(_step)
	if zone in ["city","wild","garden"]:
		var point: Vector2 = _current.camera_point(player) if zone=="garden" else player.visual_position()+Vector2(0,8)
		lens.aim(point,_step,follow.offset if follow else Vector2.ZERO)
	get_viewport().canvas_transform = lens.world_to_view
	_frame.transform = lens.view_to_world


func _process(dt: float) -> void:
	if get_tree().current_scene != _current or (_frame and not is_instance_valid(_current)):
		_watch()
	if not _frame or not is_instance_valid(_current):
		Combat.ambience(dt,0.,0.,0.,false)
		return
	var player := _current.get_node_or_null("Player") as Node2D
	if not player:
		return
	_step = 0.0 if get_tree().paused else dt
	_camera(player)
	_actors()
	_place_nameplates(player)
	if not _ground:
		return
	_present.set_shader_parameter("pan",lens.residual)
	_track_target(player)
	var source: Vector3 = _scenery.daylight()
	_ground.project(lens,source)
	if zone=="home":
		_shaders.soil.set_shader_parameter("placing",_current._build_mode and not GameState.bag_open)
	var audio: Vector2 = _ground.bed_mix(lens.focus)
	Combat.ambience(_step,audio.x,audio.y,Weather._rain,zone!="arena")
	_scenery.project(lens,_actor_list,source,_step)
	_rain.step(_step,_actor_list,_scenery._sorted)
	for key in _shaders:
		var mat: ShaderMaterial = _shaders[key]
		lens.send_to(mat)
		Weather.apply_to(mat)
		mat.set_shader_parameter("debug_layer",debug_layer)
	var light: ShaderMaterial = _shaders.sky_light
	light.set_shader_parameter("traveler",_scenery._player_feet-Vector2(0,38)*lens.zoom)
	light.set_shader_parameter("focus_target",_scenery._target_feet-Vector2(0,14)*lens.zoom)
	var pet := _current.get_node_or_null("Pet") as Node2D
	var ally := Vector2(-1000,-1000)
	if pet and pet.is_visible_in_tree():
		var at := pet.global_position+Ground.Capital.FEET
		ally = Ground.Capital.project_feet(lens,at) if zone=="city" else lens.project(at)
		ally.y -= 14.*lens.zoom
	light.set_shader_parameter("companion",ally)
	var lamps: Batches.Lamps = _scenery.lamps
	if lamps.changed:
		var count := lamps.lights.size() if lamps.enabled else 0
		light.set_shader_parameter("light_count",count)
		_shaders.water.set_shader_parameter("light_count",count)
		if count>0:
			light.set_shader_parameter("lights",lamps.lights)
			_shaders.water.set_shader_parameter("reflections",lamps.reflections)


func _track_target(player: Node2D) -> void:
	var target: Node2D = player.locked_enemy
	_reticle.visible = is_instance_valid(target) and not target.is_queued_for_deletion() \
		and target.is_visible_in_tree() and target.hp > 0. and player.hp > 0.
	if not _reticle.visible:
		return
	_reticle.position = lens.project(target.global_position+Vector2(0,8))
	_reticle.scale = Vector2.ONE * lens.zoom
	var span := roundi(target.hit_radius*1.15)+3
	if _reticle.get_meta("span",0) != span:
		_reticle.set_meta("span",span)
		_reticle.queue_redraw()


func _draw_lock() -> void:
	# 脚边两道内向金色括线，与头顶的手动集火标记分开。
	var span: int = _reticle.get_meta("span",18)
	for side in [-1,1]:
		for i in 3:
			var pos := Vector2(side*(span-i*2)-1,i-2)
			_reticle.draw_rect(Rect2(pos-Vector2.ONE,Vector2(5,7-2*i)),Color("18212cd9"))
			_reticle.draw_rect(Rect2(pos,Vector2(3,5-2*i)),Color("ffe395"))


func _place_nameplates(player: Node2D) -> void:
	# 贴身时只挪动正在遮挡的名牌，血条、捕捉率和名字一起移动。
	var feet := lens.project(player.visual_position()+Vector2(0,8))
	var body := Rect2(feet-Vector2(16,84)*lens.zoom,Vector2(32,88)*lens.zoom)
	var target: Node2D = player.locked_enemy
	var focus := Rect2()
	if target:
		var center := lens.project(target.global_position+Vector2(0,8))
		focus = Rect2(center-Vector2(15,31)*lens.zoom,Vector2(30,35)*lens.zoom)
	for actor in _actor_list:
		if not actor.is_in_group("monsters") or not actor._nameplate or not actor._nameplate.visible:
			continue
		var plate: Control = actor._nameplate
		var at := lens.project(actor.global_position+Vector2(0,8))
		at.y += (plate.pivot_offset.y-8.+plate.position.y)*lens.zoom
		var half := (46. if not actor.affix.is_empty() else 29.)*DisplayConfig.ui_scale
		var height := (31. if actor._catch_hint and actor._catch_hint.visible else 17.)*DisplayConfig.ui_scale
		var bounds := Rect2(at-Vector2(half,height),Vector2(2.*half,height+6.*DisplayConfig.ui_scale))
		var obstacle := body if bounds.intersects(body) else Rect2()
		if actor != target and focus.has_area() and bounds.intersects(focus):
			obstacle = obstacle.merge(focus) if obstacle.has_area() else focus
		var shift := 0.
		if obstacle.has_area():
			# 横跨中心时保留原来的一侧，避免重合的脚点让名牌左右跳动。
			var dx := at.x-obstacle.get_center().x
			var side := signf(plate.position.x) if absf(dx)<7.*lens.zoom else signf(dx)
			shift = obstacle.position.x-bounds.end.x if side<0. else obstacle.end.x-bounds.position.x
		plate.position.x = move_toward(plate.position.x,shift/lens.zoom,470.*_step)


func _actors() -> void:
	_actor_list.clear()
	var live := {}
	var inverse := lens.view_to_world
	inverse.origin = Vector2.ZERO
	var upright := inverse
	upright.x *= lens.zoom
	upright.y *= lens.zoom
	var visitor_bounds := Rect2(Vector2.ZERO,Vector2(Lens.FRAME)).grow(55.*lens.zoom)
	for pivot in get_tree().get_nodes_in_group("upright"):
		if pivot.get_viewport()!=get_viewport():
			continue
		var actor: Node2D = pivot.get_parent()
		var resident := zone=="garden" and pivot.has_meta("garden_resident")
		if not resident and not pivot.is_visible_in_tree(): continue
		var feet: Vector2 = actor.visual_position() if actor.is_in_group("player") else actor.global_position
		feet += Vector2(0,8)
		var projected := Ground.Capital.project_feet(lens,feet) if zone=="city" else lens.project(feet)
		if pivot.has_meta("projectile"):
			# 只吸附起点，箭身沿连续向量移动，避免起点与终点分开取整造成抖动。
			projected=lens.project(actor.origin+Shot.FEET)+lens.world_to_view.basis_xform(actor.global_position-actor.origin)
		if resident:
			pivot.visible=visitor_bounds.has_point(projected)
			if not pivot.visible: continue
		var base := upright
		base.origin = lens.unproject(projected)-upright.basis_xform(Vector2(0,8))
		pivot.global_transform = base
		if resident:
			_actor_list.append(actor)
			# 无雨草坪不会采样水面。只为可能投到莲池里的个体创建倒影。
			if not _ground: continue
			if Weather._rain<=.01 and Ground.Park.water_distance(feet)>80.: continue
			var key := actor.get_instance_id()
			live[key]=true
			_mirror(actor,pivot,key,projected,0.)
			continue
		# 头顶的名字与血条随角色移动，字号和 HUD 一样只使用设置中的界面倍率。
		for part in pivot.get_children():
			if part is Control:
				part.scale = Vector2.ONE * (DisplayConfig.ui_scale/lens.zoom)
		if pivot.has_meta("projectile"):
			actor.project_flight(lens.world_to_view,lens.zoom)
		if pivot.has_meta("effect"):
			continue
		if actor.is_in_group("player"):
			var open := lens.room_size==Vector2.ZERO
			actor.update_bearing(lens.bearing,Lens.PITCH if open else 1.,
				Lens.SCALE if open else lens.world_to_view.x.length()/lens.zoom)
		_actor_list.append(actor)
		if not _ground or not Rect2(Vector2.ZERO,Vector2(Lens.FRAME)).grow(154.*lens.zoom).has_point(projected):
			continue
		var id := actor.get_instance_id()
		live[id] = true
		var below := 0.
		if actor.is_in_group("player"):
			below = _ground.immersion(feet,Weather.waterline)
			var water := Vector4(projected.y-below*lens.zoom,lens.zoom,Weather._elapsed,0.) if below>0. else Vector4.ZERO
			actor.anim.material.set_shader_parameter("water",water)
		# 站上石桥后，身体上升，倒影相对水线向下移动同样的高度。
		var reflected := 2.*lens.project(feet)-projected if zone=="city" else projected
		_mirror(actor,pivot,id,reflected,below)
	for key in _copies.keys():
		if not live.has(key):
			_copies[key].root.queue_free()
			_copies.erase(key)
	for pivot in get_tree().get_nodes_in_group("upright_preview"):
		if pivot.get_viewport()==get_viewport():
			pivot.transform = inverse if pivot.get_meta("yard_item","") in Ground.Yard.NATIVE_ART else upright
	for pivot in get_tree().get_nodes_in_group("upright_text"):
		if pivot.get_viewport()==get_viewport():
			var anchor: Vector2 = pivot.get_meta("anchor")
			var at := lens.project(anchor)
			if pivot.has_meta("skill_actor"):
				var subject: Node2D = pivot.get_meta("skill_actor").get_ref()
				if not is_instance_valid(subject):
					pivot.hide()
					continue
				at = _skill_label(lens.project(subject.visual_position()+Shot.FEET), pivot.get_child(0))
			var t := inverse
			t.origin = lens.unproject(at)
			pivot.global_transform = t


# 战技名跟随脚点并预留发髻和上飘空间。画面上缘太近时放到肩外。
func _skill_label(feet: Vector2, label: Label) -> Vector2:
	var at := feet - Vector2(0, 90. * lens.zoom + label.size.y + 5.)
	var ceiling := 28. + maxf(0.,label.scale.y - 1.) * label.size.y
	if at.y < ceiling:
		var margin := label.size.x * label.scale.x * .5
		var gap := 27. * lens.zoom + margin
		at.x += gap if feet.x < gap + margin + 4. else -gap
		at.y = maxf(ceiling,feet.y - 68. * lens.zoom)
	return at.round()


func _mirror(actor: Node2D,pivot: Node2D,id: int,screen: Vector2,below: float) -> void:
	var hero := actor.is_in_group("player")
	if not _copies.has(id):
		var root := Node2D.new()
		root.name = "Reflection"
		root.scale.y = -1
		root.modulate = Color(.81,.88,.95,.89)
		_views.Mirror.add_child(root)
		var body := Sprite2D.new()
		if hero:
			body.material = actor.anim.material.duplicate()
		root.add_child(body)
		var pose: Node2D
		if hero:
			pose = Weapon.new()
			pose.material = body.material
			root.add_child(pose)
		_copies[id] = {"root":root,"body":body,"pose":pose}
	var pair: Dictionary = _copies[id]
	var replica: Node2D = pair.root
	replica.scale = Vector2(1,-1)*lens.zoom
	replica.position = screen-lens.residual+Vector2(0,8-2.*below)*lens.zoom
	replica.z_index = 600-clampi(int(screen.y),-500,595)
	var body: Sprite2D = pair.body
	if hero:
		var surface := screen.y-lens.residual.y-below*lens.zoom
		body.material.set_shader_parameter("water",Vector4(surface,lens.zoom,Weather._elapsed,1.) if below>0. else Vector4.ZERO)
	body.hide()
	for child in pivot.get_children():
		if not child.visible:
			continue
		if child is Sprite2D:
			body.texture = child.texture
		elif child is AnimatedSprite2D:
			body.texture = child.sprite_frames.get_frame_texture(child.animation,child.frame)
		else:
			continue
		body.transform = child.transform
		body.offset = child.offset
		body.flip_h = child.flip_h
		body.modulate = child.modulate*actor.modulate
		body.show()
		break
	if hero:
		var original = actor.weapon_pose
		var pose = pair.pose
		pose.transform = original.transform
		pose.carry(original.weapon,original.display_dir,original._column,original.tracking)
		pose.set_bearing(original._bearing,original._pitch,original._scale)
		pose.flight=original.flight
		pose.travel=original.travel
		pose.pose_at(original.action,original.aim,original.elapsed,original.cut)
