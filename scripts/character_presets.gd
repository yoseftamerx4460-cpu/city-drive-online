## The faces a player can pick from at the account step.
##
## Nothing new is invented here: every preset is the rig the game already walks
## around with (HumanRig), dressed differently. A preset changes the jacket, the
## jeans, the hair and one piece that can be seen from across a street: a cap, a
## hood, glasses, a bag or a headband. The slug is what the server stores on the
## profile, so it must stay a-z 0-9 _ - and at most 24 characters. The Arabic name
## is what the player reads under the figure.
##
## Order is the order they are shown in, left to right on screen.

const PRESETS: Array = [
	{
		"slug": "mechanic",
		"name": "الميكانيكي",
		"piece": "cap",
		"look": {
			"skin": "c09070",
			"jacket": "2f5d3a",
			"jeans": "1d2a3a",
			"shoe": "3a2a20",
			"hair": "1a120c",
		},
	},
	{
		"slug": "courier",
		"name": "الموصّل",
		"piece": "bag",
		"look": {
			"skin": "b07a55",
			"jacket": "b8862a",
			"jeans": "22242a",
			"shoe": "d8d8d2",
			"hair": "120e0a",
		},
	},
	{
		"slug": "driver",
		"name": "السواق",
		"piece": "glasses",
		"look": {
			"skin": "a86e4a",
			"jacket": "23262c",
			"jeans": "2a2e36",
			"shoe": "141414",
			"hair": "0e0c0a",
		},
	},
	{
		"slug": "street",
		"name": "ابن الشارع",
		"piece": "hood",
		"look": {
			"skin": "c08a62",
			"jacket": "7a2f2a",
			"jeans": "2b3340",
			"shoe": "e0e0da",
			"hair": "1c140e",
		},
	},
	{
		"slug": "crew",
		"name": "الشلة",
		"piece": "headband",
		"look": {
			"skin": "b5815c",
			"jacket": "3a3a5c",
			"jeans": "1a1c22",
			"shoe": "2a2a2a",
			"hair": "15100c",
		},
	},
]

static func count() -> int:
	return PRESETS.size()

static func at(i: int) -> Dictionary:
	return PRESETS[clampi(i, 0, PRESETS.size() - 1)]

## The slug the server is told about. Unknown or empty means the first preset, so
## a player who never picks still has a face when they come back.
static func slug_for(i: int) -> String:
	return str(at(i)["slug"])

static func index_of(slug: String) -> int:
	for i in range(PRESETS.size()):
		if str(PRESETS[i]["slug"]) == slug:
			return i
	return 0

static func is_valid(slug: String) -> bool:
	for p in PRESETS:
		if str(p["slug"]) == slug:
			return true
	return false
