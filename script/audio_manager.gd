extends Node

@onready var healing_pickup_audio_player: AudioStreamPlayer = $HealingPickupAudioPlayer
@onready var pick_coin_audio_player: AudioStreamPlayer = $PickCoinAudioPlayer
@onready var upgrade_audio_player: AudioStreamPlayer = $UpgradeAudioPlayer
@onready var hurt_audio_player: AudioStreamPlayer = $HurtAudioPlayer
@onready var shoot_audio_player: AudioStreamPlayer = $ShootAudioPlayer
@onready var boss_audio_player: AudioStreamPlayer = $BossAudioPlayer
@onready var game_audio_player: AudioStreamPlayer = $GameAudioPlayer
@onready var menu_audio_player: AudioStreamPlayer = $MenuAudioPlayer
@onready var enemy_hurt_audio_player: AudioStreamPlayer = $EnemyHurtAudioPlayer
@onready var victory_audio_player: AudioStreamPlayer = $VictoryAudioPlayer
@onready var game_over_audio_player: AudioStreamPlayer = $GameOverAudioPlayer
@onready var boss_warning_audio_player: AudioStreamPlayer = $BossWarningAudioPlayer
@onready var boss_alarm_audio_player: AudioStreamPlayer = $BossAlarmAudioPlayer
@onready var drone_spawn_audio_player: AudioStreamPlayer = $DroneSpawnAudioPlayer
@onready var drone_attack_audio_player: AudioStreamPlayer = $DroneAttackAudioPlayer
@onready var drone_despawn_audio_player: AudioStreamPlayer = $DroneDespawnAudioPlayer

enum BgmKind{NONE, MENU, GAME, BOSS, FORGE}
signal game_track_changed(title: String)
signal pickup_tone_played(pitch: float)
const ADVENTURE_MUSIC: = preload("res://script/adventure_music.gd")
var adventure_music: Node
const WEATHER_AUDIO: = preload("res://script/weather_audio.gd")
var weather_audio: Node

const BOSS_THEMES := [
	preload("res://assest/music/duels/lizard.ogg"),
	preload("res://assest/music/duels/knight.ogg"),
	preload("res://assest/music/duels/tide.ogg"),
	preload("res://assest/music/duels/thunder.ogg"),
	preload("res://assest/music/duels/gale.ogg"),
	preload("res://assest/music/duels/aegis.ogg"),
]
const FORGE_MUSIC := preload("res://assest/music/hearth/forge.ogg")

var _desired_bgm: BgmKind = BgmKind.NONE
var _web_audio_unlocked: bool = false
var _last_enemy_hurt_msec: = -10000
var _sfx_rng: = RandomNumberGenerator.new()
var _pickup_stamp: = -1000
var _pickup_note: = 0
var _pickup_beat := 0
var _last_drone_msec := -1000
var _last_heal_msec := -1000
var _impact_chain := 0
const COIN := preload("res://assest/sounds/pulse/coin.wav")
const COIN_SOFT := preload("res://assest/sounds/pulse/coin_soft.wav")
const PICKUP_SCALE: = [0, 2, 4, 7, 9, 12]
var _juice_players: = {}
var _juice_stamps: = {}
var _beast_players: Array[AudioStreamPlayer] = []
var _beast_stamps: Array[int] = [-1000, -1000, -1000, -1000]
var beast_cues_played: Array[int] = [0, 0, 0, 0]
var _last_shot_msec: = -1000
const GUN_CUES: = [preload("res://assest/sounds/juice_shot_0.wav"), preload("res://assest/sounds/juice_shot_1.wav"), preload("res://assest/sounds/juice_shot_2.wav")]
const GUN_MIN_GAP: = 94
const GUN_PITCH: = [1.0, 1.025, 0.98, 1.01, 0.97, 1.015]
var gun_cues_played: = 0
var _gun_variant: = 0
var _gun_chain: = 0
var _focus_until_msec: = 0
var _music_duck: = 1.0
var _mix_tick: = 0
var _applied_music_gain: = -1.0
var _applied_mix_generation: = -1
var mix_writes: = 0
const DRAGON_THEME := preload("res://assest/sounds/dragon/eighteen_palms.wav")
const FIST_CUES := {
	"left_fist": preload("res://assest/sounds/dragon/left_fist.wav"),
	"right_fist": preload("res://assest/sounds/dragon/right_fist.wav"),
	"finisher": preload("res://assest/sounds/dragon/finisher.wav")
}
var attacks := preload("res://script/combat_audio.gd").new()
const BACKING_BUS := &"DragonBacking"
var dragon_song := AudioStreamPlayer.new()
var _duck_active := false
var _backing_gain := 1.0
var _fist_voices := {}
var _jab_index := 0

