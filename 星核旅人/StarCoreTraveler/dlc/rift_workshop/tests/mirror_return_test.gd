extends Node

## Hidden-route exit acceptance test (2026-12-05).
##
##   ... --headless --path . res://dlc/rift_workshop/tests/mirror_return_test.tscn
##
## The rift is armed as a real side entry, completed, then the 继续主线 button is
## pressed.  The test verifies the in-world mirror exists, the 0.3 s fade-in,
## the scripted 0.35 s walk finishing before the cut, and that the scene change
## happens only on a fully black frame.  It also keeps the existing DLC3 return
## contract: checkpoint, both gates, seated core and no boss start.

const RIFT_SCENE: String = "res://dlc/rift_workshop/rift_workshop.tscn"
const LOOM: String = "res://dlc/star_loom/star_loom.tscn"
const CHAPTER_PROGRESS = preload("res://scripts/ui/chapter_progress.gd")
const SIDE_ROUTE = preload("res://dlc/shared/side_route/side_route.gd")
const PROGRESS: String = "user://mirror_return_test.cfg"

var _checks: int = 0
var _failures: Array[String] = []
var _walk_done: bool = false
var _black_alpha: float = -1.0
var _spawned: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	await _run()
	_cleanup()
	print("RIFT_MIRROR_RETURN_TEST checks=%d failures=%d" % [
		_checks, _failures.size()
	])
	for failure: String in _failures:
		printerr("FAIL: " + failure)
	await _wait_process(16)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String, detail: String = "") -> void:
	_checks += 1
	var line: String = label + ("" if detail.is_empty() else " [" + detail + "]")
	if condition:
		print("PASS: " + line)
		return
	_failures.append(line)
	print("FAIL: " + line)


func _arm_side_route() -> void:
	SIDE_ROUTE.abort()
	SIDE_ROUTE._active = true
	SIDE_ROUTE._target_id = CHAPTER_PROGRESS.ID_RIFT
	SIDE_ROUTE._origin_id = SIDE_ROUTE.ORIGIN_LOOM
	SIDE_ROUTE._origin_path = LOOM
	SIDE_ROUTE._return_position = Vector2(420.0, 320.0)
	SIDE_ROUTE._origin_state = {}
	SIDE_ROUTE._progress_path = PROGRESS


