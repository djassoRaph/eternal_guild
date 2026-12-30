# assets/characters/custom/

The pipeline's **characters** (Epic 25 demo cast, Epic 26 full cast): one rigged
`<asset_id>.glb` per character, exported as **glTF Binary** with its armature and animations.

- **Routes:**
  - **RL** (realistic; the demo cast's route since 2026-10-04, R-1; Story 25.31 built the whole
    human cast on it: `g1_player_real.glb`, `g12_bartender_real.glb`, `g13_quest_dealer_real.glb`,
    `g19_{farmer,local,traveller,guard,merchant,old_woman}_real.glb`,
    `g{2..7}_{fighter,rogue,mage,healer,barbarian,ranger}_real.glb`): an adult body built from one of
    two bases, REAL-1 (men, `<art>/blender/realistic_base.blend`) or REAL-2 (women,
    `realistic_base_w.blend`), which keep KayKit's skeleton (all 41 joints) with the rest pose
    re-proportioned and the 76 KayKit clips retargeted. One skinned `<Role>_Body` (≤ 3 surfaces: a
    head projected from the picked concept sheet and a painted body atlas, ≤ 2 textures at ≤ 1024²),
    props as separate nodes on their slots (carried ones hidden by the game, R-9), plus the role's
    own clips; ≤ 10,000 tris with props. The pipeline is `tools/blender/realistic/` (its `README.md`
    lists the chain and each character's steps); the character spec is 08 §1.
  - **AN** (anime; 2026-09-26 to 2026-10-04, Story 25.30): an SD anime body from the shared base
    `<art>/blender/anime_base.blend` (`tools/blender/anime/`, whose generic chain route RL runs).
    Only the Quest Dealer was built on it: `g13_quest_dealer_anime.glb` and its face-seam
    re-export `g13_quest_dealer_anime_v2.glb`, now her realistic body's fallback.
  - **RS**: a new inked mesh bound to the existing KayKit rig (25.9's `healer.glb` / `ranger.glb`,
    25.13's `g12_bartender.glb` / `g13_quest_dealer.glb`, 25.14's `townsfolk_*.glb`). *(Retired
    2026-09-26; since Story 25.31 these files are fallback bodies only.)*
  - **Spellcast** (2026-12): a mesh from Spellcast3D with a rig fitted inside: Tamsin
    (`g28_seamstress_real.glb`) and the player, the old soldier (`g1_player_soldier_real.glb`, 2026-12-26;
    scripts in `<art>/spellcast/old_soldier/`). One surface, about 19,500 tris; no IK controls. The player
    before him, `g1_player_real.glb` (RL), stays to go back (`data/characters/player.json` `_note`).
    The Bartender too (`g12_bartender_painted_real.glb`, 2026-12-26; scripts in `<art>/spellcast/bartender/`);
    `g12_bartender_real.glb` (RL) stays to go back (`data/characters/staff.json` `_note`). And the Quest
    Dealer (`g13_quest_dealer_painted_real.glb`, 2026-12-26, her second painted body; scripts in
    `<art>/spellcast/quest_dealer/` `paint2/` and `skeleton2/`, the first one in `first_body_in_game/`);
    `g13_quest_dealer_real.glb` (RL) stays to go back (the same `_note`). And the Fighter
    (`g2_fighter_painted_real.glb`, 2026-12-27, the first class body; scripts in `<art>/spellcast/fighter/`);
    `g2_fighter_real.glb` (RL) stays to go back (`EPIC_PROGRESS.md` says how). And the Rogue
    (`g3_rogue_painted_real.glb`, 2026-12-27, real fingers and a ponytail that swings; scripts in
    `<art>/spellcast/rogue/`); `g3_rogue_real.glb` (RL) stays to go back (the same place).
    And the Healer, the Barbarian and the Ranger (`g5_healer_painted_real.glb`, `g6_barbarian_painted_real.glb`,
    `g7_ranger_painted_real.glb`, 2026-12-27; scripts in `<art>/spellcast/_next_four/`), the same way back.
    And the Mage (`g4_mage_painted_real.glb`, 2026-12-27; scripts in `<art>/spellcast/mage/`): `g4_mage_real.glb` stays.
    And the six townsfolk (`g19_{farmer,local,traveller,guard,merchant,old_woman}_painted_real.glb`, 2026-12-28; scripts in
    `<art>/spellcast/_villagers/`): the `g19_*_real.glb` stay. Their paint sheets are webp (a third of the PNG's size).
    And Tamsin again (`g28_seamstress_painted_real.glb`, 2026-12-30, from her new portrait, loose hair that stirs; scripts in `<art>/spellcast/tamsin/` and
    `_next_four/`): the first one above stays (`seamstress_rules.gd` says how to go back).
    And the Cat (`g11_the_cat_painted_real.glb`, 2026-12-28, her own 38 bones and nine clips; scripts in `<art>/spellcast/cat/`): `g11_the_cat.glb` stays.
    Den Fa too (`g9_den_fa_painted_real.glb`, 2026-12-27): this skeleton at his own height, plus the 16 bones
    of his golden wings (`<art>/spellcast/den_fa/game/`); `g9_den_fa_real_v8.glb` stays to go back.
    The hired wear the guild's red neckerchief made for their own body, `guild_scarf_<class>.glb`, all painted
    with `guild_scarf.png` (`townsfolk.json` `mark_scarf`; made by `<art>/spellcast/_guild_scarf/run.sh`).
  - **Custom armature**: only where KayKit proportions don't fit (the Cat, and Den Fa until 2026-12-27; restyled in
    Story 25.32).
- **Rules:** the build contract in `documentation/design/08_ASSET_PROMPT_PACK.md` §1 applies
  (units, origin, roughness, budgets). Reference the file from JSON (e.g. `model_path` in
  `data/characters/classes.json`), never with `preload()`; keep a fallback (MOD-3 / MOD-6).
  The failsafe suite checks that every path referenced from `data/` exists.
- **The look is applied at load, not imported.** An entry with `"look": "realistic"` (or
  `"anime"`, the same path) in its data gets `scripts/game/anime_look.gd` `apply(model)` on its own
  body: each imported material gets one shared toon copy (the preset in `game_config.json` ›
  `anime_look_preset`; `approved`: toon diffuse, specular off, metallic 0, `TOON_BAND` 0.12) set as
  a surface override, with the shared outline `assets/characters/materials/anime_outline.tres` as
  its `next_pass` (unshaded, front-face culled, ink (0.17, 0.09, 0.12), grow 0.011 in `approved`;
  the cast's thicker ink is picked with the preset in Story 25.23's light). An emissive PROP
  material (the Healer's crystal) keeps its glow at roughness 0 with no outline; a body material
  never emits. Imported materials are never edited, and a fallback body keeps its imported look. In
  Blender the Principled BSDF's Alpha stays unlinked at 1.0 and backface culling is off, so the GLB
  is opaque and double-sided. Import keys: each extracted `.png.import` takes `compress/mode=0`,
  `mipmaps/generate=true` and `detect_3d/compress_to=0`; the `.glb.import` takes
  `meshes/generate_lods=false` and the role's loops.
- **Bodies swap by data path, with a fallback.** Every entry names its body with `model_path` and
  keeps a `fallback_model_path` (`data/characters/player.json`, `staff.json`, `townsfolk.json`,
  `classes.json`; 08 §1 "Data" lists the fields); staff `body` numbers apply only when the entry's
  own body loads (a fallback uses the script constants). Example: `staff.json`
  `desk_manager.variants.silver_elf` has `model_path` → `g13_quest_dealer_painted_real.glb` and
  `fallback_model_path` → `g13_quest_dealer_anime_v2.glb`; the anime and the 25.13 KayKit
  `g13_quest_dealer.glb` stay here (with their `.import` and PNGs). Repoint a fallback before ever
  removing its file. After the Kickstarter a paid artist's body goes in by changing `model_path` to
  its new file: never overwrite an existing GLB, export to a new name (08 §6.4).
- **Before it counts as done:** LookDev quick check (`scenes/dev/LookDev.tscn`), the in-scene
  check, then `09_ASSET_INVENTORY.md` → `in game` and an 08 §8 log row.
- Props, buildings and landmarks go in `assets/environment/custom/` instead.