const PAIR_GAINS := {"prism": -13.0, "storm": -7.0, "miasma": -10.0}
const JUICE_SOUNDS := {
	"prism": preload("res://assest/sounds/pulse/prism.wav"),
	"storm": preload("res://assest/sounds/pulse/storm.wav"),
	"miasma": preload("res://assest/sounds/pulse/miasma.wav"),
	"dash": preload("res://assest/sounds/pulse/dash.wav"),
	"kill": preload("res://assest/sounds/pulse/pop.wav"),
	"elite": preload("res://assest/sounds/pulse/pop.wav"),
	"ready": preload("res://assest/sounds/juice_ready.wav"),
}
const BEAST_SOUNDS: = [preload("res://assest/sounds/beast_power_tide.wav"), preload("res://assest/sounds/beast_power_thunder.wav"), preload("res://assest/sounds/beast_power_gale.wav"), preload("res://assest/sounds/beast_power_aegis.wav")]

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_rng.randomize()
	_mix_tick = Time.get_ticks_msec()
	for bus_name in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) >= 0: continue
		var bus: = AudioServer.get_bus_count()
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, bus_name)
		AudioServer.set_bus_send(bus, "Master")
	var music_players: = [game_audio_player, boss_audio_player, menu_audio_player, victory_audio_player, game_over_audio_player]
	for child in get_children():
		if not child is AudioStreamPlayer: continue
		child.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		child.bus = "Music" if child in music_players else "SFX"
	# Scores are rendered at -17 LUFS. Keep room for combat and give the
	# hammer its own pocket without changing the player's saved mix.
	menu_audio_player.volume_db = -3.5
	victory_audio_player.volume_db = -3.0
	game_over_audio_player.volume_db = -4.0
	# Catch coincident peaks from skills, rewards and music without boosting the bed.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	shoot_audio_player.stream = GUN_CUES[0]
	shoot_audio_player.max_polyphony = 1
	for key in JUICE_SOUNDS:
		var player: = AudioStreamPlayer.new()
		player.stream = JUICE_SOUNDS[key]
		player.volume_db = PAIR_GAINS[key] if PAIR_GAINS.has(key) else {"kill": -10.0, "elite": -5.0, "dash": -4.0, "ready": -8.0}[key]
		player.max_polyphony = 1
		configure_sfx(player)
		add_child(player)
		_juice_players[key] = player
	for sound in BEAST_SOUNDS:
		var player: = AudioStreamPlayer.new()
		player.stream = sound
		player.volume_db = -7
		player.max_polyphony = 1
		configure_sfx(player)
		add_child(player)
		_beast_players.append(player)

	# Fixed submix. Moving a live stream to another bus at every song
	# boundary also touches the cross-fade voices in the Web mixer.
	if AudioServer.get_bus_index(BACKING_BUS) < 0:
		var bus := AudioServer.get_bus_count()
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, BACKING_BUS)
		AudioServer.set_bus_send(bus, &"Music")
	game_audio_player.bus = BACKING_BUS
	boss_audio_player.bus = BACKING_BUS
	dragon_song.name = "EighteenPalms"
	dragon_song.bus = &"Music"
	dragon_song.stream = DRAGON_THEME
	dragon_song.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	dragon_song.volume_db = -6.5
	dragon_song.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dragon_song)
	for key in FIST_CUES:
		var voice := AudioStreamPlayer.new()
		voice.stream = FIST_CUES[key]
		voice.max_polyphony = 1
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		configure_sfx(voice)
		add_child(voice)
		_fist_voices[key] = voice

	attacks.name = "CombatAudio"
	add_child(attacks)
	SettingsStore.apply_audio()
	SettingsStore.apply_mix()
	adventure_music = ADVENTURE_MUSIC.new()
	adventure_music.name = "AdventureMusic"
	adventure_music.configure(game_audio_player)
	add_child(adventure_music)
	adventure_music.track_changed.connect( func(_index: int, title: String): game_track_changed.emit(title))
	weather_audio = WEATHER_AUDIO.new()
	weather_audio.name = "WeatherAudio"
	add_child(weather_audio)

	set_process_input(OS.has_feature("web"))

