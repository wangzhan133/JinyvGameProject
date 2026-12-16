extends RefCounted
## 动作表的每一项是身体与握点共用的画格编号。重复曝光用于呼吸、顿足和触地。
## 只调节演出，不对逻辑速度、碰撞或无敌时间作二次积分。
const STILL := 8
const CLIPS := {
	"idle": [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18],
	"start": [19, 20],
	"walk": [0, 1, 2, 3, 4, 5, 6, 7],
	"stop": [21, 22],
	"launch": [23, 24],
	"run": [25, 26, 27, 28, 29, 30],
	"brake": [31, 32, 33, 34, 35, 36, 37],
	"turn": [38, 39, 40, 41, 42, 43],
	"dash": [23, 24, 25, 28, 30],
	"hurt": [44, 45, 46, 47, 48],
	"down": [49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64],
	"rise": [64, 62, 60, 59, 56, 54, 53, 51, 8],
}
const FPS := {
	"idle": 10., "start": 16., "walk": 10., "stop": 15., "launch": 16., "run": 10.,
	"brake": 20., "turn": 25., "dash": 31.25, "hurt": 20., "down": 12., "rise": 18.,
}
const LOOP := ["idle", "walk", "run"]
const RUN_AFTER := .36
const BASE_SPEED := 128.
# 跑步 6 帧、走路 8 帧，每轮有两只脚分别触地。动作和声音按同一段路程计步。
const WALK_STEP := 30.
const RUN_STEP := BASE_SPEED * 3. / 10.

var clip := "idle"
var _remaining := 0.
var _moving_for := 0.
var _previous := Vector2.ZERO


static func rate(name: String, velocity: Vector2, facing: Vector2) -> float:
	if name not in ["run","walk"]: return 1.
	var pace := RUN_STEP if name=="run" else WALK_STEP
	var stride_speed: float = pace*2.*float(FPS[name])/CLIPS[name].size()
	var motion := clampf(velocity.length()/stride_speed,.18,1.8)
	return -motion if velocity.normalized().dot(facing)<-.45 else motion


static func column(animation: String, frame: int) -> int:
	var name := animation.get_slice("_", 0)
	var sequence: Array = CLIPS.get(name, CLIPS.idle)
	return sequence[clampi(frame, 0, sequence.size() - 1)]


func play(name: String) -> String:
	clip = name
	_remaining = 0. if name in LOOP else CLIPS[name].size() / float(FPS[name])
	if name in ["down", "rise", "dash"]:
		_previous = Vector2.ZERO
		_moving_for = 0.
	return clip


func step(dt: float, move: Vector2, boosted: bool, strafing := false) -> String:
	_remaining = maxf(0., _remaining - dt)
	var was_moving := not _previous.is_zero_approx()
	var moving := not move.is_zero_approx()
	var reverse := was_moving and moving and move.dot(_previous) < -.58
	var was_running := _moving_for >= RUN_AFTER
	var running := _moving_for + dt >= RUN_AFTER or boosted
	_moving_for = _moving_for + dt if moving else 0.
	_previous = move
	if clip in ["hurt", "rise"] and _remaining > 0.:
		return clip
	if not moving:
		if was_moving:
			return play("brake" if was_running or boosted else "stop")
		if clip in ["stop", "brake"] and _remaining > 0.:
			return clip
		return play("idle")
	if reverse and not strafing:
		return play("turn")
	if not was_moving:
		return play("start")
	if clip in ["start", "turn", "launch"] and _remaining > 0.:
		return clip
	if running and clip == "walk":
		return play("launch")
	return play("run" if running else "walk")
