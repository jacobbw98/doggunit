extends SceneTree

var failures: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _init() -> void:
	var soundscape := FileAccess.get_file_as_string("res://scripts/game/soundscape.gd")
	_check(soundscape.contains("\"hurt\": _thud()"), "soundscape must register a hurt cue")
	_check(soundscape.contains("func _thud()"), "soundscape must define _thud()")
	var player := FileAccess.get_file_as_string("res://scripts/player/player_controller.gd")
	_check(player.contains('sound.cue("hurt")'), "take_damage must play the hurt cue")
	_check(not player.contains("sound.impact(1)"), "take_damage must not reuse the enemy-hit crunch")
	if failures.is_empty():
		print("hurt_cue_regression: OK")
	else:
		for failure in failures:
			printerr("hurt_cue_regression: FAIL: " + failure)
		quit(1)
	quit(0)
