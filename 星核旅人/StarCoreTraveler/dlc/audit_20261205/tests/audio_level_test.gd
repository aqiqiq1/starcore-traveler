extends Node

## Focused check for the 2026-12-05 DLC SFX level rollback:
## every rift / loom local event player is 6 dB below the old table, while the
## boss theme stays at -6 dB.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://dlc/audit_20261205/tests/audio_level_test.tscn

const RIFT_AUDIO = preload("res://dlc/rift_workshop/rift_audio.gd")
const LOOM_AUDIO = preload("res://dlc/star_loom/loom_audio.gd")

var _checks: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run()
	print("DLC_AUDIO_LEVEL_TEST checks=%d failures=%d" % [_checks, _failures.size()])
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


func _player_volume(owner: Node, player_name: String) -> float:
	var player: AudioStreamPlayer = owner.get_node_or_null(player_name) as AudioStreamPlayer
	return player.volume_db if player != null else 999.0


func _check_table(owner: Node, tag: String, expected: Dictionary) -> void:
	for player_name: String in expected.keys():
		var want: float = float(expected[player_name])
		var got: float = _player_volume(owner, player_name)
		_check(is_equal_approx(got, want),
			"%s %s is %.1f dB" % [tag, player_name, want],
			"%.1f" % got)


func _run() -> void:
	var rift: Node = RIFT_AUDIO.new()
	add_child(rift)
	await get_tree().process_frame
	_check_table(rift, "rift", {
		"Inversion": -6.0,
		"Bridge": -8.0,
		"Complete": -6.0,
		"Slam": -10.0,
		"Deny": -12.0,
		"Defeat": -8.0,
		"Music": -6.0,
	})
	rift.call("play_bridge", false)
	_check(is_equal_approx(_player_volume(rift, "Bridge"), -10.0),
		"rift bridge dissolve is -10 dB", "%.1f" % _player_volume(rift, "Bridge"))
	rift.call("play_bridge", true)
	_check(is_equal_approx(_player_volume(rift, "Bridge"), -8.0),
		"rift bridge form is -8 dB", "%.1f" % _player_volume(rift, "Bridge"))
	if rift.has_method("shutdown"):
		rift.call("shutdown")
	rift.call("stop_all")
	rift.queue_free()
	await _wait_process(10)

	var loom: Node = LOOM_AUDIO.new()
	add_child(loom)
	await get_tree().process_frame
	_check_table(loom, "loom", {
		"NodeHit": -6.0,
		"Bullet": -14.0,
		"NodeBreak": -6.0,
		"CoreHit": -6.0,
		"CoreExposed": -6.0,
		"Deny": -9.0,
		"Telegraph": -8.0,
		"Sweep": -6.0,
		"Summon": -6.0,
		"Fire": -6.0,
		"Gear": -6.0,
		"Stage": -6.0,
		"Complete": -6.0,
		"Music": -6.0,
	})
	if loom.has_method("shutdown"):
		loom.call("shutdown")
	loom.call("stop_all")
	loom.queue_free()
	await _wait_process(10)
	if is_instance_valid(DemoAudio):
		DemoAudio.release_streams()
