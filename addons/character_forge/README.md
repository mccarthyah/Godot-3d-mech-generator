# Character Forge for Godot 4.7

Create characters, mechs, creatures and aliens in the same game. The editor
menu, GDScript API and headless command share one recipe format.

## Install

Extract **CharacterForge.zip** into the folder containing your game's
`project.godot`. Keep the path `res://addons/character_forge/`. Let Godot
finish importing the mech and textures. Enable **Character Forge** in
**Project Settings → Plugins** for the **Project → Tools → Character Forge**
menu. The runtime API and CLI also work with the menu disabled.

Open `res://addons/character_forge/lineup.tscn` and press **F6** for the
four examples from `roster.json`. The editor menu saves one actor scene at
a time. Drag a saved scene into a level. Its collider and recipe are saved
in the scene. Its visual rig is generated on entering the running scene tree.

Keep the addon installed alongside saved scenes. Include the creature
textures when exporting a game with a selected-resources filter. If using
the demo in an exported game, include `roster.json` in the export as well.

## For agents

Run from the game project root with Godot on PATH. Import once on a fresh
checkout. Read the catalog before choosing presets, options and ranges.

```sh
godot --headless --import
godot --headless --script res://addons/character_forge/generate.gd -- --catalog
godot --headless --script res://addons/character_forge/generate.gd -- res://addons/character_forge/roster.json --check
godot --headless --script res://addons/character_forge/generate.gd -- res://addons/character_forge/roster.json res://actors
```

Copy the example to your own JSON file for a new roster. Input can be one
object or a nonempty array. The CLI validates every entry and checks for
duplicate IDs and file conflicts before saving. It creates one
`<id>.tscn` per entry. Read the last JSON output line and check the exit
code. Failures go to stderr with exit code 1. Use a new output folder
or append `--force` to intentionally replace existing scenes. Disk errors
can leave partial output.

```json
[
  {"id":"Scout","kind":"character","role":"player","preset":"Recon"},
  {"id":"Freighter","kind":"mech","role":"ally","preset":"Brute","form":"vehicle"},
  {"id":"Guide","kind":"creature","role":"npc","preset":"Crystal dragon"},
  {"id":"Guard","kind":"alien","role":"enemy","seed":12,"overrides":{"form":"Bipedal","crest":"Scythes"}}
]
```

* `id` is an ASCII identifier up to 64 characters. `kind` is required.
  The role defaults to `npc`. Roles set a group called `forge_<role>`.
* Omit both `preset` and `seed` for the generator's default. Otherwise
  supply a case-sensitive preset name or a seed from 0 to 4294967295.
  The same seed and overrides reproduce a look with this generator version.
  Use the **Natural**, **Recon** or **Siege** character presets for
  semi-realistic proportions. A seeded human can also specify
  `"overrides":{"body_style":"natural"}`.
* `overrides` applies after generation. Use an exact catalog choice or its
  zero-based index. Numeric ranges are inclusive. Colour fields take six
  hex digits without a hash. Aliens take an array of four colours in hide,
  carapace, bone and luminous tissue order. Creature `attachments` accepts
  up to 12 objects with a numeric kind index, angle (−180 to 180), along
  (−0.8 to 0.8), size (0.3 to 2), tilt (−90 to 90) and boolean mirror.
* Top-level `form` selects a mech's initial pose. The alien body plan is
  `overrides.form`. Top-level `radius` and `height` are dimensions of a
  floor-aligned collision capsule in metres. Tune these for each design,
  especially wide or flying characters. Model proportions go in `overrides`.
* `health` and `speed` are positive numbers, defaulting to 100 and 4.
  The five enemy soldier presets below have their own defaults.
  Your game supplies input, AI, navigation, damage timing and movement.
  Role and animation selection do not give an actor autonomous behavior.

## Enemy soldiers

Use a character preset with the enemy role to get health and movement speed
defaults. The numbers are starting values for balancing encounters. Per-actor
`health` and `speed` fields take priority. Equipping armour through
`overrides.armor` changes visuals only. Selecting one of these presets for
a player, ally or NPC keeps the usual 100 HP and 4 speed.

| Preset | HP | Speed | Identifying equipment |
| --- | ---: | ---: | --- |
| Runner | 60 | 6.2 | Teal harness, goggles and running shoes |
| Trooper | 100 | 4.5 | Sand vest, magazine belt and filter mask |
| Breacher | 155 | 3.6 | Orange blast shield, warning stripes and tanks |
| Warden | 235 | 3.0 | Layered shoulders, twin vanes and violet core |
| Titan | 360 | 2.3 | Red heavy plates, single optic and reactor |

Generate the five scenes with this command. The catalog also exposes the
defaults at `kinds.character.enemy_defaults`.

```sh
godot --headless --script res://addons/character_forge/generate.gd -- res://addons/character_forge/soldiers.json res://actors/soldiers
```

## GDScript

```gdscript
extends Node3D
const Forge = preload("res://addons/character_forge/api.gd")

func _ready() -> void:
    var spec := {"id":"Stalker", "kind":"alien", "role":"enemy",
        "preset":"Night stalker", "health":150, "speed":5.0}
    var reason := Forge.validate(spec)
    if not reason.is_empty():
        push_error(reason)
        return
    var actor := Forge.spawn(self, spec, Vector3(3, 0, 1))
    actor.defeated.connect(actor.queue_free)
    actor.play("move")
```

* `Forge.catalog()` and `Forge.validate(spec)` are usable without a scene.
  Validation returns an empty string on success or the first problem.
* `Forge.create(spec)` returns a detached CharacterBody3D.
  `Forge.spawn(parent, spec, local_position)` also adds it to the parent.
  Both return null on invalid input. Spawn on the main thread. Procedural
  rebuilds can be expensive, so load a large roster between stages or pool
  frequently reused actors.
* `Forge.save_scene(spec, "res://actors/Scout.tscn")` returns a Godot Error.
  Create the folder first. The optional third argument permits overwrite.
* Once ready, read `actor.model`, `actor.appearance`, `actor.role`,
  `actor.health` and `actor.speed`. Use `actor.velocity` and
  `actor.move_and_slide()` in the game's physics controller.
* `actor.play("idle")`, `actor.play("move")` and `actor.play("attack")`
  select generator-specific actions. Trigger on state changes. Use
  `actor.clips()` to discover exact native names. `play` returns false for
  an unsupported clip. Mechs expose `set_form("vehicle")`, `set_form("mech")`
  and `set_form("spaceship")`. To animate the sequence use
  `play("Vehicle to Mech to Spaceship")`. Playing a regular mech action
  resumes the walking rig. Steering, flight and collider switching belong
  to the game's controller.
* `actor.take_damage(amount)` emits `health_changed(current)` and emits
  `defeated` once at zero health. The game controls what happens next.
