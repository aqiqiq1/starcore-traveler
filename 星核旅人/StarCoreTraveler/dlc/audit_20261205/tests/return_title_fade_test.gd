extends Node

## Focused acceptance for the 2026-12-05 demo polish pass:
##   - every pause / game-over 返回主界面 / 返回标题 row waits for the shared
##     black-only cover to reach alpha 1 before the real title scene change;
##   - the row is disabled immediately so a double click cannot fire twice;
##   - the cover duration stays in the requested 0.35..0.45 s band.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/tests/return_title_fade_test.tscn

const LEVEL_01: String = "res://scenes/level_01.tscn"
const LEVEL_02: String = "res://scenes/level_02.tscn"
const LEVEL_03: String = "res://scenes/level_03.tscn"
const TRIAL: String = "res://dlc/trial_chambers/trial_chambers.tscn"
const RIFT: String = "res://dlc/rift_workshop/rift_workshop.tscn"
const LOOM: String = "res://dlc/star_loom/star_loom.tscn"
const P_CAP: String = "user://return_title_fade_capture.cfg"

var _checks: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run()
	await _cleanup_title_scene()
	_cleanup_progress()
	print("RETURN_TITLE_FADE_TEST checks=%d failures=%d" % [_checks, _failures.size()])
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


func _wait_physics(count: int) -> void:
	for _index: int in range(count):
		await get_tree().physics_frame


func _has_property(object: Object, property_name: String) -> bool:
	for entry: Dictionary in object.get_property_list():
		if String(entry.get("name", "")) == property_name:
			return true
	return false


func _load(path: String) -> Node:
	var packed: PackedScene = load(path) as PackedScene
	var level: Node = packed.instantiate() if packed != null else null
	if level == null:
		return null
	for property_name: String in [
		"enable_start_menu", "show_intro_guide", "show_intro_cinematic",
		"show_mechanic_tips",
	]:
		if _has_property(level, property_name):
			if property_name == "enable_start_menu":
				level.set(property_name, false)
			else:
				level.set(property_name, false)
	if _has_property(level, "chapter_progress_path"):
		level.set("chapter_progress_path", P_CAP)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	get_tree().paused = false
	await _wait_process(5)
	await _wait_physics(5)
	return level


func _expect_black_handoff(
	case_label: String, level: Node, host: Node,
	menus: Array[Node], return_button: PixelMenuButton
) -> void:
	# Lambdas capture scalars by value; the holder keeps the signal write visible.
	var black_state: Array[float] = [-1.0]
	var switched_at_alpha: float = -1.0
	var switched: bool = false
	var started: int = Time.get_ticks_msec()
	return_button.pressed.emit()
	# The shared cover is created synchronously inside the button handler; the
	# signal must be attached before the next frame.
	var fade: CompletionMirrorFade = host.get_node_or_null(
		"CompletionMirrorFade"
	) as CompletionMirrorFade
	var cover_duration: float = fade.get_duration() if fade != null else -1.0
	if fade != null:
		fade.black_reached.connect(
			func(alpha: float) -> void: black_state[0] = alpha
		)
	_check(fade != null and is_instance_valid(fade),
		case_label + " creates the shared black cover")
	_check(return_button.disabled,
		case_label + " disables 返回 immediately (double-click guard)")
	await get_tree().process_frame
	# A second activation must not create another cover or request.
	var second_ignored: bool = true
	for ui: Node in menus:
		var second_fade: Node = ui.get_node_or_null("CompletionMirrorFade")
		if second_fade != null and second_fade != fade:
			second_ignored = false
	return_button.pressed.emit()
	await get_tree().process_frame
	_check(second_ignored, case_label + " second press adds no second cover")
	for _index: int in range(240):
		var current: Node = get_tree().current_scene
		if current != null and current != level:
			switched = true
			if fade != null and is_instance_valid(fade):
				switched_at_alpha = fade.get_cover_alpha()
			else:
				switched_at_alpha = black_state[0]
			break
		await get_tree().process_frame
	var elapsed_ms: int = Time.get_ticks_msec() - started
	var current: Node = get_tree().current_scene
	var path: String = current.scene_file_path if current != null else ""
	_check(switched and path == LEVEL_01,
		case_label + " returns to level_01.tscn", path)
	_check(black_state[0] >= 0.999,
		case_label + " black_reached alpha is 1 before the change",
		"%.3f" % black_state[0])
	_check(switched_at_alpha >= 0.999,
		case_label + " scene change only after cover alpha 1",
		"%.3f" % switched_at_alpha)
	_check(cover_duration >= 0.35 and cover_duration <= 0.45,
		case_label + " cover duration is 0.35..0.45 s",
		"%.3f" % cover_duration)
	_check(elapsed_ms >= 300,
		case_label + " hand-off is a real fade, not a hard cut",
		"%d ms" % elapsed_ms)
	_check(not get_tree().paused,
		case_label + " returning clears the tree pause")
	await _cleanup_title_scene()


