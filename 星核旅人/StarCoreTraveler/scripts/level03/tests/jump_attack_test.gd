extends Node

## Diagnostic: does a jump-height J still resolve on the L3 guard?
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/guard_jump_diag.tscn

const L3: String = "res://scenes/level_03.tscn"


func _ready() -> void:
	await get_tree().process_frame
	var level: Node = (load(L3) as PackedScene).instantiate()
	level.set("show_intro_cinematic", false)
	level.set("enable_start_menu", false)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await get_tree().process_frame
	await get_tree().process_frame
	var guard: Node = level.call("get_guard")
	var player: Node = level.call("get_player")
	guard.call("set_player_target", player)
	await get_tree().physics_frame
	var floor_y: float = float(guard.get("floor_y"))
	var facing: int = 1 if player.global_position.x < guard.global_position.x else -1
	var guard_positive: bool = bool(guard.call("is_positive"))
	player.call("set_polarity_state", not guard_positive)
	var base_x: float = float(guard.global_position.x) - float(facing) * 18.0

	var result: Dictionary = _try(guard, player, base_x, floor_y - 60.0, facing, "jump+60", 101)
	var code: String = String(result.get("code", "?"))
	var passed: bool = code != "MISS_RANGE" and code != "INACTIVE"
	print("JUMP_ATTACK_TEST passed=%s code=%s" % [str(passed), code])
	get_tree().quit(0 if passed else 1)


func _try(guard: Node, player: Node, x: float, y: float, facing: int, label: String, swing: int) -> Dictionary:
	player.global_position = Vector2(x, y)
	player.velocity = Vector2.ZERO
	var result: Dictionary = guard.call(
		"receive_player_hit", player, facing, bool(player.call("is_positive")), swing
	)
	print("CASE %s y=%.1f code=%s" % [label, y, String(result.get("code", "?"))])
	return result
