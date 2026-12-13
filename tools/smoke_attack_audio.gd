extends SceneTree

var checks := 0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func check(ok: bool, event: String) -> void:
	checks += 1
	if not ok: failures.append(event)

func check_scores(a: Node) -> void:
	a.play_menu_bgm()
	check(a.menu_audio_player.playing and a.menu_audio_player.stream.loop, "looping menu")
	a.play_game_bgm(1,true)
	check(a.adventure_music.track_index == 0, "the opening uses the field theme on the first run")
	var seen := {}
	for track in a.adventure_music.TRACKS: seen[track.stream] = true
	for stage in range(1,7):
		a.play_boss_bgm(stage)
		var song: AudioStreamOggVorbis = a.boss_audio_player.stream
		check(song.loop and song.get_length() >= 30 and song.get_length() <= 36.01, "guardian loop %d" % stage)
		check(not seen.has(song) and a.boss_audio_player.playing, "exclusive boss song %d" % stage)
		seen[song] = true
	a.play_forge_bgm()
	check(a.boss_audio_player.stream == a.FORGE_MUSIC and a.FORGE_MUSIC.loop, "forge loop takes over")
	check(a.FORGE_MUSIC != a.menu_audio_player.stream, "dedicated menu and forge scores")
	a.play_victory()
	check(not a.victory_audio_player.stream.loop and a.victory_audio_player.playing, "one-shot victory")
	a.play_game_over()
	check(not a.game_over_audio_player.stream.loop and a.game_over_audio_player.playing and not a.victory_audio_player.playing, "one-shot defeat")
	a.stop_bgm()
	check(not a.game_over_audio_player.playing, "no lingering result cue")

func check_pool(a: Node) -> void:
	var sound: Node = a.attacks
	var size := sound.get_child_count()
	for player in sound.get_children():
		check(player.bus == &"SFX" and player.max_polyphony == 1 and player.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "bounded Web stream")
	seed(87654)
	var expected := randi()
	seed(87654)
	for key in sound.CASTS:
		sound.reset()
		sound.cast(key)
		var first: AudioStreamPlayer = sound._voices[0]
		check(first.playing and first.stream == sound.CASTS[key], "cast "+key)
		var playback := first.get_stream_playback()
		for n in 60: sound.cast(key)
		check(playback == first.get_stream_playback() and not sound._voices[1].playing, "repeated "+key+" leaves one tail")
	sound.reset()
	for id in sound.CASTS: sound.cast(id)
	for player in sound._voices: check(player.playing, "cast voice occupied")
	sound.hostile()
	check(sound._hostile.playing and not a._juice_players.dash.playing, "hostile swipe never triggers a player dash")
	for stage in range(1,7):
		sound.reset()
		sound.warn(stage)
		check(sound._lock.playing and not sound._release.playing, "boss tell precedes the strike")
		sound.release(stage)
		check(sound._release.playing and sound._release.stream == sound.BOSS_HITS[stage-1], "matching release")
	check(sound.get_child_count() == size and size == 6, "no per-enemy players")
	check(expected == randi(), "cues do not consume gameplay randomness")
	a.play_menu_bgm()
	for voice in sound.get_children(): check(not voice.playing,"menu clears combat channels")

func run() -> void:
	var a: Node = root.get_node("AudioManager")
	check_scores(a)
	check_pool(a)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await main._launch_run(&"")
	var g: Node = main.game
	var p: Node = g.player
	var mob: Node = load("res://scenes/enemy_shell.tscn").instantiate()
	mob.set_player_ref(p)
	mob.set_enemy_data(load("res://resource/Enemy_1.tres"))
	mob.add_to_group("EnemyGroup")
	g.add_child(mob)
	mob.set_physics_process(false)
	mob.global_position = p.global_position+Vector2(42,0)
	mob.health = 10000
	a._stop_combat_cues()
	mob.apply_hit({"damage":4,"from_status":true})
	mob.apply_hit({"damage":0})
	mob.apply_hit({"damage":10,"impact_sound":&"silent"})
	check(not a.enemy_hurt_audio_player.playing and a._last_enemy_hurt_msec == -1000, "ticks, blocked hits and punches leave direct channel free")
	for material in a.attacks.IMPACTS:
		a._last_enemy_hurt_msec = -1000
		mob.apply_hit({"damage":10,"impact_sound":material})
		check(a.enemy_hurt_audio_player.stream == a.attacks.IMPACTS[material] and a.enemy_hurt_audio_player.playing, "direct impact "+str(material))
	p.shield = 12.0
	p.hurt_lock = 0
	p.receive_attack(10,mob)
	check(a.hurt_audio_player.stream == a.attacks.GUARD, "shield contact")
	p.hurt_lock = 0
	p.receive_attack(10,mob)
	check(a.hurt_audio_player.stream == a.attacks.HURT, "partial soak reports health loss")
	for key in ["silver_knife","cross_blade","holy_water","rune_bolt","pulse_aura","ice_wave"]:
		a.attacks.reset()
		g._on_upgrade_selected(key)
		var ctl: Node = g.ice_wave if key == "ice_wave" else (g.arcane_weapons if key in g.arcane_weapons.IDS else g.relic_weapons)
		var cast: bool = ctl.cast() if key == "ice_wave" else ctl.cast(key)
		check(cast and a.attacks._voices[0].playing and a.attacks._voices[0].stream == a.attacks.CASTS[key], "actual cast "+key)
	g.variety.clear_combat_effects()
	check(a.attacks._stamp.is_empty(), "stage clear releases the channels")
	main.show_main_menu()
	paused = false
	a.stop_bgm()
	var end := Time.get_ticks_msec() + 460
	while Time.get_ticks_msec() < end: await process_frame
	for msg in failures: push_error(msg)
	if failures.is_empty(): print("ATTACK AUDIO OK: %d checks for score routing, enemy releases, casts, hits, shields and cleanup" % checks)
	quit(0 if failures.is_empty() else 1)