func _case_pause(
	case_label: String, path: String, use_hud_pause: bool
) -> void:
	var level: Node = await _load(path)
	if level == null:
		_check(false, case_label + " loads " + path)
		return
	var hud: Node = level.get_node_or_null("HUD")
	var pause: Node = level.get_pause_menu() if level.has_method("get_pause_menu") else null
	var return_button: PixelMenuButton = null
	var host: Node = null
	var menus: Array[Node] = []
	if use_hud_pause:
		if level.has_method("_set_paused"):
			level.call("_set_paused", true)
		elif hud != null and hud.has_method("_set_paused"):
			hud.call("_set_paused", true)
		await _wait_process(3)
		return_button = hud.call("get_title_button") as PixelMenuButton
		host = hud
		menus.append(hud)
	else:
		if pause != null and pause.has_method("open_pause"):
			pause.call("open_pause")
		await _wait_process(3)
		return_button = pause.call("get_return_button") as PixelMenuButton
		host = pause
		menus.append(pause)
	_check(return_button != null and host != null, case_label + " exposes 返回")
	await _expect_black_handoff(case_label, level, host, menus, return_button)


func _case_game_over(case_label: String, path: String) -> void:
	var level: Node = await _load(path)
	if level == null:
		_check(false, case_label + " loads " + path)
		return
	var hud: Node = level.get_node_or_null("HUD")
	hud.call("show_game_over", true, 0)
	await _wait_process(4)
	var return_button: PixelMenuButton = hud.call("get_game_over_title_button") as PixelMenuButton
	_check(return_button != null, case_label + " exposes 返回标题")
	await _expect_black_handoff(case_label, level, hud, [hud], return_button)


func _run() -> void:
	await _case_pause("L1 pause", LEVEL_01, false)
	await _case_pause("L2 pause", LEVEL_02, false)
	await _case_pause("L3 pause", LEVEL_03, false)
	await _case_pause("trial pause", TRIAL, true)
	await _case_pause("rift pause", RIFT, true)
	await _case_pause("loom pause", LOOM, true)
	await _case_game_over("rift game over", RIFT)
	await _case_game_over("loom game over", LOOM)


func _cleanup_title_scene() -> void:
	var current: Node = get_tree().current_scene
	if current != null:
		var menu: Node = current.get_node_or_null("StartMenu")
		if menu != null and menu.has_method("stop_title_music_for_test"):
			menu.call("stop_title_music_for_test")
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()
	get_tree().paused = false
	get_tree().current_scene = null
	if current != null:
		current.queue_free()
	await _wait_process(12)


func _cleanup_progress() -> void:
	var absolute_path: String = ProjectSettings.globalize_path(P_CAP)
	if FileAccess.file_exists(absolute_path):
		DirAccess.remove_absolute(absolute_path)
