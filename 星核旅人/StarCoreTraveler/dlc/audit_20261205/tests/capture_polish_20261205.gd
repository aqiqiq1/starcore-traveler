extends Node

## 640x360 evidence for the 2026-12-05 demo-polish pass.  Run WITHOUT headless:
##
##   Godot_v4.7.2-stable_win64_console.exe --path . --position 60,60 \
##     res://dlc/audit_20261205/tests/capture_polish_20261205.tscn
##
## Saves into screenshots/polish_20261205/:
##   01_return_title_black.png   L1 pause -> 返回主界面 at cover alpha 1
##   02_l1_pause_controls.png    L1 operation table (no E / 取核)
##   03_dlc2_pause_controls.png  rift operation table (8 rows)
##   04_empty_health_bar.png     L3 two empty cells (plus a 4x crop)
##   05_guard_warning.png        L3 normal windup warning (plus a 4x crop)

const OUT_DIR: String = "res://screenshots/polish_20261205"
const LEVEL_01: String = "res://scenes/level_01.tscn"
const LEVEL_03: String = "res://scenes/level_03.tscn"
const RIFT: String = "res://dlc/rift_workshop/rift_workshop.tscn"
const P_CAP: String = "user://polish_capture_20261205.cfg"

var _saved: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()
	_cleanup_progress()
	print("POLISH_CAPTURE saved=%d files=%s" % [_saved.size(), ", ".join(_saved)])
	get_tree().quit(0 if _saved.size() >= 5 else 1)


