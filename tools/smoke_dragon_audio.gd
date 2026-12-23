extends SceneTree

# Keep a disposable XDG_DATA_HOME like smoke_audio_mix.gd. This test changes
# independent slider settings and checks real mixer playback, including pause.
var failures: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _mix_ms(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame

func _run() -> void:
	var audio: Node = root.get_node("AudioManager")
	var settings: Node = root.get_node("SettingsStore")
	var song: AudioStreamPlayer = audio.dragon_song
	var music := AudioServer.get_bus_index("Music")
	var backing := AudioServer.get_bus_index(audio.BACKING_BUS)
	var effects := AudioServer.get_bus_index("SFX")
	_expect(AudioServer.get_bus_send(backing) == &"Music", "Backing tracks respect the music slider")
	_expect(song.stream is AudioStreamWAV and song.stream.loop_mode == 0 and is_equal_approx(song.stream.get_length(),6.0), "Single six second phrase")
	_expect(song.bus == &"Music" and song.playback_type == AudioServer.PLAYBACK_TYPE_STREAM and song.max_polyphony == 1, "One Web stream for the song")
	settings.set_music_linear(0.6)
	settings.set_sfx_linear(0.8)
	audio.play_game_bgm(1,true)
	var original_voice: AudioStreamPlayer = audio.adventure_music._current
	var original_playback := original_voice.get_stream_playback()
	_expect(original_voice.bus==audio.BACKING_BUS and audio.boss_audio_player.bus==audio.BACKING_BUS, "Submix is connected before the first trigger")
	_expect(song.stream.format==AudioStreamWAV.FORMAT_16_BITS, "Dragon cue is already 16-bit PCM")
	var count: int = audio.get_child_count()
	audio.start_dragon_song()
	var first_playback := song.get_stream_playback()
	audio.start_dragon_song()
	_expect(song.playing and first_playback == song.get_stream_playback(), "Duplicate triggers do not restart the theme")
	_expect(audio._duck_active and audio.boss_audio_player.bus == audio.BACKING_BUS, "Boss and both crossfading stems follow the same backing bus")
	for player in audio.adventure_music._players:
		_expect(player.bus == audio.BACKING_BUS, "Both adventure stems use the backing bus")
	await _mix_ms(210)
	_expect(AudioServer.get_bus_volume_db(backing) < -17.0, "Backing fades behind the theme")
	_expect(original_voice.playing and original_voice.get_stream_playback() == original_playback, "Ducking never restarts the adventure track")
	for i in 12:
		var side := "left_fist" if i%2 == 0 else "right_fist"
		audio.play_fist(side,true,i==11)
		var fist: AudioStreamPlayer = audio._fist_voices["finisher" if i==11 else side]
		_expect(fist.playing and fist.bus == &"SFX" and fist.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "Punch %d voice and routing" % i)
		_expect(fist.stream.mix_rate == 24000 and fist.stream.get_length()<0.3 and not fist.stream.stereo and fist.stream.loop_mode==0 and fist.max_polyphony==1, "Punch %d PCM budget" % i)
		await _mix_ms(90)
	_expect(count == audio.get_child_count() and audio._focus_until_msec == 0, "The full combo does not allocate voices or pump the mix")
	settings.set_music_linear(0)
	_expect(AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(effects) and song.playing, "The visual buff can run with muted music")
	settings.set_music_linear(0.6)
	settings.set_sfx_linear(0)
	_expect(not AudioServer.is_bus_mute(music) and AudioServer.is_bus_mute(effects), "Muted fists do not mute music")
	settings.set_sfx_linear(0.8)
	paused = true
	audio.pause_dragon_song(true)
	await _mix_ms(100)
	var position := song.get_playback_position()
	await _mix_ms(270)
	_expect(song.stream_paused and absf(position-song.get_playback_position())<0.07, "Pause freezes the exact phrase")
	paused = false
	audio.pause_dragon_song(false)
	await _mix_ms(165)
	_expect(song.playing and not song.stream_paused and song.get_playback_position()>position, "Resume continues from the held sample")
	_expect(AudioServer.get_bus_volume_db(backing)<-17, "The resumed theme ducks the backing again")
	audio.play_boss_bgm()
	_expect(audio.boss_audio_player.playing and song.playing and audio.boss_audio_player.bus==audio.BACKING_BUS, "Music changes do not restart the song")
	song.seek(5.91)
	await _mix_ms(650)
	_expect(not song.playing and not audio._duck_active and is_zero_approx(AudioServer.get_bus_volume_db(backing)), "Natural coda releases ducking")
	audio.start_dragon_song()
	await _mix_ms(155)
	audio.stop_dragon_song()
	await _mix_ms(430)
	_expect(not song.playing and not audio._duck_active and audio.boss_audio_player.bus==audio.BACKING_BUS and is_zero_approx(AudioServer.get_bus_volume_db(backing)), "Manual cancellation restores the boss mix without a live bus change")
	audio.start_dragon_song()
	await _mix_ms(140)
	audio.stop_dragon_song()
	audio.play_forge_bgm()
	_expect(audio.boss_audio_player.bus==&"Music" and audio.boss_audio_player.playing and AudioServer.get_bus_volume_db(backing)<-17.0, "Forge bypasses the previous fight's fading backing bus")
	var forge_voice: AudioStreamPlayback = audio.boss_audio_player.get_stream_playback()
	audio.play_forge_bgm()
	_expect(audio.boss_audio_player.get_stream_playback()==forge_voice, "Opening the forge twice keeps its current phrase")
	audio.play_game_bgm(2)
	_expect(not audio.boss_audio_player.playing and audio.boss_audio_player.bus==audio.BACKING_BUS and audio.adventure_music.active, "Stage restores the idle boss route after forging")
	audio.play_boss_bgm(2)
	_expect(audio.boss_audio_player.bus==audio.BACKING_BUS and audio.boss_audio_player.playing, "The next boss uses the fixed combat mix")
	audio.start_dragon_song()
	audio.play_fist("left_fist",false,false)
	audio.play_fist("right_fist",false,false)
	audio.play_menu_bgm()
	_expect(not song.playing and not audio._duck_active and audio.menu_audio_player.playing, "Home cleans up the phrase")
	for voice in audio._fist_voices.values():
		_expect(not voice.playing, "Home stops every punch voice")
	audio.stop_bgm()
	await _mix_ms(300)
	if failures.is_empty(): print("DRAGON AUDIO OK: %d checks for song, backing mix, 12 hits, pause, independent mute and cleanup" % checks)
	for item in failures: push_error(item)
	quit(0 if failures.is_empty() else 1)
