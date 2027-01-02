extends RefCounted
## Flat, JSON-safe state for the sea creature generator.
## Colours are named styles, so saved presets stay readable.

const PLANS := ["Fish", "Jellyfish", "Crustacean", "Cephalopod", "Eel", "Ray"]
const STYLES := {
	"Stylised": ["1e6f8f", "3fc1c9", "f7e7b4", "ff6fb5"],
	"Bioluminescent": ["0b1a2a", "1b3b5c", "2e5d7e", "5ffbf1"],
	"Semi-realistic": ["3b4f5c", "6f8a92", "c9c2a3", "b6e0d0"],
}
const LIMITS := {"scale": [0.65, 1.45], "stretch": [0.7, 1.4], "count": [3, 10]}
const DEFAULT := {"plan": 0, "style": "Stylised", "scale": 1.0, "stretch": 1.0, "count": 6, "seed": -1}


## Returns a complete, valid copy of [param values]. Unknown values fall back to
## the defaults and numbers are clamped to their limits.
static func normalize(values: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate(true)
	out.merge(values, true)
	if out.plan is String:
		out.plan = maxi(0, PLANS.find(out.plan))
	out.plan = clampi(int(out.plan), 0, PLANS.size() - 1)
	if not STYLES.has(out.style):
		out.style = DEFAULT.style
	for key in ["scale", "stretch"]:
		out[key] = clampf(float(out[key]), LIMITS[key][0], LIMITS[key][1])
	out["count"] = clampi(int(out["count"]), LIMITS.count[0], LIMITS.count[1])
	out.seed = int(out.seed)
	return out


## The named plan with default colours and proportions.
static func preset(index: int) -> Dictionary:
	var out := DEFAULT.duplicate(true)
	out.plan = clampi(index, 0, PLANS.size() - 1)
	return out


## The same seed always gives the same creature.
static func generate(number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var out := DEFAULT.duplicate(true)
	out.plan = rng.randi_range(0, PLANS.size() - 1)
	out.style = STYLES.keys()[rng.randi_range(0, STYLES.size() - 1)]
	out.scale = rng.randf_range(LIMITS.scale[0], LIMITS.scale[1])
	out.stretch = rng.randf_range(LIMITS.stretch[0], LIMITS.stretch[1])
	out["count"] = rng.randi_range(LIMITS.count[0], LIMITS.count[1])
	out.seed = number
	return out
