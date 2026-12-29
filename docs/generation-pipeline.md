# Shared generation pipeline (proposal)

Status: proposal, awaiting sign-off on phases. No code moves in this document.
Licence decision on external tools (for example Marmor, GPL-3.0-or-later): deferred.

## Current state (branch head 985ee91)

| Generator | Main files | Approx. lines | How it animates |
| --- | --- | --- | --- |
| Mech | `scripts/mech/` (mech.gd, mech_chassis.gd, mech_equipment.gd, mech_params.gd, studio.gd, export and sprite dialogs) | ~2,600 | Rigged GLB (`assets/mech/industrial_mech_rigged.glb`) with an AnimationPlayer. Clips are derived at runtime. |
| Creature | `scripts/creature/` (quadruped.gd, definition.gd, asset_export.gd, sprite_baker.gd, studio.gd, fur/) | ~4,200 | Procedural meshes. Motion is computed in code (`_process`, `_animate_pose`) with `sample_export_pose` for export. About 40 named clips. |
| Alien | `scripts/alien/` (alien.gd, design.gd, tissue.gd, sprite_baker.gd, studio.gd) | ~1,200 | Procedural. Three clips (Idle 3.2 s, Travel 1.2 s, Strike 0.95 s). Own `export_glb`. |
| Character | `scripts/character*.gd`, `scripts/avatar_*.gd`, `scripts/outfits.gd` and others, plus `addons/character_forge/` | larger | Layered parts on a rig (`_details.group`). Own `play_animation`, `export_copy`. The addon has its own sprite baker and generator. |

Facts that shape the design:

- The four generators do not share an animation model. Mech uses an AnimationPlayer. Creature and alien compute poses in code. A shared contract must therefore sample poses at a time (`sample_export_pose(clip, t)`) rather than assume an AnimationPlayer exists.
- Clip names overlap only partly. Mech: Idle, Walk, Jump, Punch, Shoot, Duck, Walk and Shoot. Alien: Idle, Travel, Strike. Creature: about 40. Character: its own set.
- Export exists four times: mech_asset_export, creature asset_export, alien export_glb, character export_copy. Sprite baking exists three times (mech, creature, alien) plus the addon.
- Params exist four times (MechParams, creature definition, alien design, CharacterParams). Mech and creature both have a randomize-from-seed path. The request to randomize without seed selection is already implemented for mech and needs carrying over.

## Proposed shared contract

1. **Params base** (`scripts/common/generator_params.gd`): holds the value dictionary, RANGES, STYLE_OPTIONS, presets, a no-seed randomize that still records its seed internally, and save and load slots. Each generator subclasses it and supplies only its own ranges and presets.
2. **Builder interface**: `rebuild(params)`, `export_duration(clip)`, `sample_export_pose(clip, seconds)`, `play_motion(clip)`, and a `returned_to_base` signal. Procedural builders implement the same calls. The AnimationPlayer is optional.
3. **Clip registry** (per generator): name, length, loop flag, and the bones it needs. The mech already has this in CLIPS, CLIP_LENGTHS and LOOP_CLIPS. It becomes a shared shape.
4. **One exporter** (`scripts/common/model_export.gd`): samples any builder's clips into GLB, and bakes sprite sheets from the same sampler. The four current exporters become thin adapters.
5. **One studio shell** for the controls: randomize, presets, clip picker and export. This includes the mobile-readable control sizing already requested for the mech. Each generator supplies its panels.

## Phases

- **Phase 1 (contract, no behaviour change)**: add `generator_params.gd`, the builder interface and the common exporter. Migrate the mech first, since it already has the closest shape. Gate: `tests/mech_generation_test.gd` stays at 0 failures, and the exported GLB and clip lengths match the current ones.
- **Phase 2 (alien)**: three clips and its own `export_glb`. Smallest procedural migration. Gate: the alien export produces the same clip list and durations.
- **Phase 3 (creature)**: the largest. Migrate in slices (params, then exporter, then clips in groups). Gate: sprite and GLB output unchanged for a fixed set of seeds.
- **Phase 4 (character and addon)**: decide whether `addons/character_forge` stays a separate addon that uses the shared exporter, or merges. This needs your call.
- **Phase 5 (studio shell)**: one shared UI shell with mobile-sized controls for all four.

## Risks

- Creature motion lives in `_process`. Its sampler must reproduce the in-game pose exactly, or exports will drift from the preview. Phase 3 needs a fixed-seed comparison before anything is removed.
- The mech depends on the GLB's own clips and a `Conversion` clip added on the remote. Phase 1 must keep those names stable.
- Each migration changes output. Every phase needs a golden check (clip lengths, bone counts and a fixed-seed export), not just a load test.

## Decisions needed

1. Approve Phase 1 (mech as the first migration target).
2. Character: keep `addons/character_forge` separate or fold it into the shared pipeline?
3. External tools such as Marmor: stay deferred until the repo licence is set.
