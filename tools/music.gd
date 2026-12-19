extends Node
## 本机配乐。只观察当前地图，不接管战斗计时、伤害结算或联机同步。

const TRACKS := {
	"court": preload("res://assets/music/court.ogg"),
	"bridges": preload("res://assets/music/bridges.ogg"),
	"ginkgo": preload("res://assets/music/ginkgo.ogg"),
	"kites": preload("res://assets/music/kites.ogg"),
	"breakers": preload("res://assets/music/breakers.ogg"),
	"triumph": preload("res://assets/music/triumph.ogg"),
}
const OUTSIDE := ["bridges", "ginkgo", "kites"]
const CROSSFADE := 1.6
const AFTER_COMBAT := 4.0
const BATTLE_SECTIONS := 4
const PRIORITY_CUES := ["caught", "miss", "whale", "tide", "win", "lose", "dodge"]
enum Reward { NONE, ENCOUNTER, OBJECTIVE }

var _voices: Dictionary[String, AudioStreamPlayer] = {}
var _power: Dictionary[String, float] = {}
var _from: Dictionary[String, float] = {}
var _song := ""
var _start_at := 0.0
var _fade := 0.0
var _duration := 1.0
var _scene_id := 0
var _zone := ""
var _next := {"wild": 0, "home": 2, "garden": 1}
var _explore := ""
var _bookmark := 0.0
var _court_time := 0.0
var _battle_section := 0
var _pending := Reward.NONE
var _hold := 0.0
var _check_in := 0.0
var _arena_stage := -1
var _resting := false
var _duck := 0.0
var _gain := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in TRACKS:
		var voice := AudioStreamPlayer.new()
		voice.stream = TRACKS[id]
		voice.volume_linear = 0.0
		add_child(voice)
		_voices[id] = voice
		_power[id] = 0.0
	Combat.cue_played.connect(_on_cue)
	Combat.audio_stopping.connect(_stop)
	GameState.field_rewarded.connect(_on_field_reward)


func _stop() -> void:
	set_process(false)
	for voice in _voices.values():
		voice.stop()


func _exit_tree() -> void:
	_stop()
	for voice in _voices.values():
		voice.stream = null


func set_volume(level: int) -> void:
	var muted := InputConfig.music_level == 0
	InputConfig.music_level = clampi(level, 0, 100)
	if not muted and InputConfig.music_level == 0:
		for id in _voices:
			if _voices[id].playing:
				if id == _song:
					_start_at = _voices[id].get_playback_position()
				_retire(id)
	elif muted and InputConfig.music_level > 0 and not _song.is_empty():
		_voices[_song].play(_start_at)
	_apply_gain()


func _on_cue(id: String) -> void:
	if id in PRIORITY_CUES:
		_duck = maxf(_duck, Combat.CUES[id].get_length() * 0.8)


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene and scene.get_instance_id() != _scene_id:
		_enter(scene)
	if scene:
		if _zone == "arena":
			_trial(scene)
		elif _zone == "wild" and not get_tree().paused:
			_field(scene, delta)
		if _song in OUTSIDE and _ending():
			_advance_playlist()
		elif _song == "triumph" and _ending():
			_resume()
	# 命中停顿会改变游戏时间，音乐本身和音量过渡仍按真实节奏走。
	_mix(delta / maxf(Engine.time_scale, 0.001))


func _enter(scene: Node) -> void:
	_scene_id = scene.get_instance_id()
	_zone = scene.scene_file_path.get_file().get_basename()
	_explore = ""
	_bookmark = 0.0
	_pending = Reward.NONE
	_hold = 0.0
	_check_in = 0.0
	_arena_stage = -1
	_resting = false
	match _zone:
		"city":
			_play("court", 1.1, _court_time)
		"wild", "home", "garden":
			_advance_playlist()
		"arena":
			_trial(scene)
		_:
			_play("", 0.5)


func _advance_playlist() -> void:
	var index: int = _next[_zone]
	_explore = OUTSIDE[index]
	_next[_zone] = (index + 1) % OUTSIDE.size()
	_bookmark = 0.0
	_play(_explore, CROSSFADE)


func _ending() -> bool:
	# 静音不解码，曲目保留到恢复音量。短尾奏只在结算时播放。
	if InputConfig.music_level == 0:
		return _song == "triumph"
	var voice := _voices[_song]
	return not voice.playing or voice.stream.get_length() - voice.get_playback_position() <= CROSSFADE


func _resume() -> void:
	if _explore.is_empty():
		_play("court", CROSSFADE, _court_time)
	elif _bookmark >= _voices[_explore].stream.get_length() - CROSSFADE:
		_advance_playlist()
	else:
		_play(_explore, CROSSFADE, _bookmark)


