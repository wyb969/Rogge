extends SceneTree

var checks := 0
var failures: Array[String] = []
var g: Node

func _init() -> void:
	call_deferred("_run")

func expect(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures.append(text)

func _voice(field: Node, kind: String) -> void:
	var voice: AudioStreamPlayer = field._audio
	expect(voice.get_parent() == field and voice.max_polyphony == 1, kind + " uses one reusable voice")
	expect(voice.bus == &"SFX" and voice.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, kind + " uses SFX on Web")
	for suffix in ["", "_player"]:
		var path: String = "res://assest/sounds/terrain_" + kind + suffix + ".wav"
		var cue: AudioStreamWAV = load(path)
		expect(not cue.stereo and cue.mix_rate == 24000 and cue.loop_mode == 0, "compact mono one-shot " + path)
		expect(cue.get_length() > .1 and cue.get_length() < .4, "short cue " + path)

func _playing(field: Node, kind: String, count: int) -> void:
	var voice: Node = field._audio
	expect(voice.playing and voice.events == count, "audible event count for " + kind)
	expect(voice.stream.resource_path.ends_with("terrain_" + kind + ".wav"), "correct cue for " + kind)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await main._launch_run(&"minefield")
	g = main.game
	var w: Node = g.weather
	var p: Node = g.player
	var mine: Node = w.minefield
	var grid: Node = w.electric_grid
	var spikes: Node = w.spikes
	g.spawner.timer.stop()
	g.spawner.get_node("Elite").stop()
	g.spawner.set_process(false)
	p.set_physics_process(false)
	w.set_process(false)
	for field in [mine, grid, spikes]:
		field.set_physics_process(false)
		field.stop()
	_voice(mine, "mine")
	_voice(grid, "electric")
	_voice(spikes, "spikes")
	# Use real contacts and a group of actors with a shared foot position.
	var actors: Array[Node2D] = []
	for i in 8:
		var actor = load("res://scenes/enemy_shell.tscn").instantiate()
		actor.set_enemy_data(load("res://resource/Enemy_1.tres"))
		actor.set_player_ref(p)
		actor.add_to_group("EnemyGroup")
		g.add_child(actor)
		actor.set_physics_process(false)
		actor.health = 10000
		actors.append(actor)

	w.set_hazard(w.Hazard.MINES)
	mine._physics_process(.01)
	mine._trigger(4)
	expect(not mine._audio.playing, "unarmed mine stays quiet")
	mine._clock = 1.2
	mine._trigger(4)
	mine._trigger(7)
	_playing(mine, "mine_fuse", 1)
	expect(mine._audio.stream.get_length() < mine.FUSE, "arming double click fits before detonation")
	var center: Vector2 = mine.mines[4].at
	p.global_position = center - mine.FOOT
	p.dashing = true
	for actor in actors: actor.global_position = center + Vector2.RIGHT*420
	var indices: Array[int] = [4, 7]
	mine._clock += mine.FUSE
	mine._snapshot()
	mine._blast_batch(indices)
	_playing(mine, "mine_empty", 2)
	for actor in actors: actor.global_position = center - mine.FOOT
	mine._clock += 1
	mine._snapshot()
	mine._blast_batch(indices)
	_playing(mine, "mine", 3)
	expect(mine.hits == actors.size() and mine._audio.pitch_scale < 1, "crowd adds weight without stacking voices")
	p.dashing = false
	p.hurt_lock = 0
	mine._blast_batch(indices)
	mine._trigger(1)
	_playing(mine, "mine_player", 4)

	w.set_hazard(w.Hazard.ELECTRIC)
	expect(not mine._audio.playing, "switch stops mine audio")
	# Do not rely on the mine layout being outside the test grid on every viewport.
	for actor in actors: actor.global_position = Vector2(400, 0)
	p.global_position = Vector2.ZERO
	grid._physics_process(.01)
	grid.zones.assign([grid.make_zone(Rect2(-30,-30,60,60),false)])
	grid._clock = 1.25
	grid._cycle = 1
	grid._scan_enemies()
	expect(not grid._audio.playing, "empty pulse stays silent")
	for actor in actors: actor.global_position = -grid.FOOT
	grid._scan_enemies()
	grid._scan_enemies()
	_playing(grid, "electric", 1)
	p.global_position = -grid.FOOT
	p.hurt_lock = 0
	grid._touch_player()
	grid._scan_enemies()
	_playing(grid, "electric_player", 2)

	w.set_hazard(w.Hazard.SPIKES)
	expect(not grid._audio.playing, "switch stops shock audio")
	spikes._seed = 969
	spikes._physics_process(.01)
	var at: Vector2 = spikes.point_for(spikes._cells.keys()[0])
	for actor in actors: actor.global_position = at - spikes.FOOT_OFFSET
	spikes._scan_enemies()
	expect(not spikes._audio.playing, "spike warning is not a hit")
	spikes._clock = 1
	spikes._scan_enemies()
	spikes._scan_enemies()
	_playing(spikes, "spikes", 1)
	p.global_position = at - spikes.FOOT_OFFSET
	p.hurt_lock = 0
	p.arsenal_shield_active = true
	spikes._touch_player()
	_playing(spikes, "spikes", 1)
	p.arsenal_shield_active = false
	spikes._touch_player()
	_playing(spikes, "spikes_player", 2)
	var first: AudioStreamPlayback = spikes._audio.get_stream_playback()
	for i in 500: spikes._audio.impact(1.01, false, 100)
	expect(spikes._audio.get_stream_playback() == first and spikes._audio.events == 2, "crowd cannot interrupt a player hit")
	spikes._clock += 1.1
	spikes._scan_enemies()
	_playing(spikes, "spikes", 3)
	var settings: Node = root.get_node("SettingsStore")
	var gain: float = settings.sfx_linear
	settings.sfx_linear = 0
	settings.apply_mix()
	expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(spikes._audio.bus)), "SFX slider mutes terrain")
	settings.sfx_linear = gain
	settings.apply_mix()
	g.end_game()
	for field in [mine, grid, spikes]: expect(not field._audio.playing, "end clears terrain sounds")
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	first = null
	# The dummy mixer retires one-shots on wall time, not simulated game ticks.
	var deadline := Time.get_ticks_msec() + 480
	while Time.get_ticks_msec() < deadline: await process_frame
	if failures.is_empty(): print("TERRAIN AUDIO OK: ", checks, " checks for hit, miss, player priority, crowd, mixer and cleanup")
	for issue in failures: push_error(issue)
	quit(0 if failures.is_empty() else 1)
