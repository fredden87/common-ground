extends RefCounted
class_name TestCase
## Base class for tests. Extend it and write methods named test_*.

var runner

func assert_true(cond: bool, msg := "expected true") -> void:
	if not cond:
		runner.fail(msg)

func assert_eq(a, b, msg := "") -> void:
	if a != b:
		runner.fail("%s expected %s == %s" % [msg, str(a), str(b)])
