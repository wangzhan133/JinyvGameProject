extends Node2D
## DEV LOG.02/05 — 雨粒落地时触发子发射器，并向波纹视口注入同一落点。
## 雪花用 GPU 的 3×3 随机帧、方形发射区和粒子寿命曲线。
const Brush := preload("res://tools/pixel/brush.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const Stride := preload("res://tools/pixel/stride.gd")
const COUNT := 104
const FALL := Vector2(-.30,1.)
const FIRST_STEP := Stride.WALK_STEP * .48
const STEP_GAP := .16
const RESET_AFTER := .18
var flakes: GPUParticles2D
var _snow_material: ParticleProcessMaterial
var _lens
var _ground
var _ripples := Node2D.new()
var _ring: Texture2D
var _drops: Array[Vector3] = []
var _bursts: Array[Vector3] = []
var _waves: Array[Vector4] = []
var _feet := {}
var _rng := RandomNumberGenerator.new()
var _step_rng := RandomNumberGenerator.new()
var _sample := 0
var _previous_sample := -1
var _right_foot := false
var _step_cd := 0.
var _last_wet := false
var _had_drawing := false
var _leaves: Array[Vector3] = []
var _petals: Array[Vector3] = []


func build(ground, lens, waves: SubViewport) -> void:
	z_index = 2930
	name = "WeatherParticles"
	_lens = lens
	_ground = ground
	_rng.seed = 55019
	var white := Image.create_empty(2,2,false,Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_ring = ImageTexture.create_from_image(white)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://tools/pixel/wave.gdshader")
	_ripples.material = shader
	_ripples.draw.connect(_draw_waves)
	waves.add_child(_ripples)
	_snow()
	_step_rng.randomize()
	for i in COUNT:
		_drops.append(_drop(_rng.randf()))


func _snow() -> void:
	var tile := Brush.new(9,9)
	for i in 9:
		var bits: int = [0x10,0x38,0xBA,0x1B0,0x155,0x5A,0x13,0x1BA,0xF4][i]
		for j in 9:
			if bits & (1 << j):
				tile.dot(i%3*3+j%3,i/3*3+j/3,Color.WHITE)
	flakes = GPUParticles2D.new()
	flakes.name = "NineSnowflakes"
	flakes.texture = ImageTexture.create_from_image(tile.image)
	flakes.position = Vector2(320,140)
	flakes.visibility_rect = Rect2(-520,-410,1040,820)
	flakes.amount = 470
	flakes.lifetime = 4.2
	flakes.preprocess = 2.6
	flakes.fixed_fps = 30
	flakes.local_coords = true
	flakes.emitting = false
	flakes.use_fixed_seed = true
	flakes.seed = 43869
	var anim := CanvasItemMaterial.new()
	anim.particles_animation = true
	anim.particles_anim_h_frames = 3
	anim.particles_anim_v_frames = 3
	anim.particles_anim_loop = false
	flakes.material = anim
	_snow_material = ParticleProcessMaterial.new()
	_snow_material.particle_flag_disable_z = true
	_snow_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_snow_material.emission_box_extents = Vector3(449,270,0)
	_snow_material.gravity = Vector3.ZERO
	_snow_material.angle_min = 0
	_snow_material.angle_max = 360
	_snow_material.angular_velocity_min = -62
	_snow_material.angular_velocity_max = 55
	_snow_material.initial_velocity_min = 46
	_snow_material.initial_velocity_max = 121
	_snow_material.direction = Vector3(FALL.x, FALL.y, 0.)
	_snow_material.spread = 4
	_snow_material.anim_offset_max = .998
	_snow_material.lifetime_randomness = .35
	var alpha := GradientTexture1D.new()
	alpha.gradient = Gradient.new()
	alpha.gradient.offsets = PackedFloat32Array([0.,.16,.77,1.])
	alpha.gradient.colors = PackedColorArray([Color(1,1,1,0),Color(.89,.97,1,.94),Color(1,1,1,.84),Color(1,1,1,0)])
	_snow_material.color_ramp = alpha
	flakes.process_material = _snow_material
	add_child(flakes)


func _footfall(actor: Node2D, rain: float, dt := 1. / 60.) -> void:
	var pos: Vector2 = actor.visual_position()+Vector2(0,8)
	var key := actor.get_instance_id()
	var record: Dictionary = _feet.get(key,{})
	var distance := pos.distance_to(record.get("at",pos))
	var wet: bool = _ground.wet(pos,Weather.waterline,rain)
	# 第一次采样、传送、静止时的潮水变化都不算脚步。
	if record.is_empty() or distance > 40.:
		_feet[key] = {"at":pos, "travel":0., "wet":wet, "rest":0., "first":true, "dash":false}
		return
	var entered := wet and not bool(record.wet)
	record.at = pos
	record.wet = wet
	if distance < .001:
		record.rest += dt
		if record.rest >= RESET_AFTER:
			record.travel = 0.
			record.first = true
		return
	record.rest = 0.
	var running: bool = actor.anim.animation.begins_with("run_")
	var dash: bool = actor._dash_t > 0. or actor.anim.animation.begins_with("dash_")
	var local := actor.name == &"Player"
	if record.dash and not dash:
		record.travel = 0.
		record.first = true
	record.dash = dash
	# 起步时鞋跟先落地，持续行走和奔跑仍按动画的实际步幅计步。
	# 静止后不把上次未走完的一步留到下一次移动。
	var step_size := Stride.RUN_STEP if running else Stride.WALK_STEP
	if record.first and not wet and local:
		step_size = FIRST_STEP
	record.travel += distance
	if not entered and record.travel < step_size:
		return
	record.first = false
	record.travel = 0. if entered else fmod(record.travel, step_size)
	if wet:
		var deep: bool = _ground.wet(pos,Weather.waterline,0.)
		_waves.append(Vector4(pos.x,pos.y,0.,18. if deep else 14.))
		_bursts.append(Vector3(pos.x,pos.y,0.))
	if not local or InputConfig.sound_level <= 0 or actor.hp <= 0. or dash:
		return
	# 脚步刚落在岸上就踏进水里时，补轻水花。沿水线反复进出仍受间隔限制。
	var splash := entered and _step_cd > 0. and not _last_wet
	if _step_cd > 0. and not splash:
		return
	_last_wet = wet
	_step_cd = STEP_GAP
	var surface: String = _ground.foot_material(pos, Weather.waterline, rain, Weather.cover)
	var strength := 1.09 if entered else 1.
	_play_step(surface, pos, running, .60 if splash else strength)


func _play_step(surface: String, pos: Vector2, running: bool, strength: float) -> void:
	# 不连用同一录音，也尽量避免两个样本机械交替。只在本机发声。
	var next := (_sample + _step_rng.randi_range(1, 2)) % 3
	if next == _previous_sample and _step_rng.randf() < .62:
		next = 3 - _sample - _previous_sample
	_previous_sample = _sample
	_sample = next
	_right_foot = not _right_foot
	var gain := .92 if running else .72
	var pitch := 1.025 if running else .985
	if surface == "wade":
		var depth := clampf(float(_ground.immersion(pos, Weather.waterline)) / 18., 0., 1.)
		gain *= lerpf(.76, 1., depth)
		pitch *= lerpf(1.08, .92, depth)
	gain *= strength * _step_rng.randf_range(.94, 1.03) * (1. if _right_foot else .96)
	pitch *= _step_rng.randf_range(.975, 1.025) * (.991 if _right_foot else 1.009)
	Combat.at_point(surface + "_" + str(_sample + 1), pos, gain, pitch)


func _drop(progress: float) -> Vector3:
	# 空中的轨迹固定在画幅，只有落地那一刻才转成世界中的水花和波纹。
	return Vector3(_rng.randf_range(-52.,651.), _rng.randf_range(2.,516.), progress)


static func rain_pixel(drop: Vector3) -> Vector2:
	return (Vector2(drop.x,drop.y) - FALL * (1.-drop.z)*156.).round()


func _impact(pos: Vector2) -> void:
	_bursts.append(Vector3(pos.x,pos.y,0.))
	# 干地只溅起小水珠，不让岸上的落点隔空扰动河水。
	if _ground.wet(pos,Weather.waterline,Weather._rain):
		_waves.append(Vector4(pos.x,pos.y,0.,_rng.randf_range(7.,13.)))


func step(dt: float, actors: Array, props: Array = []) -> void:
	flakes.speed_scale = 0. if dt <= 0. else 1.
	if dt <= 0.:
		return
	_step_cd = maxf(0.,_step_cd-dt)
	var amount := Weather.snow
	var visitors := {}
	flakes.visible = amount>.001
	flakes.emitting = flakes.visible
	if flakes.visible:
		flakes.amount_ratio = amount
		flakes.modulate.a = minf(1.,amount*3.)
	var rain := Weather._rain
	var had := not _bursts.is_empty()
	for i in range(_bursts.size()-1,-1,-1):
		_bursts[i].z += dt*6.7
		if _bursts[i].z>=1.:
			_bursts.remove_at(i)
	for i in range(_waves.size()-1,-1,-1):
		_waves[i].z += dt*(1.05 if _waves[i].w>13 else 1.32)
		if _waves[i].z>=1.:
			_waves.remove_at(i)
	for i in roundi(COUNT*rain):
		var drop := _drops[i]
		drop.z+=dt*(1.7+.1*(i%7))
		if drop.z>=1.:
			var at := Vector2(drop.x,drop.y)
			if Rect2(-12,-12,664,384).has_point(at):
				_impact(_lens.unproject(at))
			drop = _drop(fmod(drop.z,1.))
		_drops[i] = drop
	for actor in actors:
		if not actor.is_in_group("player") or not actor.visible:
			continue
		visitors[actor.get_instance_id()] = true
		_footfall(actor,rain,dt)
	for id in _feet.keys():
		if not visitors.has(id):
			_feet.erase(id)
	_leaves.clear()
	_petals.clear()
	if Weather.snow<.1 and Weather.cover<.4 and _lens.zoom>=.5:
		for stem in props:
			if stem.kind=="peach":
				for j in 3:
					var drift := fposmod(Weather._elapsed*.92+float(stem.wave)+1.64*j,5.7)
					if drift>=4.: continue
					var fall := floorf(drift*20.)/20.
					var dx := 29.*sin(j*2.7+float(stem.seed)*7.)+8.*sin(fall*3.4+j)-12.*fall
					var at: Vector2 = stem.screen+Vector2(dx,-115.+fall*28.)*stem.scale.y
					if Rect2(0,0,640,360).has_point(at): _petals.append(Vector3(at.x,at.y,fall))
				continue
			if stem.kind not in ["oak","birch","jungle","home_tree"] or stem.seed<.32:
				continue
			# 与顶端叶簇的阵风共用相位，阵风过去才有一两片叶飘下。
			var moment := fposmod(Weather._elapsed*.94+stem.wave-1.38,TAU)
			if moment>2.92: continue
			var t := floorf(moment*16.)/16.
			var x: float = 58.*(stem.seed-.5) - t*34. + 12.*sin(6.*t)
			var y := -111.+t*37.+3.*cos(7.*t)
			var p: Vector2 = stem.screen+Vector2(x,y).round()*_lens.zoom
			if Rect2(0,0,640,360).has_point(p):
				_leaves.append(Vector3(p.x,p.y,t))
	var drawing := rain>.001 or had or not _bursts.is_empty() or Weather._night>0. or not _leaves.is_empty() or not _petals.is_empty()
	if drawing or _had_drawing:
		queue_redraw()
	_had_drawing = drawing
	_ripples.queue_redraw()


func _draw_waves() -> void:
	for wave in _waves:
		var p: Vector2 = _lens.project(Vector2(wave.x,wave.y))-_lens.residual
		var size: Vector2 = Vector2(wave.w*2,wave.w)*_lens.zoom
		_ripples.draw_texture_rect(_ring,Rect2(p-size*.5,size),false,Color(wave.z,0,0,.94*(1.-wave.z*wave.z)))


func _draw() -> void:
	for petal in _petals:
		var at := Vector2(petal.x,petal.y).round()
		var color := Color("ffb1b8") if sin(4.*petal.z)>0. else Color("ffe1c9")
		color.a=smoothstep(0.,.18,petal.z)*(1.-smoothstep(3.25,4.,petal.z))
		draw_rect(Rect2(at,Vector2(2,1)),color)
		draw_rect(Rect2(at+Vector2(signf(sin(6.*petal.z)),1),Vector2(1,1)),color.darkened(.13))
	for leaf in _leaves:
		var at := Vector2(leaf.x,leaf.y).round()
		var tone := Color("e7b652") if sin(9.*leaf.z)>.0 else Color("9a9937")
		tone.a = smoothstep(0.,.23,leaf.z)*(1.-smoothstep(2.42,2.87,leaf.z))
		draw_rect(Rect2(at,Vector2(3,1)),tone)
		draw_rect(Rect2(at+Vector2(1,signf(cos(leaf.z*6.))),Vector2(2,1)),tone.lightened(.16))
	for i in roundi(COUNT*Weather._rain):
		var d := _drops[i]
		var p := rain_pixel(d)
		var opacity := minf(.66,Weather._rain)*smoothstep(.0,.11,d.z)
		draw_line(p,p-FALL*(9.+i%10),Color(.83,.94,1,opacity),1.)
	for b in _bursts:
		var point := Vector2(b.x,b.y)
		var p: Vector2 = _ground.Capital.project_feet(_lens,point) if _ground.zone=="city" else _lens.project(point)
		for i in [-1,1]:
			var t := b.z
			var offset := Vector2(i*(1.+t*3.),-sin(PI*t)*float(3+i))
			draw_rect(Rect2((p+offset).round(),Vector2(1,2)),Color(.89,.98,1,1.-t))
	if Weather._night>.01 and Weather._rain<.4 and Weather.snow<.2:
		for i in 33:
			var t := Weather._elapsed*.75 + i*13.3
			var w := Vector2(i*191%920+14*sin(t),i*79%630+9*cos(t*1.3))
			w += ((_lens.focus-w)/Vector2(920,630)).round()*Vector2(920,630)
			var p: Vector2 = _lens.project(w)
			var brightness := (.5+.5*sin(t*2.))*Weather._night
			draw_rect(Rect2(p,Vector2(2,1)),Color(.85,1,.4,brightness))
