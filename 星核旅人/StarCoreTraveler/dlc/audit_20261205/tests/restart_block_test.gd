extends Node

## Focused check for the 2026-12-05 pause-page R guard:
##   - R is inert while the L3 echo film/dialogue or failure recovery owns the
##     chapter;
##   - Esc still opens and closes the pause page in those states;
##   - R works again once control is restored.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/tests/restart_block_test.tscn

const LEVEL_03: String = "res://scenes/level_03.tscn"
const P_CAP: String = "user://restart_block_capture.cfg"

var _checks: int = 0
var _failures: Array[String] = []
var _restart_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run()
	await _cleanup()
	print("RESTART_BLOCK_TEST checks=%d failures=%d" % [_checks, _failures.size()])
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


func _run() -> void:
	var level: Level03 = (load(LEVEL_03) as PackedScene).instantiate() as Level03
	level.chapter_progress_path = P_CAP
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await _wait_process(5)
	await _wait_physics(6)
	var pause: Node = level.get_pause_menu()
	var cine: Node = level.get_node_or_null("Cine")
	var player: L3Player = level.get_player()
	_check(pause != null and cine != null and player != null,
		"L3 exposes pause menu, echo film and player")
	if pause == null or cine == null or player == null:
		return
	pause.restart_requested.connect(func() -> void: _restart_count += 1)
	_reset_player_to_start(level, player)

	# --- echo film / dialogue: R must not restart, Esc still pauses ---------
	_check(not bool(level.call("is_restart_blocked")),
		"normal play is not restart-blocked")
	cine.call("play")
	await _wait_process(2)
	_check(bool(cine.call("is_active")), "echo film is active")
	_check(bool(level.call("is_restart_blocked")),
		"echo film marks restart blocked")
	var before: Vector2 = player.global_position
	pause.call("_handle_reset")
	await _wait_process(2)
	_check(_restart_count == 0 and player.global_position.is_equal_approx(before),
		"R during the echo film does not restart the chapter")
	pause.call("_handle_pause")
	await _wait_process(2)
	_check(bool(pause.call("is_open")) and get_tree().paused,
		"Esc still opens the pause page during the echo film")
	pause.call("resume")
	await _wait_process(2)
	_check(not bool(pause.call("is_open")) and not get_tree().paused,
		"Esc closes the pause page again")

	# --- failure recovery: R blocked, Esc still opens -----------------------
	level.call("_begin_recovery", "combat_retry")
	await _wait_process(2)
	_check(bool(level.call("is_restart_blocked")),
		"failure recovery marks restart blocked")
	before = player.global_position
	pause.call("_handle_reset")
	await _wait_process(2)
	_check(_restart_count == 0 and player.global_position.is_equal_approx(before),
		"R during failure recovery does not restart the chapter")
	pause.call("open_pause")
	await _wait_process(2)
	_check(bool(pause.call("is_open")) and get_tree().paused,
		"pause can still open over failure recovery")
	pause.call("_handle_reset")
	await _wait_process(2)
	_check(_restart_count == 0, "R is still inert from the paused recovery page")
	pause.call("resume")
	level.call("_cancel_recovery", true)
	await _wait_process(3)
	_check(not bool(level.call("is_restart_blocked")),
		"cancelled recovery clears the restart block")
	pause.call("_handle_reset")
	await _wait_process(2)
	_check(_restart_count == 1, "R works again after control is restored",
		str(_restart_count))


func _reset_player_to_start(level: Level03, player: L3Player) -> void:
	player.global_position = level.get_start_spawn()
	player.velocity = Vector2.ZERO


func _cleanup() -> void:
	get_tree().paused = false
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()
	var current: Node = get_tree().current_scene
	get_tree().current_scene = null
	if current != null:
		current.queue_free()
	await _wait_process(16)
	var absolute_path: String = ProjectSettings.globalize_path(P_CAP)
	if FileAccess.file_exists(absolute_path):
		DirAccess.remove_absolute(absolute_path)
