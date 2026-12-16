extends Node3D
## 三声贝只管理本次谜题和视觉。按键、命中判定、奖励事务和日期由潜水区域管理。

signal reward_requested()

const VOICES := ["月贝（一珠）", "翼贝（二珠）", "冠贝（三珠）"]
const OPEN_ANGLE := -1.94
const RISE := 0.49
const TREASURE_Y := -0.318
const FREQUENCIES := [392.0, 493.88, 587.33, 783.99, 220.0]
const TONE_RATE := 22050
@export var enamel: StandardMaterial3D

var _bells: Array[Node3D] = []
var _places: Array[Vector3] = []
var _tones: Array[AudioStreamPlayer3D] = []
static var _bank: Array[AudioStreamWAV] = []
var _strokes := [0.0, 0.0, 0.0]
var _age := 0.0
var _progress := 0
var _opening := false
var _waiting := false
var _claimed := false
var _opening_tween: Tween
@onready var _lid: MeshInstance3D = $Visual/Lid
@onready var _prize: MeshInstance3D = $Visual/Prize


func _ready() -> void:
	for key in ["Moon", "Wings", "Crown"]:
		var shell := $Visual.get_node(key) as MeshInstance3D
		var nacre := enamel.duplicate() as StandardMaterial3D
		nacre.emission_enabled = true
		nacre.emission = Color(0.99, 0.72, 0.34)
		nacre.emission_energy_multiplier = 0.0
		shell.material_override = nacre
		_bells.append(shell)
		_places.append(shell.position)
	for index in FREQUENCIES.size():
		var note := AudioStreamPlayer3D.new()
		if index >= _bank.size():
			_bank.append(_bell_note(FREQUENCIES[index], index == 4))
		note.stream = _bank[index]
		note.volume_db = -10.0
		note.unit_size = 7.0
		note.max_distance = 34.0
		add_child(note)
		_tones.append(note)
	_show_claim_state()


func targets() -> Array[Node3D]:
	return _bells.duplicate()


func is_solved() -> bool:
	return _progress == VOICES.size()


func hint() -> String:
	if _claimed:
		return "今日声贝宝箱已领取"
	if _opening:
		return "三声共鸣，宝箱正在开启"
	if _waiting:
		return "正在收取宝藏"
	if is_solved():
		return "再敲任一声贝领取宝藏"
	if _progress == 0:
		return "按珍珠从少到多敲响声贝 · 先找一珠月贝"
	return "%d/3 · 接着敲%s" % [_progress, VOICES[_progress]]


func hit(target: Node3D) -> String:
	var index := _bells.find(target)
	if index < 0 or _claimed or _opening or _waiting:
		return hint()
	if is_solved():
		_request_reward()
		return hint()
	if index != _progress:
		_strokes[index] = -1.0
		_sound(4, target.position)
		if index < _progress:
			return "这枚已经响过了 · " + hint()
		return "顺序不对，已保留进度 · " + hint()
	_strokes[index] = 1.0
	_sound(index, target.position)
	_progress += 1
	if is_solved():
		_open_chest()
		return hint()
	return "%s响了 · %s" % [VOICES[index], hint()]


func set_claimed(value: bool) -> void:
	# A rejected transaction leaves the open chest available for another try.
	if _waiting and not value:
		_waiting = false
		return
	if value == _claimed:
		return
	_claimed = value
	_waiting = false
	_opening = false
	_progress = VOICES.size() if value else 0
	_strokes.fill(0.0)
	if is_instance_valid(_opening_tween):
		_opening_tween.kill()
	if is_node_ready():
		_show_claim_state()


func _show_claim_state() -> void:
	_lid.rotation.x = OPEN_ANGLE if _claimed else 0.0
	_prize.visible = not _claimed
	_prize.position.y = TREASURE_Y


func _open_chest() -> void:
	_opening = true
	_opening_tween = create_tween()
	_opening_tween.tween_property(_lid, "rotation:x", OPEN_ANGLE, 0.74).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_opening_tween.parallel().tween_property(_prize, "position:y", RISE, 0.68).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_opening_tween.parallel().tween_callback(_sound.bind(3, Vector3.ZERO)).set_delay(0.33)
	_opening_tween.tween_callback(_request_reward)


func _request_reward() -> void:
	_opening = false
	if _waiting or _claimed:
		return
	_waiting = true
	reward_requested.emit()


func _process(delta: float) -> void:
	_age += delta
	for index in _bells.size():
		var shell := _bells[index] as MeshInstance3D
		var phase := _age * 1.18 + index * 2.3
		var wave: float = _strokes[index]
		var answered := index < _progress and not _claimed
		var offset := 0.14 if answered else 0.0
		offset += sin(phase) * 0.078 + maxf(0.0, wave) * 0.18
		shell.position = _places[index] + Vector3.UP * offset
		shell.rotation.z = cos(phase) * 0.053 + absf(wave) * sin(wave * 12.0) * 0.203
		var nacre := shell.material_override as StandardMaterial3D
		nacre.emission_energy_multiplier = (0.145 if answered else 0.0) + maxf(0.0, wave) * 0.67
		_strokes[index] = move_toward(wave, 0.0, delta * 1.69)


func _sound(index: int, at: Vector3) -> void:
	_tones[index].position = at
	_tones[index].play()


func _bell_note(frequency: float, muted: bool) -> AudioStreamWAV:
	# A short strike with two inharmonic overtones. The muted note decays first.
	var note := AudioStreamWAV.new()
	note.format = AudioStreamWAV.FORMAT_16_BITS
	note.mix_rate = TONE_RATE
	var samples := PackedByteArray()
	var count := int(TONE_RATE * (0.27 if muted else 0.96))
	samples.resize(count * 2)
	for i in count:
		var t := float(i) / TONE_RATE
		var p := TAU * t * frequency
		var partials := sin(p) + exp(-7.0*t) * (0.29*sin(p*2.02) + 0.16*sin(p*3.74))
		var envelope := minf(1.0,t*240.0) * exp((-22.0 if muted else -5.5) * t)
		envelope *= minf(1.0, (count-i) / 300.0)
		samples.encode_s16(2*i, int(18900 * envelope * partials))
	note.data = samples
	return note