func configure_sfx(player: AudioStreamPlayer) -> void :


	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.bus = "SFX"

func focus_sfx(seconds: float = 0.2) -> void :
	if SettingsStore.sfx_linear <= 0.001: return
	_focus_until_msec = maxi(_focus_until_msec, Time.get_ticks_msec() + int(seconds * 1000))

func _process(_delta: float) -> void :
	if _duck_active: _mix_dragon_backing(_delta)
	var now: = Time.get_ticks_msec()
	var dt: = clampf(float(now - _mix_tick) / 1000.0, 0, 0.1)
	_mix_tick = now
	if SettingsStore.sfx_linear <= 0.001: _focus_until_msec = 0
	var target: = 0.55 if now < _focus_until_msec else 1.0
	_music_duck = lerpf(_music_duck, target, 1 - exp( - dt * (35 if target < _music_duck else 5)))
	if absf(_music_duck - target) < 0.001: _music_duck = target
	var gain: float = SettingsStore.music_linear * _music_duck
	if absf(gain - _applied_music_gain) > 0.0001 or _applied_mix_generation != SettingsStore.mix_generation:
		var bus: = AudioServer.get_bus_index("Music")
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, gain)))
			mix_writes += 1
		_applied_music_gain = gain
		_applied_mix_generation = SettingsStore.mix_generation

func _input(event: InputEvent) -> void :
	if _web_audio_unlocked:
		return
	if event is InputEventMouseButton and event.pressed:
		unlock_web_audio()
	elif event is InputEventScreenTouch and event.pressed:
		unlock_web_audio()
	elif event is InputEventKey and event.pressed:
		unlock_web_audio()

func unlock_web_audio() -> void :
	weather_audio.unlock()
	if _web_audio_unlocked:
		_resume_desired_bgm(false)
		return
	_web_audio_unlocked = true
	_resume_browser_audio_context()
	_resume_desired_bgm(true)

func play_shoot() -> void :
	var now: = Time.get_ticks_msec()
	var gap: = now - _last_shot_msec
	if gap < GUN_MIN_GAP: return
	_gun_chain = mini(_gun_chain + 1, 8) if gap < 220 else 0
	_last_shot_msec = now
	_ensure_web_ready()
	shoot_audio_player.stream = GUN_CUES[_gun_variant % GUN_CUES.size()]
	shoot_audio_player.pitch_scale = GUN_PITCH[_gun_variant % GUN_PITCH.size()]
	var pickup_focus: = now - _pickup_stamp < 180 and _pickup_note >= 2
	shoot_audio_player.volume_db = -13.0 - float(_gun_chain) * 0.5 - (3.0 if pickup_focus else 0.0)
	shoot_audio_player.play()
	_gun_variant = (_gun_variant + 1) % 6
	gun_cues_played += 1

func stop_gun_audio() -> void :
	shoot_audio_player.stop()
	_last_shot_msec = -1000
	_gun_chain = 0
	_gun_variant = 0

func play_hit(blocked := false) -> void :
	focus_sfx(0.12 if blocked else 0.3)
	hurt_audio_player.stream = attacks.GUARD if blocked else attacks.HURT
	hurt_audio_player.volume_db = -6.0 if blocked else -2.0
	_ensure_web_ready()
	hurt_audio_player.pitch_scale = _sfx_rng.randf_range(0.96, 1.04)
	hurt_audio_player.play()

