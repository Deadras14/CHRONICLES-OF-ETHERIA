class_name NetworkIdAllocator
extends RefCounted

const FIRST_ID := 1

var _next_id: int = 1


func allocate() -> int:
	var allocated_id := _next_id
	_next_id += 1
	return allocated_id


func reset() -> void:
	_next_id = FIRST_ID
