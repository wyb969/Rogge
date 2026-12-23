extends RefCounted

# Retired equipment still has stat profiles for direct combat regression presets.
# Keep it out of player-facing draws, including visual lottery reels.
const RETIRED := [
	"solar_flare", "kienzan", "kamehameha",
	"portal_gun", "errand_box", "micro_cell",
	"small_light", "air_cannon", "big_light",
]

static func is_active(id: String) -> bool:
	return id not in RETIRED
