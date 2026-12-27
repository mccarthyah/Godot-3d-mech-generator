class_name MechParams
extends RefCounted
## Plain-data container for every tweak the mech creator exposes.
##
## One [Dictionary] of values drives the builder. The class also owns the
## colourways, presets, randomizer and JSON save/load so the studio, the
## randomizer and persistence share one source of truth.

const SLOTS: Array[String] = ["A", "B", "C"]

## Colour roles of the reference model (see mech.gd ROLE_REFERENCE).
const COLOUR_ROLES: Array[String] = ["blue", "yellow", "white", "dark", "steel", "light", "gold", "black", "glow"]

## Stable default look: the reference GLB's own palette, all optional parts on.
## Keep this in sync with [method reset].
const DEFAULTS := {
	"height": 1.0,
	"bulk": 1.0,
	"blue": Color("3979b6"),
	"yellow": Color("eeb23c"),
	"white": Color("d8dce0"),
	"dark": Color("263346"),
	"steel": Color("9ba4ac"),
	"light": Color("609bd0"),
	"gold": Color("b77b20"),
	"black": Color("151d28"),
	"glow": Color("ffda65"),
	"missiles": 1,
	"gun": 1,
	"hazard": 1,
	"exhaust": 1,
	"ears": 1,
	"visor": 0,
	"shoulder_armor": 1,
	"knee_plates": 1,
	"flank_plates": 1,
	"bolts": 1,
	"seed": 0,
}

const STYLE_OPTIONS := {
	"missiles": ["No missile pods", "Shoulder missile pods"],
	"gun": ["No cannon", "Right-arm cannon"],
	"hazard": ["No hazard stripes", "Forearm hazard stripes"],
	"exhaust": ["No back exhaust", "Back exhaust"],
	"ears": ["No ear fins", "Ear fins"],
	"visor": ["Glowing visor", "Dark visor"],
	"shoulder_armor": ["Bare shoulders", "Shoulder armour"],
	"knee_plates": ["Bare knees", "Knee shields"],
	"flank_plates": ["No flank plates", "Flank plates"],
	"bolts": ["Smooth plating", "Bolted plating"],
}

## Option keys that are usually on in a randomized build (plating), and the
## chance of each being on when randomized.
const PLATING_KEYS := ["shoulder_armor", "knee_plates", "flank_plates", "bolts"]
const PLATING_ON_CHANCE := 0.7

## Slider bounds (shared by UI + randomize).
const RANGES := {
	"height": [0.88, 1.22],
	"bulk": [0.75, 1.4],
}

## Complete colour sets. Each is a coherent paint scheme for the same model.
const COLOURWAYS := {
	"Industrial": {
		"blue": Color("3979b6"), "yellow": Color("eeb23c"), "white": Color("d8dce0"), "dark": Color("263346"),
		"steel": Color("9ba4ac"), "light": Color("609bd0"), "gold": Color("b77b20"), "black": Color("151d28"),
		"glow": Color("ffda65"),
	},
	"Hazard Red": {
		"blue": Color("c8322b"), "yellow": Color("f2c230"), "white": Color("e4e6ea"), "dark": Color("2b2b30"),
		"steel": Color("9ba4ac"), "light": Color("e8604a"), "gold": Color("c9892b"), "black": Color("151d28"),
		"glow": Color("ffd27a"),
	},
	"Stealth": {
		"blue": Color("3a4150"), "yellow": Color("e8772e"), "white": Color("9aa2ae"), "dark": Color("15181e"),
		"steel": Color("8a929c"), "light": Color("5f6b80"), "gold": Color("a56a2a"), "black": Color("0b0d11"),
		"glow": Color("ff8a3d"),
	},
	"Arctic": {
		"blue": Color("e6eef5"), "yellow": Color("2b6cb0"), "white": Color("9db4c8"), "dark": Color("2c3e50"),
		"steel": Color("b4bec8"), "light": Color("7ab8e6"), "gold": Color("c0c8d0"), "black": Color("1b2430"),
		"glow": Color("7fe7ff"),
	},
	"Desert": {
		"blue": Color("b5835a"), "yellow": Color("e0a84a"), "white": Color("e8dcc2"), "dark": Color("4a3b2c"),
		"steel": Color("8f877b"), "light": Color("d4b483"), "gold": Color("a0702f"), "black": Color("221a12"),
		"glow": Color("ffb347"),
	},
	"Forest": {
		"blue": Color("3f6b3a"), "yellow": Color("c9b04a"), "white": Color("cfd6c0"), "dark": Color("22301f"),
		"steel": Color("7d8577"), "light": Color("7ea46a"), "gold": Color("9c7a2e"), "black": Color("141c12"),
		"glow": Color("c8ff5a"),
	},
	"Violet": {
		"blue": Color("6a4fa3"), "yellow": Color("e6c24a"), "white": Color("d9d4e6"), "dark": Color("241c36"),
		"steel": Color("9a96ab"), "light": Color("a18ad6"), "gold": Color("b89a40"), "black": Color("17121f"),
		"glow": Color("ff7ad9"),
	},
}

