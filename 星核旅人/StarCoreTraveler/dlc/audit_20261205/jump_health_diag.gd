extends Node

## Diagnostic: does the L3 health read change when the player is airborne with
## no combat?  Run headless:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/jump_health_diag.tscn

const L3: String = "res://scenes/level_03.tscn"


func _ready() -> void:
	await get_tree().process_frame
	var level: Node = (load(L3) as PackedScene).instantiate()
	level.set("show_intro_cinematic", false)
	if level.has_method("set"):
		level.set("enable_start_menu", false)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await get_tree().process_frame
	await get_tree().process_frame
	var guard: Node = level.call("get_guard")
	guard.call("set_suspended", true)
	var player: Node = level.call("get_player")
	var hud: Node = level.call("get_hud")
	player.global_position = Vector2(240.0, 320.0)
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("GROUND health=%d hits=%d on_floor=%s" % [
		hud.get_player_health_bar().get_current(),
		level.get("_player_hits"),
		str(player.is_on_floor()),
	])
	Input.action_press(&"jump")
	await get_tree().physics_frame
	Input.action_release(&"jump")
	var peak: float = 0.0
	for i in range(24):
		await get_tree().physics_frame
		peak = minf(peak, player.global_position.y)
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	print("AIR health=%d hits=%d on_floor=%s peak_y=%.1f" % [
		hud.get_player_health_bar().get_current(),
		level.get("_player_hits"),
		str(player.is_on_floor()),
		peak,
	])
	for i in range(40):
		await get_tree().physics_frame
	print("LAND health=%d hits=%d on_floor=%s" % [
		hud.get_player_health_bar().get_current(),
		level.get("_player_hits"),
		str(player.is_on_floor()),
	])
	get_tree().quit(0)
