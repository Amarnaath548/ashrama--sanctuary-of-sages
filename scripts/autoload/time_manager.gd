extends Node

enum Phase {
	BRAHMA_MUHURTA, # 04:00 - 08:00
	MADHYAHNA,      # 08:00 - 16:00
	SANDHYA,        # 16:00 - 20:00
	RATRI           # 20:00 - 04:00
}

signal phase_changed(new_phase: Phase)
signal hour_passed(hour: int, day: int)
signal speed_changed(speed_mult: float)

const SECONDS_PER_HOUR_1X := 20.0 # 24h = 480s = 8 real minutes at 1x

var day: int = 1
var hour_float: float = 5.5 # Start at 05:30 AM (Brahma Muhurta)
var speed_mult: float = 1.0
var is_paused: bool = false
var current_phase: Phase = Phase.BRAHMA_MUHURTA

var _last_int_hour: int = 5

func _process(delta: float) -> void:
	if is_paused or speed_mult <= 0.0:
		return
	advance_time(delta * speed_mult)

func advance_time(real_seconds: float) -> void:
	hour_float += real_seconds / SECONDS_PER_HOUR_1X
	if hour_float >= 24.0:
		hour_float -= 24.0
		day += 1

	var int_hour := int(floor(hour_float))
	if int_hour != _last_int_hour:
		_last_int_hour = int_hour
		hour_passed.emit(int_hour, day)

	var next_phase := compute_phase(hour_float)
	if next_phase != current_phase:
		current_phase = next_phase
		phase_changed.emit(current_phase)

func compute_phase(h: float) -> Phase:
	if h >= 4.0 and h < 8.0:
		return Phase.BRAHMA_MUHURTA
	elif h >= 8.0 and h < 16.0:
		return Phase.MADHYAHNA
	elif h >= 16.0 and h < 20.0:
		return Phase.SANDHYA
	return Phase.RATRI

func set_speed(mult: float) -> void:
	is_paused = (mult <= 0.0)
	if mult > 0.0:
		speed_mult = mult
	speed_changed.emit(0.0 if is_paused else speed_mult)

func get_phase_name(p: Phase = current_phase) -> String:
	match p:
		Phase.BRAHMA_MUHURTA: return "Brahma Muhurta"
		Phase.MADHYAHNA: return "Madhyahna"
		Phase.SANDHYA: return "Sandhya"
		Phase.RATRI: return "Ratri"
	return "Unknown"

func get_formatted_clock() -> String:
	var h := int(floor(hour_float)) % 24
	var m := int(floor((hour_float - floor(hour_float)) * 60.0))
	return "Day %d  %02d:%02d" % [day, h, m]

func get_ambient_color() -> Color:
	# Smooth diurnal lighting curve for CanvasModulate
	if hour_float >= 4.0 and hour_float < 7.5:
		var t := (hour_float - 4.0) / 3.5
		return Color(0.55, 0.58, 0.78).lerp(Color(1.0, 0.94, 0.86), t)
	elif hour_float >= 7.5 and hour_float < 16.0:
		return Color(1.0, 0.98, 0.94)
	elif hour_float >= 16.0 and hour_float < 20.0:
		var t := (hour_float - 16.0) / 4.0
		return Color(1.0, 0.90, 0.76).lerp(Color(0.45, 0.42, 0.65), t)
	else:
		return Color(0.42, 0.44, 0.66)

func get_wind_vector() -> Vector2:
	match current_phase:
		Phase.MADHYAHNA: return Vector2(1.0, 0.25)
		Phase.SANDHYA: return Vector2(0.7, 0.4)
		_: return Vector2(0.3, 0.1)