var values: Dictionary = DEFAULTS.duplicate(true)

## Curated starting points for the Presets page.
const PRESETS := [
	{"name": "Industrial (reference)", "colourway": "Industrial"},
	{"name": "Hazard Red", "colourway": "Hazard Red"},
	{"name": "Stealth", "colourway": "Stealth"},
	{"name": "Arctic", "colourway": "Arctic"},
	{"name": "Desert", "colourway": "Desert"},
	{"name": "Forest", "colourway": "Forest"},
	{"name": "Violet", "colourway": "Violet"},
	{"name": "Stripped (no pods, no cannon)", "colourway": "Industrial",
		"missiles": 0, "gun": 0, "hazard": 0, "exhaust": 0, "ears": 0},
]


func reset() -> void:
	values = DEFAULTS.duplicate(true)


## Build a fully-populated copy from a partial dictionary, filling any missing
## keys with defaults so older saves and cross-version presets stay valid.
func from_dict(data: Dictionary) -> void:
	values = DEFAULTS.duplicate(true)
	for key in data:
		values[key] = data[key]


func to_dict() -> Dictionary:
	return values.duplicate(true)


## Randomized build in the reference design language: a coherent colourway
## with small per-colour variation, a random loadout and modest proportions.
func randomize_look(seed_value: int = -1) -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	values.height = rng.randf_range(RANGES.height[0], RANGES.height[1])
	values.bulk = rng.randf_range(RANGES.bulk[0], RANGES.bulk[1])
	var names := COLOURWAYS.keys()
	var base: Dictionary = COLOURWAYS[names[rng.randi_range(0, names.size() - 1)]]
	for role in COLOUR_ROLES:
		values[role] = _jitter(base[role], rng)
	for key in STYLE_OPTIONS:
		if key in PLATING_KEYS:
			values[key] = 1 if rng.randf() < PLATING_ON_CHANCE else 0
		else:
			values[key] = rng.randi_range(0, STYLE_OPTIONS[key].size() - 1)
	values.seed = rng.randi()


func _jitter(color: Color, rng: RandomNumberGenerator) -> Color:
	var hue := fposmod(color.h + rng.randf_range(-0.02, 0.02), 1.0)
	var sat := clampf(color.s + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
	var val := clampf(color.v + rng.randf_range(-0.06, 0.06), 0.0, 1.0)
	return Color.from_hsv(hue, sat, val)


## Apply a curated preset: its colourway, plus any loadout overrides it lists.
func apply_preset(index: int) -> void:
	if index < 0 or index >= PRESETS.size():
		return
	var preset: Dictionary = PRESETS[index]
	var colourway: Dictionary = COLOURWAYS[preset.colourway]
	for role in colourway:
		values[role] = colourway[role]
	for key in preset:
		if key == "name" or key == "colourway":
			continue
		values[key] = preset[key]


## --- Persistence ----------------------------------------------------------

static func slot_path(slot: String) -> String:
	return "user://mech_presets/slot_%s.json" % slot


static func exists(slot: String) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func save_slot(slot: String) -> bool:
	var root := DirAccess.open("user://")
	if root == null:
		return false
	if not root.dir_exists("mech_presets"):
		if root.make_dir("mech_presets") != OK:
			return false
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(values, "", true, true))
	file.close()
	return true


func load_slot(slot: String) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return false
	from_dict(json.data)
	return true


## Remove a saved slot, returning the mech to its default state.
func delete_slot(slot: String) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
