extends SceneTree

var failures: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _init() -> void:
	var soundscape := FileAccess.get_file_as_string("res://scripts/game/soundscape.gd")
	# The danger heartbeat: a looping low cue, started from _process.
	_check(soundscape.contains("func _heartbeat()"), "soundscape must define _heartbeat()")
	_check(soundscape.contains("clip.loop_mode = AudioStreamWAV.LOOP_FORWARD"), "heartbeat must loop")
	_check(soundscape.contains("danger_loop = _heartbeat()"), "soundscape must build the danger loop")
	_check(soundscape.contains("danger_player.stream = danger_loop"), "danger player must play the heartbeat loop")
	_check(soundscape.contains("float(player.current_health)/float(player.max_health) < .4"), "heartbeat must start below 40% health")
	_check(soundscape.contains("if low and not danger_player.playing:"), "_process must start the heartbeat when low")
	_check(soundscape.contains("danger_player.play()"), "_process must play the heartbeat when low")
	_check(soundscape.contains("func stop_danger()"), "soundscape must define stop_danger()")
	# The recover breath: played with the clear chime when combat ends.
	_check(soundscape.contains("\"recover\": _breath()"), "soundscape must register a recover cue")
	_check(soundscape.contains("func _breath()"), "soundscape must define _breath()")
	_check(soundscape.contains("func _on_combat_cleared()"), "soundscape must define _on_combat_cleared()")
	_check(soundscape.contains("run.combat_cleared.connect(_on_combat_cleared)"), "combat_cleared must route through _on_combat_cleared")
	_check(not soundscape.contains("run.combat_cleared.connect(cue.bind(\"clear\"))"), "combat_cleared must not bypass _on_combat_cleared with a bare clear cue")
	_check(soundscape.contains("stop_danger()"), "_on_combat_cleared must stop the heartbeat")
	_check(soundscape.contains("cue(\"clear\")"), "_on_combat_cleared must play the clear chime")
	_check(soundscape.contains("cue(\"recover\")"), "_on_combat_cleared must play the recover breath")
	if failures.is_empty():
		print("danger_recover_regression: OK")
	else:
		for failure in failures:
			printerr("danger_recover_regression: FAIL: " + failure)
		quit(1)
	quit(0)
