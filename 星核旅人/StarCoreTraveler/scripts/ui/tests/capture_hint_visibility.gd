extends Node

## 640x360 live-viewport evidence for the 2026-12-05 top-left hint pass.
## Run WITHOUT --headless (the viewport must actually render):
##   Godot_v4.7.2-stable_win64_console.exe --path . --position 60,60 \
##     res://scripts/ui/tests/capture_hint_visibility.tscn
##
## Saves screenshots/hint_visibility_20261205/:
##   no_event_sky.png           L1 sky, only the borderless top scrim
##   event_soft_sky.png         L1 sky, event + soft backing
##   event_seq_1.png            first of two back-to-back events
##   event_seq_2.png            second event after the first fades out
##   no_event_dark_wall.png     Star Loom interior wall, only the top scrim
##   event_soft_dark_wall.png   Star Loom interior wall, event + soft backing
##
## The HUD is the real shared HudObjective in each real chapter scene.  No
## layout, gameplay or asset is changed; the captures only call the public
## clear_event()/show_event() API and save the live viewport.

const OUT_DIR: String = "res://screenshots/hint_visibility_20261205"
const SKY_SCENE: String = "res://scenes/level_01.tscn"
const WALL_SCENE: String = "res://dlc/star_loom/star_loom.tscn"
const SKY_EVENT: String = "青核入仓 · 月门通电开启"
const SEQ_ONE: String = "守卫苏醒"
const SEQ_TWO: String = "同相无效 · 换相成异相再打核心"
const WALL_EVENT: String = "织机启动 · 异相攻击打节点"

var _saved: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	await _capture_sky()
	await _capture_wall()
	print("HINT_VISIBILITY_CAPTURE saved=%d files=%s" % [
		_saved.size(), ", ".join(_saved)
	])
	get_tree().quit(0 if _saved.size() >= 6 else 1)


func _wait_process(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _wait_physics(count: int) -> void:
	for _index: int in range(count):
		await get_tree().physics_frame


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _wait_until(predicate: Callable, timeout_seconds: float) -> bool:
	var started: int = Time.get_ticks_msec()
	var limit: int = int(timeout_seconds * 1000.0)
	while Time.get_ticks_msec() - started < limit:
		if bool(predicate.call()):
			return true
		await get_tree().process_frame
	return false


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var directory: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(directory)
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(directory.path_join(name))
	_saved.append(name)
	print("SHOT %s size=%dx%d error=%d" % [
		name, image.get_width(), image.get_height(), error
	])


func _load(path: String, no_menu: bool, finish_intro: bool) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	if no_menu:
		level.set("enable_start_menu", false)
	if _has_property(level, "show_intro_guide"):
		level.set("show_intro_guide", false)
	if _has_property(level, "show_intro_cinematic"):
		level.set("show_intro_cinematic", false)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	get_tree().paused = false
	await _wait_process(10)
	await _wait_physics(8)
	if finish_intro and level.has_method("_finish_intro"):
		level.call("_finish_intro")
		await _wait_process(10)
	level.set_process(false)
	level.set_physics_process(false)
	get_tree().paused = false
	await _wait_seconds(0.35)
	return level


func _has_property(object: Object, property_name: String) -> bool:
	for entry: Dictionary in object.get_property_list():
		if String(entry.get("name", "")) == property_name:
			return true
	return false


func _header_of(level: Node) -> HudObjective:
	var hud: Node = level.get_node_or_null("HUD")
	if hud == null:
		return null
	if hud.has_method("get_compact_header"):
		return hud.call("get_compact_header") as HudObjective
	if hud.has_method("get_header"):
		return hud.call("get_header") as HudObjective
	return null


func _cleanup(level: Node) -> void:
	DemoAudio.stop_world()
	get_tree().paused = false
	get_tree().current_scene = null
	if level != null and is_instance_valid(level):
		level.queue_free()
	await _wait_process(8)


func _capture_sky() -> void:
	print("=== SKY BACKGROUND ===")
	var level: Node = await _load(SKY_SCENE, true, true)
	var header: HudObjective = _header_of(level)
	if header == null:
		print("CAPTURE_FAIL sky header missing")
		await _cleanup(level)
		return
	header.clear_event()
	await _wait_seconds(0.25)
	await _save("no_event_sky.png")

	header.show_event(SKY_EVENT, 2.6)
	await _wait_until(func() -> bool:
		return header.get_event_backing_opacity() > 0.98
	, 1.0)
	await _save("event_soft_sky.png")

	# Long copy must stop at 360 px with an ellipsis and a 372 px soft backing.
	var long_event: String = (
		"同相无效 · 换相成异相再打核心 · 这段事件文本故意超过三百六十像素用来检查省略号"
	)
	header.clear_event()
	await _wait_process(2)
	header.show_event(long_event, 2.6)
	await _wait_until(func() -> bool:
		return (
			header.get_event_text() == long_event
			and header.get_event_backing_opacity() > 0.98
		)
	, 1.0)
	await _save("event_long_clipped.png")

	# Two real back-to-back events: capture each while it owns the row.
	header.clear_event()
	await _wait_process(2)
	header.show_event(SEQ_ONE, 1.2)
	header.show_event(SEQ_TWO, 1.2)
	await _wait_until(func() -> bool:
		return (
			header.get_event_text() == SEQ_ONE
			and header.get_event_backing_opacity() > 0.98
		)
	, 1.0)
	await _save("event_seq_1.png")
	var switched: bool = await _wait_until(func() -> bool:
		return (
			header.get_event_text() == SEQ_TWO
			and header.get_event_backing_opacity() > 0.98
		)
	, 3.0)
	if switched:
		await _save("event_seq_2.png")
	else:
		print("CAPTURE_FAIL second queued event did not reach full fade")
	header.clear_event()
	await _cleanup(level)


func _capture_wall() -> void:
	print("=== DARK WALL BACKGROUND ===")
	var level: Node = await _load(WALL_SCENE, false, false)
	var header: HudObjective = _header_of(level)
	if header == null:
		print("CAPTURE_FAIL wall header missing")
		await _cleanup(level)
		return
	header.clear_event()
	await _wait_seconds(0.25)
	await _save("no_event_dark_wall.png")

	header.show_event(WALL_EVENT, 2.6)
	await _wait_until(func() -> bool:
		return header.get_event_backing_opacity() > 0.98
	, 1.0)
	await _save("event_soft_dark_wall.png")
	header.clear_event()
	await _cleanup(level)
