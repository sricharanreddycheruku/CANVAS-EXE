extends SceneTree
## Headless test suite. Run with:
##   godot --headless --path <project> --script res://tests/run_tests.gd
## Add `-- --only=<name>` to run one test (for example `--only=corruption`) or one area
## (`--only=rules`); a partial test name also matches. Exits with code 1 if any check fails.

const AREAS := ["core", "player", "levels", "rules", "ui"]


func _initialize() -> void:
	var only := ""
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
	var ran := 0
	for area in AREAS:
		var suite = load("res://tests/test_%s.gd" % area).new()
		var tests: Dictionary = suite.tests()
		for name in tests:
			if only.is_empty() or area == only or name.contains(only):
				tests[name].call()
				ran += 1
	var base = load("res://tests/test_base.gd")
	if ran == 0:
		printerr("no test matches --only=%s" % only)
		quit(1)
		return
	print("%d checks, %d failed" % [base.checks, base.failures])
	quit(1 if base.failures > 0 else 0)
