extends Node

## Focused numeric contrast check for the 2026-12-05 readability pass:
##   - the empty health cell keeps its approved #211214 fill but gains a lighter
##     1 px rim, raising its contrast against the near-black cell frame;
##   - the L3 normal-windup warning starts at alpha 0.28 (was 0.10) and carries a
##     2 px bright edge.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/tests/contrast_test.tscn

const OLD_WINDUP_MIN_ALPHA: float = 0.10

var _checks: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run()
	print("CONTRAST_TEST checks=%d failures=%d" % [_checks, _failures.size()])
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


func _channel(value: float) -> float:
	var v: float = clampf(value, 0.0, 1.0)
	if v <= 0.04045:
		return v / 12.92
	return pow((v + 0.055) / 1.055, 2.4)


func _luminance(color: Color) -> float:
	return 0.2126 * _channel(color.r) + 0.7152 * _channel(color.g) \
		+ 0.0722 * _channel(color.b)


func _contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _run() -> void:
	var bar: PlayerHealthBar = PlayerHealthBar.new()
	add_child(bar)
	bar.set_state(0, 2)
	await get_tree().process_frame
	var frame: Color = bar.frame_color
	var old_empty: Color = Color(0.13, 0.07, 0.08, 0.98)
	var old_contrast: float = _contrast(old_empty, frame)
	var new_contrast: float = _contrast(bar.empty_rim_color, frame)
	_check(bar.current == 0 and bar.max_segments == 2,
		"two empty cells are the measured state")
	_check(bar.empty_rim_color != bar.empty_color,
		"empty cell keeps its approved fill and adds a separate rim colour")
	_check(new_contrast > old_contrast + 0.25,
		"empty rim improves contrast against the cell frame",
		"old=%.2f new=%.2f" % [old_contrast, new_contrast])
	print("HEALTH_EMPTY_CONTRAST old=%.2f new=%.2f frame=%s rim=%s" % [
		old_contrast, new_contrast, frame.to_html(), bar.empty_rim_color.to_html()
	])
	bar.queue_free()
	await get_tree().process_frame

	var guard: L3Guard = L3Guard.new()
	add_child(guard)
	await get_tree().process_frame
	var new_alpha: float = guard.get_windup_warning_min_alpha()
	var edge: float = guard.get_windup_warning_edge_width()
	_check(new_alpha >= 0.25 and new_alpha <= 0.30,
		"normal-windup warning fill starts at 0.25..0.30", "%.2f" % new_alpha)
	_check(new_alpha > OLD_WINDUP_MIN_ALPHA + 0.10,
		"normal-windup warning floor is a real visibility gain",
		"old=%.2f new=%.2f" % [OLD_WINDUP_MIN_ALPHA, new_alpha])
	_check(edge >= 2.0, "normal-windup warning carries a 2 px bright edge",
		"%.1f px" % edge)
	print("GUARD_WARNING old_alpha=%.2f new_alpha=%.2f edge=%.1fpx" % [
		OLD_WINDUP_MIN_ALPHA, new_alpha, edge
	])
	guard.queue_free()
	await get_tree().process_frame