func play_pickup() -> void :
	var now: = Time.get_ticks_msec()
	if now - _pickup_stamp < 65: return
	_pickup_note = 0 if now - _pickup_stamp > 450 else mini(_pickup_note + 1, 5)
	# Once the melody reaches the octave, articulate every fourth note.
	# Keep the real pitch in sync with the XP glow, even on the quieter beats.
	_pickup_beat = (_pickup_beat + 1) % 4 if _pickup_note == 5 else 3
	var soft := _pickup_note == 5 and _pickup_beat != 0
	_pickup_stamp = now
	_ensure_web_ready()
	var cue := COIN_SOFT if soft else COIN
	if pick_coin_audio_player.stream != cue: pick_coin_audio_player.stream = cue
	pick_coin_audio_player.pitch_scale = pow(2.0, float(PICKUP_SCALE[_pickup_note]) / 12.0)
	pick_coin_audio_player.volume_db = -12.0 if soft else -8.0
	pick_coin_audio_player.play()
	pickup_tone_played.emit(pick_coin_audio_player.pitch_scale)

func reset_pickup_combo() -> void :
	_pickup_stamp = -1000
	_pickup_note = 0
	_pickup_beat = 0
	pick_coin_audio_player.stop()
	pick_coin_audio_player.stream = COIN
	pick_coin_audio_player.pitch_scale = 1

func play_juice(kind: String) -> void :
	if not _juice_players.has(kind): return
	var now: = Time.get_ticks_msec()
	var gap := now - int(_juice_stamps.get(kind, -1000))
	var gap_min := 140 if kind in ["kill","elite"] else 100
	if PAIR_GAINS.has(kind): gap_min = 320
	if gap < gap_min: return
	_juice_stamps[kind] = now
	if kind not in ["ready","kill"] and not PAIR_GAINS.has(kind): focus_sfx()
	_ensure_web_ready()
	var player: AudioStreamPlayer = _juice_players[kind]
	player.pitch_scale = _sfx_rng.randf_range(0.97, 1.03)
	if kind == "kill":
		player.volume_db = -13.0 if gap < 315 or now < _focus_until_msec else -9.0
	elif kind == "elite":
		player.pitch_scale *= 0.76
	player.play()

func play_healing_pickup() -> void :
	var now := Time.get_ticks_msec()
	if now - _last_heal_msec < 120: return
	_last_heal_msec = now
	focus_sfx()
	_ensure_web_ready()
	healing_pickup_audio_player.pitch_scale = _sfx_rng.randf_range(0.97, 1.03)
	healing_pickup_audio_player.play()

func play_beast_power(index: int) -> void :
	if index < 0 or index >= _beast_players.size(): return
	var now: = Time.get_ticks_msec()
	if now - _beast_stamps[index] < 100: return
	_beast_stamps[index] = now
	focus_sfx(0.45)
	_ensure_web_ready()
	_beast_players[index].play()
	beast_cues_played[index] += 1

func stop_beast_power_audio() -> void :
	for i in _beast_players.size():
		_beast_players[i].stop()
		_beast_stamps[i] = -1000

func play_enemy_hurt(material: StringName = &"body") -> void:
	# Fists already have a dedicated strike on the confirmed hit frame.
	if material == &"silent": return
	var now: = Time.get_ticks_msec()
	var gap := now - _last_enemy_hurt_msec
	if gap < 100: return
	_impact_chain = mini(_impact_chain + 1, 6) if gap < 240 else 0
	_last_enemy_hurt_msec = now
	_ensure_web_ready()
	enemy_hurt_audio_player.stream = attacks.IMPACTS.get(material,attacks.IMPACTS.body)
	enemy_hurt_audio_player.pitch_scale = _sfx_rng.randf_range(0.95, 1.08)
	var rapid_gun: = _gun_chain >= 3 and now - _last_shot_msec < 220
	enemy_hurt_audio_player.volume_db = -14 if rapid_gun or now < _focus_until_msec else -6 - _impact_chain
	enemy_hurt_audio_player.play()

func play_upgrade() -> void :
	focus_sfx(0.3)
	_ensure_web_ready()
	upgrade_audio_player.pitch_scale = 1.0
	upgrade_audio_player.play()

func play_drone_spawn() -> void :
	_ensure_web_ready()
	if drone_spawn_audio_player == null:
		return
	drone_spawn_audio_player.pitch_scale = _sfx_rng.randf_range(0.94, 1.08)
	drone_spawn_audio_player.volume_db = -2.0
	drone_spawn_audio_player.play()

