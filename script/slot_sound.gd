extends Node

# One pre-rendered 24 kHz mono bank. Offsets in milliseconds, grouped A / B / C.
# Each clip ends with 220 ms of silence to allow for coarse Web mix/frame timing.
const BANK := preload("res://assest/slot/slot_sfx.ogg")
const OFFSETS := [
	0, 465, 840, 1215, 1590, 2445, 2800, 3155, 3510, 4095, 4680, 5255, 5660, 6645, 7460, 8435, 9720, 12445,
	12960, 13645, 14420, 15215, 16000, 17165, 17770, 18375, 18980, 19835, 20730, 21625, 22230, 23375, 24370, 25525, 26920, 29695,
	30340, 30805, 31260, 31705, 32160, 32895, 33300, 33705, 34110, 34675, 35240, 35805, 36210, 37195, 37900, 38775, 40060, 42725,
	43270
]
const CLIPS_PER_THEME := 18
const CUES := {
	"press": 0, "ratchet": 1, "release": 4, "tick": 5, "stop": 8,
	"miss": 11, "dry": 12, "win": 13, "set": 16, "cancel": 17
}
const VOICES := 5
var _players: Array[AudioStreamPlayer] = []
var _ends := PackedFloat32Array()
var _tick_voice := 0
var _hit_voice := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ends.resize(VOICES)
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		get_node("/root/AudioManager").configure_sfx(player)
		player.stream = BANK
		player.max_polyphony = 1
		add_child(player)
		_players.append(player)
	if get_parent().has_signal("visibility_changed"):
		get_parent().connect("visibility_changed", hush)
	set_process(false)


func play(theme: int, event: String, param: int = 0) -> void:
	if get_node("/root/SettingsStore").sfx_linear <= 0.001 or not CUES.has(event):
		return
	var clip := clampi(theme, 0, 2) * CLIPS_PER_THEME + int(CUES[event])
	match event:
		"ratchet": clip += clampi(param - 1, 0, 2)
		"tick", "stop", "win": clip += clampi(param, 0, 2)

	# Fast teeth and reel ticks must never cut off a landing or the final fanfare.
	var voice: int
	if event == "tick" or event == "ratchet":
		voice = _tick_voice
		_tick_voice = (_tick_voice + 1) % 3
	else:
		voice = 3 + _hit_voice
		_hit_voice = 1 - _hit_voice
	var player := _players[voice]
	player.stop()
	_ends[voice] = (int(OFFSETS[clip + 1]) - 200) * 0.001
	player.play(int(OFFSETS[clip]) * 0.001)
	set_process(true)


func _process(_delta: float) -> void:
	var active := false
	for i in VOICES:
		var player := _players[i]
		if not player.playing:
			continue
		if player.get_playback_position() >= _ends[i]:
			player.stop()
		else:
			active = true
	if not active:
		set_process(false)


func hush() -> void:
	for player in _players:
		player.stop()
	set_process(false)
