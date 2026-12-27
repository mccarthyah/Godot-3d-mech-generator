class_name MechParams
extends RefCounted
## Plain-data container for every tweak the mech creator exposes.
##
## A single [Dictionary] of values drives the builder, exactly like the
## creature [code]Definition[/code]. The class adds randomize, preset and
## JSON save/load so the studio, the randomizer and the persistence layer all
## share one source of truth.

const SLOTS: Array[String] = ["A", "B", "C"]

## Stable default look. Keep this in sync with [method reset].
const DEFAULTS := {
	"height": 1.0,
	"bulk": 1.2,
	"stance_width": 1.2,
	"leg_length": 0.85,
	"torso_length": 0.9,
	"arm_length": 1.0,
	"chassis": Color("2f6fd0"),
	"panel": Color("eef1f5"),
	"accent": Color("ffc233"),
	"cockpit": Color("ffd84a"),
	"frame": Color("3d434c"),
	"base_style": 0,
	"torso_style": 0,
	"head_style": 0,
	"arm_style": 1,
	"shoulder_style": 4,
	"weapon": 0,
	"thruster": 0,
	"seed": 0,
}

## Categorical style option counts, used by the UI to build selectors.
const STYLE_OPTIONS := {
	"base_style": ["Stomper feet", "Reverse joints", "Wheel feet", "Claw feet"],
	"torso_style": ["Block", "Tapered", "Hunched", "Slim"],
	"head_style": ["Visor helmet", "Visor", "Antenna", "Horned"],
	"arm_style": ["No arms", "Humanoid", "Cannon arm", "Claw"],
	"shoulder_style": ["None", "Pauldron", "Spike", "Jet", "Vent pod"],
	"weapon": ["Unarmed", "Blaster", "Cannon", "Melee blade", "Shield"],
	"thruster": ["None", "Back pack", "Leg jets", "Back + legs"],
}

## Slider bounds for the six continuous proportions (shared by UI + randomize).
const RANGES := {
	"height": [0.88, 1.22],
	"bulk": [0.75, 1.4],
	"stance_width": [0.8, 1.4],
	"leg_length": [0.8, 1.25],
	"torso_length": [0.8, 1.3],
	"arm_length": [0.75, 1.25],
}

var values: Dictionary = DEFAULTS.duplicate(true)

## A handful of curated looks so Randomize has sane anchors and the presets
## demo the range of the generator.
const PRESETS := [
	{
		"name": "Guardian",
		"chassis": Color("3c4654"), "panel": Color("c2453f"), "accent": Color("ffcc33"),
		"cockpit": Color("5cc8ff"), "frame": Color("15181d"),
		"base_style": 0, "torso_style": 0, "head_style": 0, "arm_style": 1,
		"shoulder_style": 1, "weapon": 1, "thruster": 1,
		"bulk": 1.25, "stance_width": 1.2, "leg_length": 0.95,
	},
	{
		"name": "Striker",
		"chassis": Color("2b2f3a"), "panel": Color("3aa0ff"), "accent": Color("ff5a3c"),
		"cockpit": Color("aef0ff"), "frame": Color("0e1014"),
		"base_style": 1, "torso_style": 3, "head_style": 1, "arm_style": 2,
		"shoulder_style": 3, "weapon": 2, "thruster": 3,
		"bulk": 0.85, "stance_width": 0.9, "leg_length": 1.15, "arm_length": 1.1,
	},
	{
		"name": "Recon",
		"chassis": Color("4a5d3a"), "panel": Color("d8c060"), "accent": Color("6cff8a"),
		"cockpit": Color("bfffd0"), "frame": Color("1a1d14"),
		"base_style": 2, "torso_style": 2, "head_style": 2, "arm_style": 0,
		"shoulder_style": 0, "weapon": 0, "thruster": 2,
		"bulk": 0.8, "stance_width": 1.05, "leg_length": 1.2,
	},
	{
		"name": "Brute",
		"chassis": Color("4a3a3a"), "panel": Color("b03a3a"), "accent": Color("ffd23c"),
		"cockpit": Color("ff9a6a"), "frame": Color("191010"),
		"base_style": 3, "torso_style": 1, "head_style": 3, "arm_style": 3,
		"shoulder_style": 2, "weapon": 4, "thruster": 0,
		"bulk": 1.4, "stance_width": 1.35, "leg_length": 0.85, "arm_length": 0.9,
	},
]


func _init() -> void:
	reset()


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


func randomize_look(seed_value: int = -1) -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	# Proportions: keep within a pleasant, buildable range.
	values.height = rng.randf_range(0.88, 1.22)
	values.bulk = rng.randf_range(0.75, 1.4)
	values.stance_width = rng.randf_range(0.8, 1.4)
	values.leg_length = rng.randf_range(0.8, 1.25)
	values.torso_length = rng.randf_range(0.8, 1.3)
	values.arm_length = rng.randf_range(0.75, 1.25)
	# Styles.
	values.base_style = rng.randi_range(0, len(STYLE_OPTIONS.base_style) - 1)
	values.torso_style = rng.randi_range(0, len(STYLE_OPTIONS.torso_style) - 1)
	values.head_style = rng.randi_range(0, len(STYLE_OPTIONS.head_style) - 1)
	values.arm_style = rng.randi_range(0, len(STYLE_OPTIONS.arm_style) - 1)
	values.shoulder_style = rng.randi_range(0, len(STYLE_OPTIONS.shoulder_style) - 1)
	values.weapon = rng.randi_range(0, len(STYLE_OPTIONS.weapon) - 1)
	values.thruster = rng.randi_range(0, len(STYLE_OPTIONS.thruster) - 1)
	# Colours: pick a coordinated chassis/panel pair, then a complementary accent.
	var chassis_h := rng.randf()
	var chassis := Color.from_hsv(chassis_h, rng.randf_range(0.25, 0.55), rng.randf_range(0.22, 0.42))
	var panel_h := fmod(chassis_h + rng.randf_range(0.0, 0.5), 1.0)
	var panel := Color.from_hsv(panel_h, rng.randf_range(0.45, 0.8), rng.randf_range(0.55, 0.8))
	var accent_h := fmod(chassis_h + 0.5, 1.0)
	var accent := Color.from_hsv(accent_h, 0.85, 0.95)
	values.chassis = chassis
	values.panel = panel
	values.accent = accent
	values.cockpit = Color.from_hsv(fmod(chassis_h + 0.55, 1.0), 0.5, 0.95)
	values.frame = Color.from_hsv(chassis_h, 0.25, 0.08)
	values.seed = rng.randi()


func apply_preset(index: int) -> void:
	if index < 0 or index >= PRESETS.size():
		return
	var preset: Dictionary = PRESETS[index]
	for key in preset:
		if key == "name":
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