func _wait_process(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _wait_physics(count: int) -> void:
	for _index: int in range(count):
		await get_tree().physics_frame


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _has_property(object: Object, property_name: String) -> bool:
	for entry: Dictionary in object.get_property_list():
		if String(entry.get("name", "")) == property_name:
			return true
	return false


func _load(path: String, no_menu: bool, no_intro: bool) -> Node:
	var packed: PackedScene = load(path) as PackedScene
	var level: Node = packed.instantiate() if packed != null else null
	if level == null:
		return null
	if no_menu and _has_property(level, "enable_start_menu"):
		level.set("enable_start_menu", false)
	if no_intro:
		for property_name: String in [
			"show_intro_guide", "show_intro_cinematic", "show_mechanic_tips",
		]:
			if _has_property(level, property_name):
				level.set(property_name, false)
	if _has_property(level, "chapter_progress_path"):
		level.set("chapter_progress_path", P_CAP)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	get_tree().paused = false
	await _wait_process(6)
	await _wait_physics(6)
	return level


func _save(shot_name: String, crop_rect: Rect2i = Rect2i(), crop_scale: int = 1) -> void:
	await RenderingServer.frame_post_draw
	var directory: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(directory)
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(directory.path_join(shot_name))
	_saved.append(shot_name)
	print("SHOT %s size=%dx%d error=%d" % [
		shot_name, image.get_width(), image.get_height(), error
	])
	if crop_rect.size.x > 0 and crop_rect.size.y > 0:
		var crop: Image = image.get_region(crop_rect)
		crop.resize(
			crop.get_width() * crop_scale,
			crop.get_height() * crop_scale,
			Image.INTERPOLATE_NEAREST
		)
		var crop_name: String = shot_name.get_basename() + "_crop%d.png" % crop_scale
		crop.save_png(directory.path_join(crop_name))
		_saved.append(crop_name)
		print("SHOT %s size=%dx%d" % [
			crop_name, crop.get_width(), crop.get_height()
		])


func _cleanup(level: Node) -> void:
	if is_instance_valid(DemoAudio):
		DemoAudio.stop_world()
	get_tree().paused = false
	get_tree().current_scene = null
	if is_instance_valid(level):
		level.queue_free()
	await _wait_process(12)


func _cleanup_title() -> void:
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


func _run() -> void:
	await _capture_return_black()
	await _capture_l1_controls()
	await _capture_rift_controls()
	await _capture_empty_health()
	await _capture_guard_warning()


func _capture_return_black() -> void:
	var level: Node = await _load(LEVEL_01, true, false)
	if level == null:
		return
	level.call("_finish_intro")
	await _wait_process(10)
	await _wait_seconds(0.8)
	var pause: Node = level.call("get_pause_menu")
	pause.call("open_pause")
	await _wait_process(10)
	await _wait_seconds(0.25)
	var return_button: PixelMenuButton = pause.call("get_return_button") as PixelMenuButton
	return_button.pressed.emit()
	var fade: CompletionMirrorFade = pause.call("get_return_fade") as CompletionMirrorFade
	for _index: int in range(120):
		if fade != null and is_instance_valid(fade) and fade.get_cover_alpha() >= 0.999:
			break
		await get_tree().process_frame
	# The 0.05 s full-black hold leaves at least three drawn frames before the
	# real scene change, so this is the actual 640x360 black frame.
	await _save("01_return_title_black.png")
	for _index: int in range(120):
		var current: Node = get_tree().current_scene
		# change_scene_to_file passes through a transient null; wait for the
		# real title scene or the cleanup would free nothing and leave a visible
		# StartMenu on top of the following captures.
		if current != null and current != level:
			break
		await get_tree().process_frame
	await _cleanup_title()


func _capture_l1_controls() -> void:
	var level: Node = await _load(LEVEL_01, true, false)
	if level == null:
		return
	level.call("_finish_intro")
	await _wait_process(10)
	await _wait_seconds(0.8)
	var pause: Node = level.call("get_pause_menu")
	pause.call("open_pause")
	await _wait_process(4)
	await _wait_seconds(0.30)
	await _save("02_l1_pause_controls.png")
	pause.call("force_close")
	await _cleanup(level)


func _capture_rift_controls() -> void:
	var level: Node = await _load(RIFT, true, true)
	if level == null:
		return
	await _wait_seconds(1.0)
	level.call("_set_paused", true)
	await _wait_process(4)
	await _wait_seconds(0.30)
	var hud: Node = level.get_node("HUD")
	var controls: PixelMenuButton = hud.call("get_pause_controls_button") as PixelMenuButton
	controls.pressed.emit()
	await _wait_process(4)
	await _wait_seconds(0.15)
	await _save("03_dlc2_pause_controls.png")
	hud.call("close_controls")
	level.call("_set_paused", false)
	await _cleanup(level)


func _capture_empty_health() -> void:
	var level: Node = await _load(LEVEL_03, true, true)
	if level == null:
		return
	var hud: L3HUD = level.get_hud()
	var player: L3Player = level.get_player()
	var guard: L3Guard = level.get_guard()
	# Stay inside the real combat read so the level's own HUD refresh keeps the
	# two accepted hits instead of clearing them outside the arena.
	guard.set_suspended(true)
	player.global_position = Vector2(2010.0, 320.0)
	player.velocity = Vector2.ZERO
	level.get_camera().reset_smoothing()
	level.set("_player_hits", 2)
	hud.set_hits(2)
	level.call("_update_level_hud")
	await _wait_process(6)
	await _save(
		"04_empty_health_bar.png", Rect2i(8, 318, 96, 22), 4
	)
	await _cleanup(level)


func _capture_guard_warning() -> void:
	var level: Node = await _load(LEVEL_03, true, true)
	if level == null:
		return
	var hud: L3HUD = level.get_hud()
	var player: L3Player = level.get_player()
	var guard: L3Guard = level.get_guard()
	guard.reset_state(Vector2(2050.0, 320.0), true, true)
	guard.set_player_target(player)
	guard.set_suspended(false)
	player.global_position = Vector2(1978.0, 320.0)
	player.velocity = Vector2.ZERO
	player.face_direction(1)
	level.get_camera().reset_smoothing()
	await _wait_physics(4)
	hud.get_player_health_bar().set_state(2, 2)
	guard.call("_begin_normal")
	# warn_start is 0.20 s into the 0.50 s windup; this catches about 0.07 of
	# the 0.30 s warning, i.e. the earliest readable danger frame.
	await _wait_seconds(0.24)
	await _save(
		"05_guard_warning.png", Rect2i(210, 120, 260, 200), 3
	)
	guard.set_suspended(true)
	await _cleanup(level)


func _cleanup_progress() -> void:
	get_tree().paused = false
	var absolute_path: String = ProjectSettings.globalize_path(P_CAP)
	if FileAccess.file_exists(absolute_path):
		DirAccess.remove_absolute(absolute_path)