func play_drone_attack() -> void :
	var now := Time.get_ticks_msec()
	var gap := now - _last_drone_msec
	if gap < 100 or drone_attack_audio_player == null: return
	_last_drone_msec = now
	_ensure_web_ready()
	drone_attack_audio_player.pitch_scale = _sfx_rng.randf_range(0.97, 1.06)
	drone_attack_audio_player.volume_db = -14.0 if gap < 240 or now < _focus_until_msec else -10.0
	drone_attack_audio_player.play()

func play_drone_despawn() -> void :
	_ensure_web_ready()
	if drone_despawn_audio_player == null:
		return
	drone_despawn_audio_player.pitch_scale = _sfx_rng.randf_range(0.9, 1.05)
	drone_despawn_audio_player.volume_db = -16.0
	drone_despawn_audio_player.play()

func play_fist(side: String, burst: bool, final: bool) -> void:
	if side != "left_fist" and side != "right_fist": return
	_ensure_web_ready()
	var voice: AudioStreamPlayer = _fist_voices["finisher" if final else side]
	# A short alternating pitch rise keeps flurries legible. No per-hit
	# ducking, and successive hits never grow the voice count.
	if not burst: _jab_index = 0
	voice.pitch_scale = 1.0 if final else (0.96 + _jab_index*0.022 if burst else _sfx_rng.randf_range(0.97,1.03))
	voice.volume_db = -5.0 if final else (-11.0 if burst else -8.0)
	voice.play()
	_jab_index = 0 if final else (_jab_index+1)%6

func stop_fist_audio() -> void:
	for voice in _fist_voices.values(): voice.stop()
	_jab_index = 0

func _mix_dragon_backing(delta: float) -> void:
	var singing := dragon_song.playing and not dragon_song.stream_paused
	var target := 0.105 if singing else 1.0
	if _backing_gain == target:
		if not dragon_song.playing: _duck_active = false
		return
	_backing_gain = move_toward(_backing_gain, target, delta * (10.0 if singing else 3.2))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BACKING_BUS), linear_to_db(_backing_gain))
	if _backing_gain == 1.0 and not dragon_song.playing: _duck_active = false

func start_dragon_song() -> void:
	if dragon_song.playing: return
	_ensure_web_ready()
	_duck_active = true
	dragon_song.stream_paused = false
	dragon_song.play()

func pause_dragon_song(paused: bool) -> void:
	if not dragon_song.playing: return
	dragon_song.stream_paused = paused
	if not paused: _duck_active = true

func stop_dragon_song() -> void:
	dragon_song.stop()
	dragon_song.stream_paused = false

func _stop_combat_cues() -> void:
	attacks.reset()
	stop_dragon_song()
	stop_fist_audio()
	if _duck_active:
		_backing_gain = 1.0
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BACKING_BUS), 0.0)
		_duck_active = false
	stop_gun_audio()
	reset_pickup_combo()
	stop_beast_power_audio()
	for player in _juice_players.values(): player.stop()
	for player in [boss_warning_audio_player, boss_alarm_audio_player, enemy_hurt_audio_player,
			hurt_audio_player, drone_attack_audio_player, drone_spawn_audio_player,
			drone_despawn_audio_player, healing_pickup_audio_player, upgrade_audio_player]:
		player.stop()
	_juice_stamps.clear()
	_last_drone_msec = -1000
	_last_enemy_hurt_msec = -1000
	_last_heal_msec = -1000
	_impact_chain = 0
	_focus_until_msec = 0

func play_menu_bgm() -> void :
	_stop_combat_cues()
	weather_audio.stop()
	_desired_bgm = BgmKind.MENU
	_stop_result_sfx()
	adventure_music.stop()
	_stop_encounter_bgm()
	_play_bgm_player(menu_audio_player)

func play_game_bgm(stage: int = 1, new_run: bool = false) -> void :
	if new_run: _stop_combat_cues()
	_desired_bgm = BgmKind.GAME
	_stop_result_sfx()
	menu_audio_player.stop()
	_stop_encounter_bgm()
	adventure_music.play_stage(stage, new_run, not OS.has_feature("web") or _web_audio_unlocked)
	_ensure_web_ready()

