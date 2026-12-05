extends Node

## Focused copy acceptance for the 2026-12-05 operation tables:
##   - L1 no longer advertises the non-existent E 取核 action; F is 交谈 / 阅读;
##   - every DLC table has eight rows, including SHIFT run and F read/close;
##   - 挥击（异相） / 整关重来 follow the base L3 naming.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/tests/controls_copy_test.tscn

const LEVEL_01: String = "res://scenes/level_01.tscn"

var _checks: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run()
	print("CONTROLS_COPY_TEST checks=%d failures=%d" % [_checks, _failures.size()])
	for failure: String in _failures:
		printerr("FAIL: " + failure)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String, detail: String = "") -> void:
	_checks += 1
	if condition:
		print("PASS: " + label + ("" if detail.is_empty() else " [" + detail + "]"))
		return
	_failures.append(label + ("" if detail.is_empty() else " [" + detail + "]"))
	print("FAIL: " + label + ("" if detail.is_empty() else " [" + detail + "]"))


func _wait_process(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _lines(text_value: String) -> Array[String]:
	var result: Array[String] = []
	for line: String in text_value.split("\n"):
		if not line.strip_edges().is_empty():
			result.append(line)
	return result


func _run() -> void:
	var level: Node = (load(LEVEL_01) as PackedScene).instantiate()
	level.set("enable_start_menu", false)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await _wait_process(4)
	var pause: Node = level.call("get_pause_menu")
	pause.call("open_pause")
	await _wait_process(3)
	var l1_text: String = String(pause.call("get_controls_text"))
	var l1_lines: Array[String] = _lines(l1_text)
	_check(not l1_text.contains("取核"), "L1 table has no 取核", l1_text)
	var has_e_line: bool = false
	var talk_line: String = ""
	for line: String in l1_lines:
		if line.strip_edges().ends_with("E"):
			has_e_line = true
		if line.contains("交谈 / 阅读"):
			talk_line = line
	_check(not has_e_line, "L1 table has no E-key row", l1_text)
	_check(not talk_line.is_empty() and talk_line.strip_edges().ends_with("F"),
		"L1 交谈 / 阅读 row is F", talk_line)
	_check(l1_text.contains("整关重来"), "L1 rows use 整关重来", l1_text)
	_check(l1_lines.size() == 7, "L1 table has seven real rows", str(l1_lines.size()))
	pause.call("force_close")
	await _wait_process(2)
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()
	get_tree().current_scene = null
	level.queue_free()
	await _wait_process(8)

	await _check_dlc("trial", TrialHUD.new())
	await _check_dlc("rift", RiftWorkshopHUD.new())
	await _check_dlc("loom", LoomHUD.new())


func _check_dlc(tag: String, hud: CanvasLayer) -> void:
	hud.name = "TestHUD"
	add_child(hud)
	await _wait_process(3)
	var text: String = String(hud.call("get_controls_text"))
	var lines: Array[String] = _lines(text)
	_check(lines.size() == 8, tag + " table has 8 rows", str(lines.size()))
	_check(text.contains("奔跑") and text.to_lower().contains("shift"),
		tag + " adds the SHIFT run row", text)
	_check(text.contains("阅读 / 关闭") and text.contains("F"),
		tag + " adds the F read/close row", text)
	_check(text.contains("挥击（异相）"), tag + " uses 挥击（异相）", text)
	_check(text.contains("整关重来") and not text.contains("重开"),
		tag + " uses 整关重来", text)
	_check(not text.contains("攻击"), tag + " no longer says 攻击", text)
	hud.queue_free()
	await _wait_process(3)
