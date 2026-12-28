# Godot Mech Generator

A mech creator built with **Godot 4.7.2**. It restyles a rigged base model
(`assets/mech/industrial_mech_rigged.glb`) with generated chassis, armour and
equipment. Every mech also folds into a vehicle and a spaceship.

Use the studio name at the top of the panel to switch between Mech Studio,
Character Creator, Creature Studio and Alien Generator. Each keeps its design
and undo history until you close the app.

## Character Forge plugin and scripting API

Use **Project → Tools → Character Forge** to save an actor scene. For a
preview, open `res://addons/character_forge/lineup.tscn` and press **F6**.
The [API and agent guide](addons/character_forge/README.md) covers GDScript
spawning, JSON rosters, CLI validation, game roles and motion controls.

![Four actors spawned from one roster](docs/character-forge.png)

This repository shares the generators with the studios. For another game,
build the standalone addon with `python tools/package_character_forge.py`
and extract `build/CharacterForge.zip` at the destination project root.
The packager bundles the runtime scripts, texture maps, fur shader and
rigged mech, and prefixes global classes to avoid common game class names.

## Shooter exports and test arena

All four studios share the [directional sprite exporter](addons/character_forge/README.md#directional-sprites-for-all-four-generators).
Choose **Export 2D sprites** and the **Shooter** animation set. Mech and
Creature Studios put sprite and GLB exports in **Export**. Alien Generator
puts both in **Files**. For agents, use the same roster for live
actors and sprite baking with the `--sprites` flag.

![Example export passes and directions for all four creators](docs/shooter-passes.png)

The top row shows colour, torso, legs, normal, emission, material mask, shadow
and depth. The other rows show eight facings of the mech, creature and alien.

Open [arena.tscn](addons/character_forge/arena.tscn) with F6 to compare both
renderers. The first launch renders and caches the sprite sets. Use WASD,
mouse aim and fire, wheel zoom, Tab to change view and B to run benchmarks.
[The arena guide](addons/character_forge/README.md#arena-comparison) includes
the test command, touch controls and the limits of this prototype.

| 2D sprites | 3D instancing |
| --- | --- |
| ![Sprite view](docs/arena-2d.png) | ![3D view](docs/arena-3d.png) |

Median FPS over three Windows runs on an Intel UHD 630 at 1152 × 720 with
Godot 4.7.2, the Compatibility renderer and VSync off.

| Active enemies | 2D sprites | 3D with crowd LOD |
| ---: | ---: | ---: |
| 50 | 110.0 | 94.8 |
| 100 | 112.5 | 86.1 |
| 250 | 89.4 | 63.3 |
| 500 | 70.0 | 43.6 |
| 1,000 | 49.1 | 28.1 |

[Raw results](docs/arena-benchmark.json) include each run. These short tests
measure the current implementations, including simulation and rendering.
Mobile performance and sustained thermal behaviour still need device testing.

## Mech Studio

Press **Play** to open `res://scenes/mech_studio.tscn`.

| Tab | What it does |
| --- | --- |
| Body | Randomize or replay a build seed, reroll the vehicle or spaceship, set proportions |
| Style | Choose the chassis (biped, reverse joint, quad, hex, tracks), head, weapons, vehicle and ship parts |
| Appearance | Set the paint colours |
| Motion | Play a clip and set its speed |
| Presets | Apply a named design, or use save slots A-C |
| Export | Save directional 2D sprite sheets (ZIP) or an animated 3D model (GLB) |

**Vehicle**, **Mech** and **Spaceship** move between forms, and the timeline
scrubs through the whole transformation. Drag the viewport to orbit. Pinch or
use the wheel to zoom.

A seed reproduces a randomized build exactly. Editing a build by hand clears its
seed, so keep edited builds in a save slot.

The code is in `scripts/mech/`: `mech_params.gd` holds the settings,
`mech.gd` builds the model, `mech_chassis.gd` handles legs and gaits,
`mech_equipment.gd` the parts and `mech_transform.gd` the form changes.

```bash
godot --headless --path . --script res://tests/mech_generation_test.gd
```

## Alien Generator

Choose **Alien Generator** from the studio menu or open
`res://scenes/alien_studio.tscn`. The four body plans use the same metre
scale as Character Creator. Turn on **Soldier scale** for a 1.78 m soldier
wearing the Siege kit. Only the alien goes into the exported model.

![Insectoid, biped, soldier, quadruped and serpent at the same scale](docs/alien-lineup.png)

* **Anatomy** lets you choose a body plan, skull, crest and number of eye pairs.
  Change the proportions with the sliders. **Randomize all** can change body
  plan, while **Vary this plan** keeps it. Replay a seed to reproduce a roll.
  Manual edits clear the seed.
* **Surface** has six colour sets plus separate controls for the hide,
  carapace, bone and luminous tissue.
* **Motion** previews Idle, Travel and Strike. Travel uses an alternating
  stride, a six-legged tripod gait, a diagonal trot or a serpentine wave.
  Travel plays in place so a game controller can move the root.
* **Files** includes six starting designs, a local save slot
  (`user://alien_design.json`) and animated GLB export. The GLB contains
  articulated mesh parts with transform animations. The preview stage and
  comparison soldier stay in the studio.

Drag to orbit, use the wheel or pinch to zoom, and press **Reset view** to
restore framing. Run the rig and GLB round-trip tests with
`godot --headless --path . --script res://tests/alien_test.gd`.

## Character creator

The project also contains the character creator it grew from, in
`res://scenes/main.tscn`, and a creature creator in
`res://scenes/creature_studio.tscn`. The rest of this document covers the
character creator. Its avatar is assembled entirely from procedural meshes at
runtime.

![Character creator preview](docs/character-creator.png)

## Running

1. Install Godot 4.7.2 (stable) from <https://godotengine.org>.
2. Open this folder as a project (or import `project.godot`).
3. Press **F5** / **Play**, then choose **Character Creator** from the studio
   name menu. To open it directly, run `res://scenes/main.tscn` with **F6**.

The editor viewport, the game window and a headless export all work the same
way; nothing depends on editor-only features.

## Web demo

The browser build is published to GitHub Pages:

<https://mccarthyah.github.io/Godot-3d-mech-generator/>

`.github/workflows/mech-web.yml` downloads Godot 4.8, runs the tests, exports the `Web` preset from
`export_presets.cfg` and publishes `build/web` with `actions/deploy-pages`.
The site rebuilds on every push to this branch; the workflow can also be run
manually from the Actions tab.

To produce the same bundle locally:

```bash
godot --headless --path . --export-release "Web"
```

Then serve `build/web/` with any static server, for example
`python3 -m http.server -d build/web`. In a browser, `user://` is a virtual
filesystem backed by IndexedDB, so presets persist per browser rather than per
machine.

## Controls

| Input | Action |
| --- | --- |
| Left mouse drag (outside the panel) | Orbit the camera |
| Right / middle mouse drag | Pan the look-at point |
| Mouse wheel / two-finger pinch | Zoom |
| Edit face / Face | Open the face editor and centre the camera on the head |
| Hands / Feet | Inspect gloves or footwear up close |
| Full body | Return to the whole character |
| `Ctrl+Z` | Undo |
| `Ctrl+Y` / `Ctrl+Shift+Z` | Redo |
| `Esc` | Release the mouse (and close popups) |
| `1` | Idle with breathing and a small shift in posture |
| `2` | Wave once |
| `3` | Walk in place |
| `4` | Jump and land |
| `5` | Crouch down and rise |
| `F` | Fight idle |
| `J` / `K` | Jab / cross |
| `L` / `U` | Hook / uppercut |
| `Z` / `X` / `C` | Low / mid / high side kick |
| `0` | Stop and stand still |

On a phone held upright, the controls move to tabs in a sheet below the
preview. The animations and the Face, Hands, Feet and Full body views are under
**Motion**.

Use the Animations panel or the number keys. The preview starts in idle.
Jump and wave play once, then return to the previous loop or standing pose.
The **Fight** buttons work with any outfit. Each strike plays once and
returns to **Fight Idle**. Select **Idle** or **Stop** to leave the stance.
Use the front view to compare the pivot, reach and height of each side kick.

![Low, mid and high side kicks](docs/side-kicks.webp)

[Compare the eight poses](docs/fight-poses.png) - [See the controls](docs/fight-controls.png)

## Directional 2D sprites

![One second of walking in all eight directions at 24 fps](docs/eight-directions.webp)

1. Dress your character and choose **Export 2D sprites** below **Randomize look**.
2. Choose **Walk only**, **Movement**, **Fight** or **All animations**. Start with
   96 × 96 pixels, 24 fps and the 20° raised view. The camera angle and framing
   stay fixed throughout the set, independent of the 3D preview.
3. Choose **Export ZIP**. When the render finishes, choose **Show ZIP in folder**
   on desktop or **Download ZIP** on the web. On desktop, choose a folder or use the default `user://`.
4. Extract each ZIP to a separate folder inside your Godot project. After the
   PNGs import, instance `character.tscn` or use `frames.tres` on an existing
   AnimatedSprite2D. Keep the files together. The scene already positions the
   character's ground point at the node origin.

**Output resolution** sets the size of each square frame, including transparent
padding. Choose a preset or select **Custom** to enter any whole number from
16 to 512 pixels. The dialog shows the PNG count and largest sheet dimensions
before export. Resolution and frame rate are independent.

The full set contains 13 actions in 8, 16 or 32 directions. Each walk loop includes
both footfalls. With eight directions at 24 fps it uses 24 frames per direction and 192 frames total.
The loop wraps directly to the first pose. One-shot actions include their final
pose and stop there. In your game, use `animation_finished` to return to idle
or fight idle.

For a Godot 2D movement vector with positive Y pointing down, use the following
on the parent of the exported Character. Keeping the current frame when turning
avoids restarting the stride.

```gdscript
const FACING := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
@onready var actor: AnimatedSprite2D = $Character
var facing := "s"

func show_motion(direction: Vector2) -> void:
    if direction.is_zero_approx():
        if actor.sprite_frames.has_animation("idle_" + facing):
            actor.play("idle_" + facing)
        else:
            actor.pause()
        return
    facing = FACING[posmod(roundi(direction.angle() / (PI / 4.0)), 8)]
    var frame := actor.frame
    var progress := actor.frame_progress
    var walking := actor.animation.begins_with("walk_")
    actor.play("walk_" + facing)
    if walking:
        actor.set_frame_and_progress(frame, progress)
```

Other engines can use the transparent PNGs and `animations.json`.
Directions start at south and rotate towards east. Sheets paginate both
time and direction to stay within 4096 × 4096. For zero-based direction
`d` and frame `f`, select the entry in `files` using
`floor(d / directions_per_sheet) * pages_per_bank + floor(f / frames_per_sheet)`.
Within a sheet, take the remainder of both divisions and read each direction's
block from left to right, then down. See [atlas.gd](addons/character_forge/atlas.gd)
for region selection. The ground anchor remains fixed across the whole set.

## Facial features

Choose **Edit face** in the sidebar or **Face** below the preview. Use the
arrows or dropdowns to try styles, then fine-tune them with the sliders.

| Feature | Styles | Adjustments |
| --- | --- | --- |
| Face | Classic, round, oval, square, heart | Jaw width and chin length |
| Eyes | Classic, round, almond, relaxed | Size, spacing, tilt and colour |
| Mouth | Smile, neutral, smirk, grin, laugh, frown, surprised | Width and height |
| Eyebrows | Soft, straight, arched, angled, worried, none | Height, thickness and tilt |

**Reset face** restores the default features and eye colour while keeping
the body, skin, hair and wardrobe. **Done** returns to the full-body view.
Save the look in a preset slot to reuse it. Older presets keep their saved
eye colour and use the classic face. The current face appears in both the
3D scene and every direction of a sprite export.

![Eight examples rendered in the face editor](docs/face-options.png)

## Body style and soldier kits

Use **Body style** near the top of the panel (under **Body** in portrait)
to switch between **Stylized** and **Semi-realistic**. Both styles share
the same face settings, wardrobe and animations. **Randomize look** keeps
the selected style. Older presets open in Stylized with no armour.

Under **Future soldier kits**, choose **Recon** for a Patrol uniform and
utility vest or **Siege** for a Vector suit with segmented plates and bracers.
Both equip a Sentinel helmet, Pulse gloves and Mag boots. A kit replaces
clothing, fit and dyes, removes the cape and takes one undo step.

Use **Armor** to change the armour separately from the outfit. **No armor**
removes the plates. Removing the helmet reveals the hair and beard again.

![Recon and Siege on both body styles](docs/future-soldiers.png)

### Enemy kits

Choose one of the five **Enemy kits** in Character Creator to equip the
complete outfit in a single undo step. Use **Hat** and **Armor** to swap
parts independently. In the studio the HP labels show the default health
of each Character Forge enemy preset.

![Five future soldier armour tiers](docs/enemy-kits.png)

[Character Forge](addons/character_forge/README.md#enemy-soldiers) can
generate all five as reusable scenes from [soldiers.json](addons/character_forge/soldiers.json).
The preset controls default health and speed for enemies. Equipping individual
pieces or dressing a player, ally or NPC leaves their stats unchanged.

## Wardrobe

On desktop, use the arrows to try the next or previous item, or open a list to pick a
specific style. Hats, outfits, capes, shoes, gloves, facial hair and glasses
are independent. **Randomize look** includes all seven choices. **Reset** restores the original hoodie.

* [20 new hats](docs/hats.png) include five helmets, five crowns and wreaths,
  five fantasy hats and five other styles. The baseball cap is still available.
* [20 new outfits](docs/wardrobe.png) include five robes, five dresses and
  gowns, five jackets and coats, and five adventure outfits.
* [Five capes](docs/capes.png) can be layered over any outfit. Drag to see
  the back. Choose **No cape** to remove the layer.
* **Shoes** adds [10 footwear styles](docs/footwear.png) alongside the
  original sneakers, including boots, sandals, slippers and sabatons.
* **Gloves** adds [10 hand styles](docs/gloves.png) including mittens,
  fingerless gloves, wraps and gauntlets. Choose **Bare hands** to remove them.
* **Beard** adds [10 facial hair styles](docs/facial-hair.png) including
  moustaches, sideburns and braided beards. Choose **Clean shaven** to reset.

Use **Hands** to inspect the right glove. This view stops active gestures and
movement so the hand stays in frame. **Feet** shows both shoes. Start a walk,
jump or crouch to return to the full body, or click **Full body**.

**Colours & fit** changes fabric, contrast, armour, hat, cape, shoe, glove and beard
colours independently. Some styles use the hat dye on plumes or gems. Use **Hem length** to
adjust a skirt or robe, or trouser length on outfits without a skirt. Robes
and dresses have fitted leggings. Sleeves adjust separately.

![Hat and outfit combinations](docs/wardrobe.png)

### Other controls

* **Body** - height, build (shoulder width / bulk) and head size.
* **Skin** - skin tone swatch row plus a fine-grained colour picker.
* **Hair** - six styles (bald, short, bob, long, ponytail, curly) and a colour
  picker with swatches.
* **Edit face** - [facial features](#facial-features). Glasses and beards are under **Wardrobe**.
* **Presets** - save the current look to slot A/B/C and load it again later.
  Presets live in `user://presets/` and survive editor restarts. Older
  presets with the cap accessory load it as a hat in the original top colour.
  Presets from before version 3 start with sneakers, bare hands and a clean
  shave. The initial beard colour comes from the saved hair colour.
* **Export character (.tscn)** - packs the generated avatar into a scene file
  under `user://` that can be placed in another project. **Show export in
  folder** opens its location. In a browser, the file downloads instead.

## Architecture

```
scenes/main.tscn              scene graph (root, avatar, camera rig, UI)
scripts/main.gd               environment, lights, stage, wiring
scripts/character.gd          proportions, joint pivots and animation library
scripts/avatar_motion.gd      joint animation and foot placement
scripts/avatar_details.gd     hairstyles, accessories, materials and clothing
scripts/face_geometry.gd      head profile, eye placement, brows and mouth
scripts/wardrobe_catalog.gd   stable style IDs, labels and camera clearance
scripts/wardrobe_parts.gd     shared mesh builders and dye materials
scripts/natural_face.gd       semi-realistic facial geometry
scripts/soldier_gear.gd       modular armour for both body styles
scripts/headwear.gd           helmets, crowns and hats
scripts/outfits.gd            fitted tops, sleeves, skirts and coat tails
scripts/capes.gd              pleated cape panels and shoulder details
scripts/footwear.gd           shoes on the feet and boot shafts on the shins
scripts/gloves.gd             hand geometry, glove panels and cuffs
scripts/facial_hair.gd        moustache, beard and sideburn curves
scripts/character_params.gd   plain-data container for all tweaks
scripts/mesh_factory.gd       elliptical profiles, tapered curves and primitive meshes
scripts/material_factory.gd   the handful of StandardMaterial3D looks
scripts/palettes.gd           curated colours used by the swatches + randomizer
scripts/camera_controller.gd  orbit / pan / zoom rig
scripts/creator_ui.gd         the creator panel
scripts/sprite_dialog.gd      sprite settings, progress and ZIP handoff
scripts/sprite_export.gd      character adapter for the shared Forge sprite baker
scripts/preset_store.gd       JSON preset persistence in user://
```

### How the avatar is built

* The head and garments use elliptical cross sections with independent width,
  depth and forward offset. Brows and mouths follow the head surface as the
  jaw changes. Tapered curves shape the hair and trim.
* The eyes share a blink pivot. The irises, pupils and catchlights are separate
  pieces, so changing eye colour preserves the highlights.
* Height and head size adjust joint positions and scales. Each arm and leg keeps
  its joint nodes when the user changes sleeve or trouser length.
* The hairstyles adapt to open crowns and closed hats. Colour changes
  update shared materials without regenerating meshes.
* Robes, dresses and long coats have a front pleat that opens as the kicking
  knee rises and closes on recovery. The trim moves with the fabric.
* Cape clasps stay on the shoulders while the train swings from the nape.
  The cape fits over the hem, with the hood and puffed sleeves tucked away.
  These movements use animation tracks and blend shapes. Export a fresh
  character scene to update an older rig.

![Cape fit and front pleats during low, mid and high kicks](docs/garment-motion.png)

### Animation

![Idle, walk, crouch and jump](docs/animation-preview.webp)

The rig scales with the character. Its hip pivot drives both leg chains and
the chest, which carries the arms, neck and head. During clip construction,
a two-link leg solver computes thigh, knee and ankle rotations from foot
targets. The resulting tracks are ordinary Godot animations and remain
valid when the creator rebuilds clothing or changes body proportions.

Call `play_animation("walk")` on the creator's character node to start a
loop. Jump, wave and crouch are one-shots: they play once, then return to the
previous clip, or to idle/stop if none was playing. Crouch lowers, pauses
briefly, rises and returns upright. Use `stop_animation()` for the neutral
pose. The optional second argument to `play_animation` suspends blinking while
the clip plays.

Exported scenes start in the neutral pose and include all 13 clips on a
child `AnimationPlayer`. To play a walk and jump from a script on the exported
root, use the built-in player directly.

```gdscript
func _ready() -> void:
    $AnimationPlayer.play("walk")

func jump() -> void:
    $AnimationPlayer.play("jump", 0.12)
    $AnimationPlayer.queue("walk")
```

The fight clips are `fight_idle`, `jab`, `cross`, `hook`, `uppercut`,
`low_kick`, `mid_kick` and `high_kick`. On exported scenes, queue
`fight_idle` to reproduce the preview's automatic recovery.

```gdscript
func strike(clip: StringName) -> void:
    $AnimationPlayer.play(clip, 0.075)
    $AnimationPlayer.queue("fight_idle")
```

These clips provide animation only. Your game controls hit detection,
damage and movement. Walk cycles in place. Move the character root with your game controller.
Jump supplies visual lift on the hips. If your physics controller also moves
the root vertically, account for that lift before using both together.

After importing the project, run the headless checks. The final command needs
a graphical renderer and exercises the full sprite export.

```bash
godot --headless --script res://tests/body_style_test.gd
godot --headless --script res://tests/avatar_motion_test.gd
godot --headless --script res://tests/wardrobe_test.gd
godot --headless --script res://tests/face_features_test.gd
godot --headless --script res://tests/sprite_export_test.gd
godot --script res://tests/sprite_export_test.gd -- --full
```

### Data flow

`CreatorUI` owns a `CharacterParams` instance. Every slider, swatch or option
mutates it and forwards it to `Character.set_params()`, which queues the update for the next frame. `Character._process()` performs one
rebuild per frame at most, which keeps dragging sliders smooth.

## Design notes

* **No external assets.** Everything is generated from primitives; the
  project is portable and tiny.
* **Deterministic structure.** Bone-free: each limb is a node hierarchy of
  meshes, so clothing and accessories follow the same transforms. The same
  hierarchy is the animation rig - clips are node transforms, not skinned
  meshes.
* **User data.** Presets and exported scenes go to `user://`, never into the
  project directory, so builds stay read-only.

## Possible next steps

* Add hairstyles in `avatar_details.gd` and update the style options and palettes.
* Swap the node-transform rig for a `Skeleton3D` with per-vertex skin weights
  if smooth elbow and knee bending is needed.