func preview_game_bgm_next() -> void :
	_desired_bgm = BgmKind.GAME
	_stop_result_sfx()
	menu_audio_player.stop()
	_stop_encounter_bgm()
	adventure_music.preview_next( not OS.has_feature("web") or _web_audio_unlocked)
	_ensure_web_ready()

func play_boss_bgm(stage: int = 1) -> void :
	var selected: AudioStream = BOSS_THEMES[clampi(stage-1, 0, BOSS_THEMES.size()-1)]
	_play_encounter_bgm(BgmKind.BOSS, selected, -3.5)
	_ensure_web_ready()

func play_forge_bgm() -> void:
	_play_encounter_bgm(BgmKind.FORGE, FORGE_MUSIC, -5.0)

func _stop_encounter_bgm() -> void:
	boss_audio_player.stop()
	if boss_audio_player.bus != BACKING_BUS:
		boss_audio_player.bus = BACKING_BUS

func _play_encounter_bgm(kind: BgmKind, selected: AudioStream, gain_db: float) -> void:
	_desired_bgm = kind
	_stop_result_sfx()
	menu_audio_player.stop()
	adventure_music.stop()
	# The forge borrows the stopped boss player but must never inherit the
	# combat fade. Only switch buses at a scene change, never on a song hit.
	var route: StringName = &"Music" if kind == BgmKind.FORGE else BACKING_BUS
	if boss_audio_player.stream != selected or boss_audio_player.bus != route:
		boss_audio_player.stop()
		if boss_audio_player.bus != route: boss_audio_player.bus = route
		if boss_audio_player.stream != selected: boss_audio_player.stream = selected
	boss_audio_player.volume_db = gain_db
	_play_bgm_player(boss_audio_player)

func play_boss_warning() -> void :
	focus_sfx(0.9)
	_ensure_web_ready()
	# Both layers start together. The three pulses are baked into the alarm
	# clip so pausing or leaving combat cannot schedule orphan sounds.
	boss_warning_audio_player.play()
	boss_alarm_audio_player.play()

func play_victory() -> void :
	_desired_bgm = BgmKind.NONE
	_ensure_web_ready()
	stop_bgm()
	if not victory_audio_player.playing:
		victory_audio_player.play()

func play_game_over() -> void :
	_desired_bgm = BgmKind.NONE
	_ensure_web_ready()
	stop_bgm()
	if not game_over_audio_player.playing:
		game_over_audio_player.play()

func stop_bgm() -> void :
	_stop_result_sfx()
	_stop_combat_cues()
	weather_audio.stop()
	_desired_bgm = BgmKind.NONE
	menu_audio_player.stop()
	adventure_music.stop()
	_stop_encounter_bgm()

func _stop_result_sfx() -> void :
	victory_audio_player.stop()
	game_over_audio_player.stop()

func _ensure_web_ready() -> void :
	if OS.has_feature("web") and not _web_audio_unlocked:
		unlock_web_audio()

func _play_bgm_player(player: AudioStreamPlayer) -> void :
	if player == null:
		return
	if OS.has_feature("web") and not _web_audio_unlocked:

		return
	if not player.playing:
		player.play()

func _resume_desired_bgm(force: bool = false) -> void :
	match _desired_bgm:
		BgmKind.MENU:
			if force or not menu_audio_player.playing:
				menu_audio_player.play()
		BgmKind.GAME:
			adventure_music.unlock()
		BgmKind.BOSS, BgmKind.FORGE:
			if force or not boss_audio_player.playing:
				boss_audio_player.play()
		_:
			pass

func _resume_browser_audio_context() -> void :
	if not OS.has_feature("web"):
		return


	var js = Engine.get_singleton("JavaScriptBridge")
	if js != null and js.has_method("eval"):
		js.eval(
			"(function(){try{if(typeof GodotAudio!=='undefined'&&GodotAudio.ctx){GodotAudio.ctx.resume();}if(window.Godot&&window.Godot.audioContext){window.Godot.audioContext.resume();}}catch(e){}})();", 
			true
		)
