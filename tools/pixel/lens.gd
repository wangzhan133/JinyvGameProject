extends RefCounted
## DEV LOG.01 — 地图与相机都以逻辑单位表示。只投影图块的根点，不旋转一整张地图。
## (16,0) 和 (0,16) 默认投影为 (16,8) 与 (-16,8)。任意转角都可逆。
const FRAME := Vector2i(640,360)
const CENTER := Vector2(320,191)
const TURN_SECONDS := 0.32
const SCALE := 1.41421356237
const PITCH := 0.5
const ZOOM_STEPS := [.385, .5, .625, .75, .875, 1., 1.125, 1.25, 1.5, 1.75]
const DEFAULT_STEP := 5

var zoom := 1.0
var zoom_step := DEFAULT_STEP
var room_size := Vector2.ZERO
var density := Vector2.ONE
var residual := Vector2.ZERO
var focus := Vector2.ZERO
var bearing := PI*0.25
var _start := PI*0.25
var _target := PI*0.25
var _time := TURN_SECONDS
var world_to_view := Transform2D.IDENTITY
var view_to_world := Transform2D.IDENTITY
var pivot := CENTER


## 固定场景按可见矩形构图，正北朝上。相机不跟人平移，震屏和滚轮也无法越界。
## 角色用独立的等比倍率，地图投影压缩纵深时不会压扁人物。
func frame_room(size: Vector2, actor_scale: float) -> void:
	room_size = size
	zoom = actor_scale
	bearing = 0.
	_time = TURN_SECONDS
	focus = room_size*.5
	pivot = Vector2(FRAME)*.5
	residual = Vector2.ZERO
	var scale := Vector2(FRAME)/room_size
	world_to_view = Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),Vector2.ZERO)
	view_to_world = world_to_view.affine_inverse()


## 回到皇城或旷野时恢复进入固定场景前的档位与朝向。
func open_field() -> void:
	if room_size==Vector2.ZERO: return
	room_size = Vector2.ZERO
	pivot = CENTER
	zoom = ZOOM_STEPS[zoom_step]
	bearing = _target
	_start = bearing
	_time = TURN_SECONDS


static func arrow(direction: Vector2) -> String:
	const DIRECTIONS := ["→","↘","↓","↙","←","↖","↑","↗"]
	return DIRECTIONS[posmod(roundi(direction.angle()*4./PI),8)]


func turn(steps: int) -> void:
	if room_size!=Vector2.ZERO: return
	_start = bearing
	_target += steps*PI*0.5
	_time = 0.0


func scroll(steps: int) -> void:
	if room_size!=Vector2.ZERO: return
	zoom_step = clampi(zoom_step + steps, 0, ZOOM_STEPS.size() - 1)


func step_zoom(dt: float) -> void:
	if room_size!=Vector2.ZERO: return
	zoom = move_toward(zoom, ZOOM_STEPS[zoom_step], 3.1 * dt)


func snap_pixel(point: Vector2) -> Vector2:
	return (point * density + Vector2(.5001,.5001)).floor() / density


func aim(point: Vector2, dt: float, offset := Vector2.ZERO) -> void:
	if room_size!=Vector2.ZERO: return
	focus = point
	if _time < TURN_SECONDS:
		_time = minf(_time + dt, TURN_SECONDS)
		bearing = lerpf(_start,_target,smoothstep(0.0,TURN_SECONDS,_time))
		if _time == TURN_SECONDS:
			_target = wrapf(_target,-PI,PI)
			bearing = _target
	var a := Vector2.from_angle(bearing)*SCALE
	if _time == TURN_SECONDS and a.abs().is_equal_approx(Vector2.ONE):
		a = a.round()
	a *= zoom
	var basis := Transform2D(Vector2(a.x,a.y*PITCH),Vector2(-a.y,a.x*PITCH),Vector2.ZERO)
	# 对齐输出像素。先固定脚点和地图各自的像素网格，避免平移时重复取整。
	basis.origin = snap_pixel(pivot - offset) - snap_pixel(basis.basis_xform(focus))
	# 离屏缓冲以整格平移，最终贴回主画面时再补上不足一格的部分。
	residual = basis.origin - basis.origin.round()
	world_to_view = basis
	view_to_world = basis.affine_inverse()


func project(logical: Vector2) -> Vector2:
	return snap_pixel(world_to_view.basis_xform(logical)) + world_to_view.origin


func unproject(screen: Vector2) -> Vector2:
	return view_to_world * screen


func axis(input: Vector2) -> Vector2:
	return view_to_world.basis_xform(input).normalized()


func send_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("axis_x",view_to_world.x)
	mat.set_shader_parameter("axis_y",view_to_world.y)
	mat.set_shader_parameter("corner",unproject(residual))
	mat.set_shader_parameter("pan",residual)
	mat.set_shader_parameter("magnification",zoom)