func _run() -> void:
	_arm_side_route()
	var packed: PackedScene = load(RIFT_SCENE) as PackedScene
	_check(packed != null, "rift scene loads")
	if packed == null:
		return
	var rift: RiftWorkshop = packed.instantiate() as RiftWorkshop
	rift.show_intro_guide = false
	rift.show_intro_cinematic = false
	get_tree().root.add_child(rift)
	get_tree().current_scene = rift
	await _wait_process(8)
	await _wait_physics(8)
	_check(rift.is_side_entry(), "rift is armed as the hidden side entry")
	var player: L3Player = rift.get_player()
	var hud: RiftWorkshopHUD = rift.get_hud()
	player.global_position = rift.get_finish_position()
	player.velocity = Vector2.ZERO
	rift.get_camera().reset_smoothing()
	await _wait_physics(4)
	rift.call("_complete_chapter")
	await _wait_process(8)
	_check(hud.get_completion_primary_button().text == "继续主线"
		and hud.is_completion_primary_mainline(),
		"completion page offers 继续主线",
		hud.get_completion_primary_button().text)
	rift.mirror_return_mirror_spawned.connect(_on_mirror_spawned)
	rift.mirror_return_walk_finished.connect(_on_walk_finished)
	rift.mirror_return_blacked_out.connect(_on_blacked_out)
	hud.get_completion_primary_button().pressed.emit()
	await _wait_process(2)
	_check(_spawned and rift.is_mirror_return_active(),
		"pressing 继续主线 spawns the in-world mirror")
	_check(rift.get_mirror_return_mirror() != null,
		"the mirror node exists at the player")
	_check(not hud.is_completion_visible(),
		"the completion page gets out of the mirror's way")
	var alpha_early: float = rift.get_mirror_return_alpha()
	_check(alpha_early >= 0.0 and alpha_early < 0.99,
		"the mirror fades in instead of popping on",
		"%.2f" % alpha_early)

	var faded_in: bool = await _wait_until(
		func() -> bool: return rift.get_mirror_return_alpha() >= 0.99, 80
	)
	_check(faded_in, "the mirror reaches full opacity")
	var walking_seen: bool = await _wait_until(
		func() -> bool: return rift.is_mirror_return_walking(), 30
	)
	_check(walking_seen, "the scripted walk starts after the fade-in")
	var walk_done_before_cut: bool = await _wait_until(
		func() -> bool:
			return rift.is_mirror_return_walk_finished() \
				or get_tree().current_scene != rift,
		120
	)
	_check(
		walk_done_before_cut and _walk_done,
		"the 0.35 s walk into the glass finishes before the cut"
	)
	var black_started: bool = await _wait_until(
		func() -> bool:
			return rift.get_mirror_return_black_alpha() > 0.0 \
				or get_tree().current_scene != rift,
		120
	)
	_check(black_started, "the black fade starts after the walk")
	var cut_after_black: bool = await _wait_until(
		func() -> bool: return get_tree().current_scene != rift, 180
	)
	_check(cut_after_black, "the scene change happens after the fade")
	_check(_black_alpha >= 0.999,
		"the scene change waits for alpha = 1.0",
		"%.3f" % _black_alpha)
	_check(_walk_done, "the walk signal was recorded before the cut")
	var returned: bool = await _wait_for_scene(LOOM, 120)
	_check(returned, "the scene changes back to 星核织机", _current_path())
	if not returned:
		return
	await _wait_process(8)
	var loom: Node = get_tree().current_scene
	var loom_player: L3Player = loom.call("get_player") as L3Player
	var loom_checkpoint: LevelCheckpoint = loom.call("get_checkpoint") as LevelCheckpoint
	var loom_hud: LoomHUD = loom.call("get_hud") as LoomHUD
	_check(bool(loom.call("is_side_resume_active")),
		"the returned loom consumed the one-shot resume seed")
	_check(bool(loom.call("get_gate_first").is_open()),
		"the first gate is open on return")
	_check(bool(loom.call("is_second_gate_powered")),
		"the second gate is powered on return")
	_check(bool(loom.call("get_gate_second").is_open()),
		"the second gate curtain is passable on return")
	_check(bool(loom.call("get_core_bay").is_occupied()),
		"the cyan core is seated in the bay on return")
	_check(bool(loom.call("get_checkpoint").is_activated()),
		"the checkpoint is recorded on return")
	_check(loom_player.global_position.distance_to(loom_checkpoint.global_position) <= 1.0,
		"the player returns to the recorded checkpoint",
		str(loom_player.global_position))
	_check(not bool(loom.call("is_boss_active")),
		"return does not start the town boss fight")
	_check(loom_hud.get_event_text() == "回到检查点 · 继续主线",
		"the return line still reads 回到检查点 · 继续主线",
		loom_hud.get_event_text())
	print("MIRROR_RETURN walked=%s black=%.3f spawned=%s" % [
		str(walking_seen and _walk_done), _black_alpha, str(_spawned)
	])


func _on_mirror_spawned() -> void:
	_spawned = true


func _on_walk_finished() -> void:
	_walk_done = true


func _on_blacked_out(alpha: float) -> void:
	_black_alpha = alpha


func _cleanup() -> void:
	var current: Node = get_tree().current_scene
	get_tree().current_scene = null
	if current != null and is_instance_valid(current):
		current.queue_free()
	SIDE_ROUTE.abort()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()


func _current_path() -> String:
	var current: Node = get_tree().current_scene
	return current.scene_file_path if current != null else "null"


func _wait_for_scene(path: String, frames: int) -> bool:
	for _index: int in range(frames):
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return true
		await get_tree().process_frame
	return false


func _wait_until(predicate: Callable, frames: int) -> bool:
	for _index: int in range(frames):
		if bool(predicate.call()):
			return true
		await get_tree().process_frame
	return bool(predicate.call())


func _wait_process(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _wait_physics(count: int) -> void:
	for _index: int in range(count):
		await get_tree().physics_frame
