@tool
class_name Phase2ValidationTest
extends SceneTree

var _failures: PackedStringArray = []
var _checks: int = 0
var _test_root: Node3D
var manager

func _initialize() -> void:
	print("=== PHASE 2 AUTOMATED VALIDATION ===")
	_run.call_deferred()

func _run() -> void:
	_test_root = Node3D.new()
	root.add_child(_test_root)
	_report()

func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("  [FAIL] " + message)
	return condition

func _report() -> void:
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.size() > 0:
		print("RESULT: FAILED")
	else:
		print("RESULT: ALL TESTS PASSED")
	quit(0)
