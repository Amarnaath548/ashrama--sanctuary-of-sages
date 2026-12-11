extends Node

var _drone_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _drone_phase: float = 0.0
var _sample_rate: float = 22050.0
var _enabled: bool = true

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_enabled = false
		return

	_drone_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.25
	_drone_player.stream = gen
	_drone_player.volume_db = -20.0
	add_child(_drone_player)
	_drone_player.play()

	_sfx_player = AudioStreamPlayer.new()
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = _sample_rate
	sfx_gen.buffer_length = 0.4
	_sfx_player.stream = sfx_gen
	_sfx_player.volume_db = -12.0
	add_child(_sfx_player)

func _process(_delta: float) -> void:
	if not _enabled or _drone_player == null:
		return
	var pb := _drone_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return

	var shanti_ratio := clampf(VastuGrid.shanti_global / 100.0, 0.0, 1.0)
	# Base Sa = 130.81 Hz (C3), Pa = 196.0 Hz (G3), plus slight dissonance when Shanti < 0.35
	var base_freq := 130.81
	var fifth_freq := 196.0 if shanti_ratio >= 0.35 else 185.0
	var frames := pb.get_frames_available()
	for i in frames:
		var t := _drone_phase / _sample_rate
		var sa := sin(TAU * base_freq * t) * 0.35 + sin(TAU * base_freq * 2.0 * t) * 0.15
		var pa := sin(TAU * fifth_freq * t) * (0.20 + 0.12 * shanti_ratio)
		var sample := (sa + pa) * 0.35
		pb.push_frame(Vector2(sample, sample))
		_drone_phase += 1.0
		if _drone_phase >= _sample_rate * 100.0:
			_drone_phase = 0.0

func play_chime(freq: float = 528.0, duration: float = 0.3) -> void:
	if not _enabled or _sfx_player == null:
		return
	_sfx_player.play()
	var pb := _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var count := mini(pb.get_frames_available(), int(_sample_rate * duration))
	for i in count:
		var t := float(i) / _sample_rate
		var env := exp(-t * 8.0)
		var s := sin(TAU * freq * t) * env * 0.5
		pb.push_frame(Vector2(s, s))
