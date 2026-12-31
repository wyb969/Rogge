extends RefCounted
## One draw per adventure. Both falcons share their stage's card. The
## practice selector retains a separate draw across retries and new scenes.
enum { SUMMON, ELEMENT, CONTROL, DISTANCE }
enum { FIRE, ICE, ELECTRIC }
const FIRST := 3
const LEAD_SECONDS := 6.0

var kinds: Array[int] = [SUMMON, ELEMENT, CONTROL, DISTANCE]
var immunity: int

func _init() -> void:
	# Neither opening a menu nor rolling the deck consumes combat RNG.
	var rng := RandomNumberGenerator.new()
	for i in range(kinds.size()-1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	immunity = rng.randi_range(FIRE, ELECTRIC)

func kind(stage: int) -> int:
	return kinds[stage-FIRST] if stage >= FIRST and stage < FIRST+kinds.size() else -1

func blocked_element(stage: int) -> int:
	return immunity if kind(stage) == ELEMENT else -1
