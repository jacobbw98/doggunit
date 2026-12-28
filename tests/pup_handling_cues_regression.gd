extends SceneTree

const COMBAT_CUES = preload("res://scripts/game/combat_cues.gd")
const GUN_SCRIPT = preload("res://scripts/weapons/gun.gd")
const WEAPON_MANAGER_SCRIPT = preload("res://scripts/player/weapon_manager.gd")
const GUN_STATS_SCRIPT = preload("res://scripts/weapons/gun_stats.gd")

class MockSoundscape extends Node:
	var played: Array[String] = []
	func cue(id: String) -> void:
		played.append(id)

var failures: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify procedural synthesis, determinism, levels, and clean edges.
	var built_a: Dictionary = COMBAT_CUES.build_all()
	var built_b: Dictionary = COMBAT_CUES.build_all()
	var expected_ids := ["empty", "reload_start", "reload_finish", "swap_pup"]
	for id in expected_ids:
		_check(built_a.has(id), "combat_cues must define '%s'" % id)
		if not built_a.has(id):
			continue
		var clip_a: AudioStreamWAV = built_a[id]
		var clip_b: AudioStreamWAV = built_b[id]
		_check(clip_a != null, "'%s' must return an AudioStreamWAV" % id)
		_check(clip_a.format == AudioStreamWAV.FORMAT_16_BITS, "'%s' must be 16-bit" % id)
		_check(clip_a.mix_rate == 22050, "'%s' must be 22050 Hz" % id)
		_check(clip_a.data.size() > 4000, "'%s' must be non-trivial in length" % id)
		_check(clip_a.data == clip_b.data, "'%s' must be deterministic across calls" % id)
		var peak := 0
		var frames := clip_a.data.size() / 2
		for i in frames:
			var s := absi(clip_a.data.decode_s16(i * 2))
			if s > peak:
				peak = s
		_check(peak >= 1200 and peak <= 16000, "'%s' peak %d should stay audible and unclipped" % [id, peak])
		var first_sample := absi(clip_a.data.decode_s16(0))
		var last_sample := absi(clip_a.data.decode_s16((frames - 1) * 2))
		_check(first_sample <= 16 and last_sample <= 16, "'%s' edges (%d, %d) should fade cleanly to silence" % [id, first_sample, last_sample])

	# 2. Verify soundscape.gd registers COMBAT_CUES.
	var soundscape_src := FileAccess.get_file_as_string("res://scripts/game/soundscape.gd")
	_check(soundscape_src.contains("combat_cues.gd"), "soundscape.gd must preload combat_cues.gd")
	_check(soundscape_src.contains("COMBAT_CUES.build_all()"), "soundscape.gd must merge COMBAT_CUES.build_all()")

	# 3. Verify live cue triggers through Gun and WeaponManager without leaks.
	var host := Node3D.new()
	root.add_child(host)
	var mock := MockSoundscape.new()
	mock.add_to_group("soundscape")
	host.add_child(mock)

	var wm: WeaponManager = WEAPON_MANAGER_SCRIPT.new()
	host.add_child(wm)

	var gun_a: Gun = GUN_SCRIPT.new()
	var stats_a: GunStats = GUN_STATS_SCRIPT.new()
	stats_a.gun_name = "Test Pup A"
	stats_a.max_ammo = 4
	stats_a.reload_seconds = 0.2
	gun_a.stats = stats_a

	var gun_b: Gun = GUN_SCRIPT.new()
	var stats_b: GunStats = GUN_STATS_SCRIPT.new()
	stats_b.gun_name = "Test Pup B"
	stats_b.max_ammo = 4
	stats_b.reload_seconds = 0.2
	gun_b.stats = stats_b

	wm.pickup_gun(gun_a)
	_check(mock.played.is_empty(), "initial auto-equip must not play swap_pup (got %s)" % [mock.played])

	wm.pickup_gun(gun_b)
	wm.switch_to_weapon(0)
	_check(mock.played.is_empty(), "re-selecting active slot must not play swap_pup (got %s)" % [mock.played])

	wm.switch_to_weapon(1)
	_check(mock.played == ["swap_pup"], "switching to a different pup must play swap_pup (got %s)" % [mock.played])

	mock.played.clear()
	gun_b.current_ammo = 0
	gun_b.can_fire = true
	gun_b.is_reloading = false
	gun_b.fire(Vector3.ZERO, Vector3.FORWARD)
	_check(mock.played == ["empty", "reload_start"], "dry fire at 0 ammo must play empty then reload_start (got %s)" % [mock.played])

	mock.played.clear()
	gun_b.reload_remaining = 0.0
	gun_b._reload_delay = 0.0
	gun_b._finish_reload()
	_check(mock.played == ["reload_finish"], "finishing reload must play reload_finish (got %s)" % [mock.played])

	mock.played.clear()
	gun_b.refill_magazine()
	_check(mock.played.is_empty(), "floor refill_magazine must remain silent (got %s)" % [mock.played])

	host.free()

	if failures.is_empty():
		print("pup_handling_cues_regression: OK")
		quit(0)
	else:
		for failure in failures:
			printerr("pup_handling_cues_regression: FAIL: " + failure)
		quit(1)