func _battle() -> void:
	if _song == "breakers":
		return
	# 四段各十六小节。每场从下一个强拍段落开始，连击不重新起奏。
	var offset := _voices["breakers"].stream.get_length() * _battle_section / BATTLE_SECTIONS
	_battle_section = (_battle_section + 1) % BATTLE_SECTIONS
	_play("breakers", 0.42, offset)


# 皇城中的独立回合赛不改变旷野警戒，也不触发野外奖励。
func duel(active: bool, won := false) -> void:
	if _zone!="city": return
	if active:
		_battle()
	elif won:
		_play("triumph",.45)
	elif _song=="breakers":
		_resume()


func _on_field_reward(objective_complete: bool) -> void:
	var scene := get_tree().current_scene
	if not scene or scene.scene_file_path != "res://scenes/wild.tscn":
		return
	if scene.get_instance_id() != _scene_id:
		_enter(scene)
	# 第六只精灵会同时结算单次遭遇和整轮探索，合并为一次胜利。
	if objective_complete:
		_pending = Reward.OBJECTIVE
	elif _pending == Reward.NONE:
		_pending = Reward.ENCOUNTER
	_check_in = 0.0


func _nearby_threat(scene: Node) -> bool:
	var player := scene.get_node_or_null("Player") as Node2D
	if not player:
		return false
	for enemy in Lan.members(scene, "monsters"):
		if enemy.get_parent() != scene or enemy.is_queued_for_deletion() or not enemy._spotted:
			continue
		if player.position.distance_squared_to(enemy.position) < Combat.AUDIBLE_RADIUS * Combat.AUDIBLE_RADIUS:
			return true
	return false


func _field(scene: Node, delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	_check_in -= delta
	if _check_in > 0.0:
		return
	_check_in = 0.1
	# 区块卸载也会减少在场精灵。只依据警戒和本机结算，避免路过边界误播。
	# 若奖励到账时附近仍在交战，等最后一只解除警戒再奏凯。
	if _nearby_threat(scene) or _pending == Reward.ENCOUNTER:
		if _pending == Reward.ENCOUNTER:
			_pending = Reward.NONE
		_hold = AFTER_COMBAT
		_battle()
	elif _pending == Reward.OBJECTIVE:
		_pending = Reward.NONE
		_hold = 0.0
		_play("triumph", 0.55)
	elif _song == "breakers" and _hold <= 0.0:
		_resume()


func _trial(scene: Node) -> void:
	if _arena_stage == scene.stage:
		return
	_arena_stage = scene.stage
	_resting = scene.stage == scene.Stage.SELECT
	match scene.stage:
		scene.Stage.WON:
			_play("triumph", 0.55)
		scene.Stage.LOST:
			_play("court", 1.2, _court_time)
		_:
			_battle()


func _play(id: String, seconds: float, at := 0.0) -> void:
	if _song == id:
		return
	# 过渡中再切换也从当前的音量起步，避免突然掐断上一段。
	_from = _power.duplicate()
	_song = id
	_start_at = at
	_fade = 0.0
	_duration = seconds
	if InputConfig.music_level > 0 and not id.is_empty() and not _voices[id].playing:
		_voices[id].volume_linear = 0.0
		_voices[id].play(at)


func _retire(id: String) -> void:
	var voice := _voices[id]
	if id == _explore:
		_bookmark = voice.get_playback_position()
	elif id == "court":
		_court_time = voice.get_playback_position()
	voice.stop()


func _mix(seconds: float) -> void:
	_duck = maxf(0.0, _duck - seconds)
	var target := 0.48 if _resting else 1.0
	if _duck > 0.0:
		target *= 0.52
	var old_gain := _gain
	_gain = move_toward(_gain, target, seconds * (8.0 if _gain > target else 1.6))
	if _fade < _duration and not _from.is_empty():
		_fade = minf(_fade + seconds, _duration)
		var ratio := smoothstep(0.0, _duration, _fade)
		for id in _voices:
			_power[id] = lerpf(_from[id], 1.0 if id == _song else 0.0, ratio)
			if _fade >= _duration and id != _song and _voices[id].playing:
				_retire(id)
	elif old_gain == _gain:
		return
	_apply_gain()


func _apply_gain() -> void:
	var volume := _gain * InputConfig.music_level / 100.0
	for id in _voices:
		# 用功率插值，再换算成振幅，避免两曲交叠时正中间音量下陷。
		_voices[id].volume_linear = sqrt(_power[id]) * volume
