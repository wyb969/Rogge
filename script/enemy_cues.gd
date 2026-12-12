extends RefCounted

# Hand-placed pixels, shared across the horde. Build each small stamp once.
# The palette keeps yellow in the hot core, inside a red shell and dark rim.
const _INK := {
	"k": GamePalette.INK, "m": Color("691b36"), "r": GamePalette.ENEMY_RED,
	"o": GamePalette.TELEGRAPH_EDGE, "g": GamePalette.ENEMY_AMBER,
	"p": GamePalette.HURT_FLASH_RED, "w": GamePalette.WEATHER_SUN,
	"b": GamePalette.SKILL_GALE, "c": GamePalette.PLAYER_CYAN, "i": GamePalette.SNOW_FLAKE,
	"s": Color("0b091548"), "a": Color("100d1c95"),
	"-": Color(GamePalette.ENEMY_RED, 0.65), "+": Color(GamePalette.ENEMY_ORANGE, 0.62)
}
const FOOT := [
	".....sssssssssss.....",
	"..sssaaaaaaaaaaasss..",
	".ssaaaaaaaaaaaaaaass.",
	"ssaaammmaaaaammmaaass",
	".ssaamrrmmmmmrrmaass.",
	"...ssaa-orrro-aass...",
	"......ss-----ss......",
]
const BOLT := [
	"...................kkkkkk.......",
	".............--..kkmrrrrrk......",
	".........-......kmrogwwwgrk.....",
	".....--....kkk.kmrogwwwwgork....",
	"..........kmrrkmroggwwwgggork...",
	"...--..kkkmrooooggwwwwwwwggork..",
	".....kmrroogggwwwwwwwwwwwwgork..",
	"-.+...kkkmroooogggwwwwwwggork...",
	".........kkmrrkmrooggggggork....",
	"....--.....kkk.kmrroooooork.....",
	"........-.......kmmrrrrrrk......",
	"............--...kkmmmmmk.......",
	"...................kkkkk........",
]
const BLADE := [
	".......kkkkkk........",
	".....kkmrrrppkk......",
	"....kmropwwwggok.....",
	"...kmrgwgkkkkgrok....",
	"..kmrowgk....kmmk....",
	"..krowgk......kk.....",
	"..kmrogk.............",
	"...kmrok.kkk.........",
	"....kmrogmmmk........",
	".....kmmrgwgrk.......",
	".......kmgwgmk.......",
	".......krgwgrmmk.....",
	"........kmmmgormk....",
	".........kkk.kormk...",
	".............kgormk..",
	".....kk......kgwork..",
	"....kmmk....kgwormk..",
	"....korgkkkkgwgrmk...",
	".....koggwwwpormk....",
	"......kkpprrrmkk.....",
	"........kkkkkk.......",
]
const SEED := [
	".....kkk.....",
	"...kkmrkkk...",
	"..kmrpoprmk..",
	".kmrpwggormk.",
	".krowwwggork.",
	"kmogwggggoomk",
	"kmroggggoormk",
	"kmmrooorrmmmk",
	".krmmrmmmrpk.",
	".kmgrrorrgmk.",
	"..kmogwgomk..",
	"...kkrrrkk...",
	".....kkk.....",
]
const WIND := [
	"kkk....................",
	".kikk..................",
	"..kcckk................",
	"...kbickk..............",
	"....kbickkk............",
	".....kmrbickk..........",
	"......krogwickk........",
	".......kmrogwick.......",
	"........kmrgwibck......",
	"....kk...krogwicck.....",
	".....kmkkmrogwibck.....",
	"......krogoggwibcik....",
	".......krogwwgibcik....",
	"......krogoggwibcik....",
	".....kmkkmrogwibck.....",
	"....kk...krogwicck.....",
	"........kmrgwibck......",
	".......kmrogwick.......",
	"......krogwickk........",
	".....kmrbickk..........",
	"....kbickkk............",
	"...kbickk..............",
	"..kcckk................",
	".kikk..................",
	"kkk....................",
]
const STAR := [
	"....-....",
	"....r....",
	".-..o..-.",
	"...rgr...",
	"-rogwgor-",
	"...rgr...",
	".-..o..-.",
	"....r....",
	"....-....",
]

static var foot := _stamp(FOOT)
static var bolt := _stamp(BOLT)
static var wind := _stamp(WIND)
static var blade := _stamp(BLADE)
static var seed_orb := _stamp(SEED)
static var star := _stamp(STAR)

static func _stamp(rows: Array) -> Texture2D:
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".": image.set_pixel(x, y, _INK[row[x]])
	return ImageTexture.create_from_image(image)
