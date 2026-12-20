class_name InputRateLimiter
extends RefCounted

var max_per_second: int = 60
var _window_start_msec: int = -1
var _count_in_window: int = 0


func _init(new_max_per_second: int = 60) -> void:
	max_per_second = maxi(new_max_per_second, 1)


func allow(now_msec: int) -> bool:
	if now_msec < 0:
		return false
	if _window_start_msec < 0 or now_msec < _window_start_msec or now_msec - _window_start_msec >= 1000:
		_window_start_msec = now_msec
		_count_in_window = 0
	if _count_in_window >= max_per_second:
		return false
	_count_in_window += 1
	return true


func get_count_in_window() -> int:
	return _count_in_window


func reset() -> void:
	_window_start_msec = -1
	_count_in_window = 0
