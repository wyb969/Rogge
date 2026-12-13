extends Node

# Shared cast voices. An aura hitting 30 enemies costs the same as hitting one.
# The threat channels are reserved and cannot be stolen by the player's build.
const CASTS := {
	"axe": preload("res://assest/sounds/pulse/axe.wav"),
	"circle": preload("res://assest/sounds/pulse/circle.wav"),
	"ice_wave": preload("res://assest/sounds/pulse/ice_wave.wav"),
	"ghost_dash": preload("res://assest/sounds/pulse/ghost_dash.wav"),
	"rune_bolt": preload("res://assest/sounds/pulse/rune_bolt.wav"),
	"pulse_aura": preload("res://assest/sounds/pulse/pulse_aura.wav"),
	"silver_knife": preload("res://assest/sounds/pulse/silver_knife.wav"),
	"cross_blade": preload("res://assest/sounds/pulse/cross_blade.wav"),
	"holy_water": preload("res://assest/sounds/pulse/holy_water.wav"),
}
const IMPACTS := {
	&"body": preload("res://assest/sounds/pulse/impact.wav"),
	&"wood": preload("res://assest/sounds/pulse/impact_wood.wav"),
	&"steel": preload("res://assest/sounds/pulse/impact_steel.wav"),
	&"arcane": preload("res://assest/sounds/pulse/impact_arcane.wav"),
}
const BOSS_HITS := [
	preload("res://assest/sounds/pulse/boss_lizard.wav"),
	preload("res://assest/sounds/pulse/boss_knight.wav"),
	preload("res://assest/sounds/pulse/boss_tide.wav"),
	preload("res://assest/sounds/pulse/boss_thunder.wav"),
	preload("res://assest/sounds/pulse/boss_gale.wav"),
	preload("res://assest/sounds/pulse/boss_aegis.wav"),
]
const SWING := preload("res://assest/sounds/pulse/hostile.wav")
const WINDUP := preload("res://assest/sounds/pulse/windup.wav")
const GUARD := preload("res://assest/sounds/pulse/guard.wav")
const HURT := preload("res://assest/sounds/pulse/hurt.wav")
const PITCH := [1.0, 1.04, 0.96, 1.01, 0.98]
var _voices: Array[AudioStreamPlayer] = []
var _hostile: AudioStreamPlayer
var _lock: AudioStreamPlayer
var _release: AudioStreamPlayer
var _stamp := {}
var _index := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for i in 3: _voices.append(_voice())
	_hostile = _voice()
	_lock = _voice()
	_release = _voice()

func _voice() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	get_parent().configure_sfx(player)
	player.max_polyphony = 1
	add_child(player)
	return player

func reset() -> void:
	for voice in _voices: voice.stop()
	_hostile.stop()
	_lock.stop()
	_release.stop()
	_index = 0
	_stamp.clear()

func _fire(voice: AudioStreamPlayer, cue: AudioStream, gain: float, pitch: float) -> void:
	if voice.stream != cue: voice.stream = cue
	voice.pitch_scale = pitch
	voice.volume_db = gain
	voice.play()

func cast(id: String) -> void:
	if not CASTS.has(id): return
	var now := Time.get_ticks_msec()
	var gap := now - int(_stamp.get(id,-1000))
	if gap < (195 if id == "circle" else 140): return
	for i in _voices.size():
		if _voices[i].playing: continue
		var gain := -15.0 if id == "circle" else -12.0
		if gap < 350: gain -= 2
		# Simultaneous spells sit behind the first attack, never cut off its tail.
		_fire(_voices[i],CASTS[id],gain-2*i,PITCH[_index])
		_stamp[id] = now
		_index = (_index+1)%PITCH.size()
		return

func hostile() -> void:
	if not _hostile.playing: _fire(_hostile,SWING,-14.0,1.0)

func warn(stage: int) -> void:
	if _lock.playing: return
	_fire(_lock,WINDUP,-9.0,0.89+0.04*stage)

func release(stage: int) -> void:
	# Twin guardians can release together. Play one accent on the active frame.
	if stage < 1 or stage > BOSS_HITS.size() or _release.playing: return
	_fire(_release,BOSS_HITS[stage-1],-8.0,1.0)
