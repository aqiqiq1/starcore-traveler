extends Node

## 640x360 evidence for the 2026-12-05 rift polish.
##
## Run WITHOUT --headless, because these are real viewport frames:
##   D:/Godot/Godot_v4.7.2-stable_win64_console.exe --resolution 640x360 \
##     --path . res://dlc/rift_workshop/tests/capture_rift_polish_20261205.tscn
##
## Saves to res://screenshots/rift_polish_20261205/:
##   01_clone_warning.png        real mirror copy + 1 px pulsing outline
##   02_clone_release.png        the same double's single thin low arc
##   03_completion_mirror.png    exit mirror fading in after 继续主线
##   04_walk_fade.png            body into the glass + black starting
##   05_back_in_town.png         DLC3 checkpoint, mirror gate ripple, black lift

const OUT_DIR: String = "res://screenshots/rift_polish_20261205"
const RIFT: String = "res://dlc/rift_workshop/rift_workshop.tscn"
const LOOM: String = "res://dlc/star_loom/star_loom.tscn"
const CHAPTER_PROGRESS = preload("res://scripts/ui/chapter_progress.gd")
const SIDE_ROUTE = preload("res://dlc/shared/side_route/side_route.gd")
const PROGRESS: String = "user://rift_polish_capture.cfg"

var _saved: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for tip_id: String in [
		"polarity", "core_carry", "relay_link", "float_platform",
		"rift_mirror_tip", "rift_core_tip",
	]:
		MechanicTips.mark_seen(tip_id)
	await get_tree().process_frame
	get_window().size = Vector2i(640, 360)
	DisplayServer.window_set_size(Vector2i(640, 360))
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	await _run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	SIDE_ROUTE.abort()
	print("RIFT_POLISH_CAPTURE saved=%d files=%s" % [
		_saved.size(), ", ".join(_saved)
	])
	await _cleanup()
	get_tree().quit(0 if _saved.size() == 5 else 1)


func _cleanup() -> void:
	var current: Node = get_tree().current_scene
	get_tree().current_scene = null
	if current != null and is_instance_valid(current):
		current.queue_free()
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()
	await _wait_process(20)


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
	var packed: PackedScene = load(RIFT) as PackedScene
	if packed == null:
		printerr("RIFT_POLISH_CAPTURE missing rift scene")
		return
	var rift: RiftWorkshop = packed.instantiate() as RiftWorkshop
	rift.show_intro_guide = false
	rift.show_intro_cinematic = false
	get_tree().root.add_child(rift)
	get_tree().current_scene = rift
	await _wait_process(8)
	await _wait_physics(8)

	var player: L3Player = rift.get_player()
	var camera: Camera2D = rift.get_camera()
	var hud: RiftWorkshopHUD = rift.get_hud()
	var boss: RiftMirrorBoss = rift.get_boss()
	player.global_position = Vector2(1450.0, 320.0)
	player.velocity = Vector2.ZERO
	camera.reset_smoothing()
	await _wait_physics(5)
	var active: bool = await _wait_until(
		func() -> bool: return rift.is_boss_active(), 240
	)
	if not active:
		printerr("RIFT_POLISH_CAPTURE boss never became active")
		return
	boss.set_attacks_enabled(false)
	boss.debug_set_phase(1)
	await _wait_seconds(0.9)
	await _close_popup(hud, rift)

	# 1. Warning: sample inside the 0.6 s fade so the copy is fully readable.
	boss.debug_force_clone()
	var warning: bool = await _wait_until(
		func() -> bool: return boss.get_attack_state_name() == "CLONE_WARN", 40
	)
	if not warning:
		printerr("RIFT_POLISH_CAPTURE clone warning never started")
		return
	await _wait_seconds(0.54)
	print("CLONE_WARN state=%s alpha=%.2f outline=%d rect=%d" % [
		boss.get_attack_state_name(), boss.get_clone_alpha(),
		boss.get_clone_outline_draw_count(),
		boss.get_clone_warning_rect_draw_count(),
	])
	await _save("01_clone_warning")

	# 2. Release: one thin arc, no rectangle.
	var released: bool = await _wait_until(
		func() -> bool: return boss.get_attack_state_name() == "CLONE_RELEASE", 90
	)
	if not released:
		printerr("RIFT_POLISH_CAPTURE clone release never started")
		return
	await _wait_seconds(0.06)
	print("CLONE_RELEASE state=%s alpha=%.2f release_draws=%d" % [
		boss.get_attack_state_name(), boss.get_clone_alpha(),
		boss.get_clone_release_draw_count(),
	])
	await _save("02_clone_release")

	# 3. Completion -> 继续主线 -> mirror fading in at the player.  The real
	# fight is resolved first so the capture shows the real, collapsed boss
	# state instead of a live form-2 mirror in the background.
	boss.debug_force_defeat()
	await _wait_until(func() -> bool: return boss.is_collapse_finished(), 180)
	await _wait_seconds(0.20)
	player.global_position = rift.get_finish_position()
	player.velocity = Vector2.ZERO
	camera.reset_smoothing()
	await _wait_physics(4)
	rift.call("_complete_chapter")
	await _wait_process(20)
	hud.get_completion_primary_button().pressed.emit()
	await _wait_seconds(0.12)
	print("EXIT_MIRROR active=%s alpha=%.2f completion=%s" % [
		str(rift.is_mirror_return_active()), rift.get_mirror_return_alpha(),
		str(hud.is_completion_visible()),
	])
	await _save("03_completion_mirror")

	# 4. Body reaches the glass, ripple runs, black starts.  Sample after the
	# walk had time to finish (0.3 fade-in + 0.35 walk) and a little fade.
	await _wait_seconds(0.78)
	print("EXIT_FADE walk_done=%s black=%.2f ripple=%s" % [
		str(rift.is_mirror_return_walk_finished()),
		rift.get_mirror_return_black_alpha(),
		str(rift.get_mirror_return_mirror() != null
			and rift.get_mirror_return_mirror().is_ripple_active()),
	])
	await _save("04_walk_fade")

	# 5. Back in DLC3: checkpoint, mirror gate ripple, black lifting.
	var returned: bool = await _wait_for_scene(LOOM, 240)
	if not returned:
		printerr("RIFT_POLISH_CAPTURE did not return to star loom")
		return
	await _wait_seconds(0.30)
	var loom: Node = get_tree().current_scene
	var gate: MirrorRiftGate = loom.call("get_hidden_rift_gate") as MirrorRiftGate
	print("LOOM_BACK black=%.2f ripple=%s checkpoint=%s" % [
		float(loom.call("get_mirror_black_cover_alpha")),
		str(gate.is_ripple_active()),
		str(loom.call("get_checkpoint").is_activated()),
	])
	await _save("05_back_in_town")


func _close_popup(hud: RiftWorkshopHUD, rift: RiftWorkshop) -> void:
	var popup: MechanicPopup = rift.get_mechanic_popup()
	if popup != null and popup.is_open():
		popup.close()
		await _wait_process(4)
	hud.hide_event()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var absolute: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute)
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(absolute.path_join(file_name + ".png"))
	if error == OK:
		_saved.append(file_name + ".png")
	print("SHOT %s size=%dx%d error=%d" % [
		file_name, image.get_width(), image.get_height(), error
	])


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


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout
