extends AudioStreamPlayer

# A field owns a single voice. The player's hit wins over simultaneous crowd
# feedback, which wins over an empty burst or an arming click.
enum Priority { WARNING, EMPTY, CROWD, PLAYER }
const PITCH := [1.0, 1.04, 0.97, 1.015, 0.955]
var events := 0
var _contact: AudioStream
var _danger: AudioStream
var _contact_db: float
var _step := 0
var _ready_at := 0.0
var _priority := Priority.WARNING

func _init(contact: AudioStream, danger: AudioStream, contact_db: float) -> void:
	_contact = contact
	_danger = danger
	_contact_db = contact_db
	stream = contact
	max_polyphony = 1

func _ready() -> void:
	AudioManager.configure_sfx(self)

func reset() -> void:
	stop()
	_ready_at = 0
	_step = 0
	_priority = Priority.WARNING

func impact(clock: float, player_hit: bool, enemies: int) -> void:
	if player_hit:
		_cue(clock, Priority.PLAYER, _danger, _contact_db + 2.0, 1.0)
	elif enemies > 0:
		# Bigger batches get a little more weight, not another voice per victim.
		var weight := minf(1.0, (enemies-1)*0.25)
		if _cue(clock, Priority.CROWD, _contact, _contact_db+weight, PITCH[_step]-0.065*weight):
			_step = (_step+1) % PITCH.size()

func warn(clock: float, cue: AudioStream) -> void:
	_cue(clock, Priority.WARNING, cue, -13.0, 1.0)

func miss(clock: float, cue: AudioStream) -> void:
	_cue(clock, Priority.EMPTY, cue, -14.0, 1.0)

func _cue(clock: float, priority: Priority, cue: AudioStream, gain: float, pitch: float) -> bool:
	if clock < _ready_at and priority <= _priority: return false
	_priority = priority
	_ready_at = clock + cue.get_length()/pitch
	if stream != cue: stream = cue
	pitch_scale = pitch
	volume_db = gain
	play()
	events += 1
	return true
