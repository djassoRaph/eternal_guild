# Eternal Guild — Asset Inventory (master list)

*v1, 2026-09-24. Every visual asset the game uses today, plus what the design docs plan.*

**Goal (Raphael, 2026-09-24):** remake **all** of the game's assets in the locked inked style
(`08_ASSET_PROMPT_PACK.md` §1), replacing the stock KayKit models. Since 2026-09-26 the characters are
anime instead (route AN). Since 2026-10-04 the characters are realistic (route RL;
sprint-change-proposal-2026-10-04.md): §0 item 4, §5 and the character spec in `08` §1, all
rewritten by Story 25.31, which built the human cast. This file is the checklist.
The *how* (image pipeline, Blender prompts, atlas remap, export, Godot check) lives in `08`.

**How to use it:** one row per asset. When an asset moves, update its **Status** here in the same
commit. Status values:

| Status | Meaning |
|---|---|
| `stock` | still the original KayKit (or other stock) file |
| `concept` | concept image picked in `<art>/picked/` |
| `modelled` | built in Blender (`<art>/blender/<id>.blend`), not exported yet |
| `exported` | `.gltf` written to `assets/environment/custom/` |
| `in game` | swapped into the scene/script and passed the Stage D check (08 §6.5) |
| `planned` | the docs want it, nothing exists yet |
| `replaced` | a stock file no longer used where this row says; its replacement is `in game` (the file stays on disk) |

`<art>` = `F:/GAME I AM MAKING/eternal_guild_art`. "Used in" short names: **tavern** =
`scenes/MainTavern.tscn`, **exterior** = `scenes/world/ExteriorWorld.tscn`, **hexworld** =
`scenes/world/HexagoneWorld.tscn`, **map-gen** = `scripts/world/HexMapGenerator.gd`, **patrons** =
`scripts/npcs/RealisticPatron.gd` + `scenes/npcs/RealisticPatron.tscn`, **player** =
`scenes/player/Player.tscn`. Counts come from a scan of every `.tscn`, `.gd` and `.tres` on
2026-09-24.

---

## 0. The size of the job (read this first)

| | Count |
|---|---|
| Model files in `assets/` | 187 |
| …actually used by the game | **106** (89 before Story 25.29) |
| …on disk but unused (don't remake these unless the game starts using them) | 81 (98 before Story 25.29) |
| 2D portraits in use | 11 images (+ 3 P9 dialogue portraits rendered in engine, Story 25.17) |
| Planned assets from the design docs | see §7 |

*(Corrected 2026-09-24, Story 25.1: `Chair 3.obj` ×3 and `Chair 5.obj` ×2 are placed in MainTavern
but were first counted as unused, so used is 89, not 87, and unused is 98, not 100.)*

*(Story 25.29, 2026-09-25: the exterior village and forest put 17 more KayKit files into use: `building_home_B_blue`; `rock_single_D`, `rock_single_E`, `tree_single_A_cut`, `tree_single_B_cut`; and the props `bucket_empty`, `crate_B_small`, `crate_long_A`, `crate_open`, `ladder`, `pallet`, `resource_lumber`, `resource_stone`, `sack`, `target`, `weaponrack`, `wheelbarrow`. Counted by script from the ExteriorWorld diff. The per-section "used" counts in §1–§3 are pre-25.29.)*

At roughly one evening per 3D asset, 89 models is many months. Four things make it survivable:

1. **Kits, not singles.** Remake the hex tiles as one kit and the tavern furniture as one kit:
   shared proportions, bevels and atlas swatches. The second piece of a kit is much faster than the
   first.
2. **One base shape, several variants.** For example `trees_A_small / medium / large` are one tree
   scaled three ways, and `mountain_B`, `mountain_B_grass`, `mountain_B_grass_trees` are one mountain
   with toppings. §3 groups them, and that cuts the real count a lot.
3. **2D comes from the image pipeline.** Portraits, tarot cards, icons and UI art don't need Blender
   at all. The n8n pipeline makes them directly, so they're the cheapest part.
4. **Characters: route RL, realistic bodies on the KayKit skeleton.** Since the realistic correct
   course (2026-10-04, R-1; it reversed the 2026-09-26 anime route AN) the human cast is realistic:
   adult bodies of about 7–7.5 heads, gritty cel shading with ink outlines applied at load, a muted
   earthy palette, faces projected from each character's picked concept sheet, every visible part
   built in Blender. Each body starts from one of two bases, `<art>/blender/realistic_base.blend`
   (REAL-1, men, 1.86 m) or `realistic_base_w.blend` (REAL-2, women, 1.70 m): KayKit's own skeleton
   (all 41 joints) with its rest pose re-proportioned and the 76 KayKit clips retargeted, so nothing
   is rigged or animated from scratch. **Done 2026-10-04 (Story 25.31): all 15 human bodies** (the
   player, the Bartender, the Quest Dealer, the six townsfolk, the six class bodies). The scripts are
   versioned in `tools/blender/realistic/` (on route AN's chain in `tools/blender/anime/`); the
   character spec is in `08`; the route note is in §5. Den Fa and the Cat keep their own rigs and are
   restyled in Story 25.32.

**Order (waves).** Each wave finishes before the next starts, so the game always looks consistent
in at least one place:

| Wave | What | Why this order |
|---|---|---|
| 1 | Batch 1 from `08` §3: D1, B6, A1+A2, B1, B2 + stools, D2 | Proves the pipeline; includes the pillar |
| 2 | The tavern interior (§1) | The main screen the player stares at |
| 3 | The world-map kit (§3) + landmarks (§4) | Second screen; biggest set, most variants |
| 4 | The exterior world (§2) | Smaller; reuses map-kit pieces (rocks, trees, buildings) |
| 5 | Characters (§5) | Hardest; do it once the style is proven everywhere else |
| 2D | Portraits, tarot, icons, UI (§6) | In parallel with any wave, through n8n |

---

## 1. Tavern interior — `scenes/MainTavern.tscn` (27 used + new pieces)

New pieces from `08` (Batch 1 and 2):

| Asset | Replaces | Status |
|---|---|---|
| B9 Tavern room shell (plank floor, full/window/doorway walls, 1.0 m knee wall, posts, beam) | the `Floor`, `FloorEntrance`, `WallNorth`/`East`/`South`/`West`, `IndoorNorthwall` grey boxes (hidden; their colliders stay) | `in game` (2026-09-24, Story 25.3: `custom/b9_*.gltf`, 28–376 tris a piece; far walls full height, near walls cut to knee height) |
| B10 Front door (timber frame + two swinging leaves) | the open gap in the south wall | `in game` (2026-09-24, Story 25.3: `custom/b10_*.gltf` + `scripts/game/front_door.gd`) |
| B6 Hourglass Pillar (stacked segments) | nothing (new centrepiece) | `in game` (2026-09-25, Story 25.4: `custom/b6_hourglass_pillar.gltf` 2,480 tris, placed ×1.4 at the round bar's centre; reveal stages 0–4, demo = 4 from `game_config.json`; solid, navmesh re-baked) |
| B2 Round bar (`bar_ring`, `bar_flap`) | `TavernCounterCircular`, `BarCounter` box (both removed) | `in game` (2026-12-26, redrawn in the portraits' pixel style, design 21: `custom/b2_round_bar_v2.glb` 11,176 tris, 6.8 m across, big flap and two swing doors that open by themselves (`scripts/game/round_bar.gd`); made by `tools/blender/round_bar/make_textures.py` + `build_bar.py`. Before: 2026-09-25, Story 25.6: `custom/b2_round_bar.gltf`, kept in the repo, 3,540 tris in `scenes/game/RoundBar.tscn`, 6.2 m across round the pillar; solid counter, flap at the back, 5 `serve_point`s for the Bartender) |
| `bar_stool` (with `seat_point`) | `stool` | `in game` (Story 25.6: `custom/b2_bar_stool.gltf`; since the tavern rebuild of 2026-11-29 `custom/t1_bar_stool.gltf` 132 tris, seat 0.72 with a footrest ring, in `scenes/game/BarStool.tscn`; 12 round the bar, seat markers in group `patron_seat`; since 2026-12-27 `custom/t1_bar_stool_v2.gltf`, see T1) |
| B1 Hearth (`hearth_stone`, `log_pile`, `andirons`) | `FireplaceBase` / `FireplaceBack` / `Mantel` boxes (removed) | `in game` (2026-09-25, Story 25.5: `custom/b1_hearth.gltf` 2,660 tris in `scenes/game/Hearth.tscn`; the fire's look follows the fireplace state (V2) and is dark at zero Comfort; Den Fa's `sit_point` on the stone seat; wood store under the seat shows the stock; `West_5` window panel swapped for a full wall behind the chimney) · rough-hewn restyle picked 2026-12-02 (`picked/B1_hearth_rough.png`), not modelled |
| B3 Recruitment Desk | `MissionDesk` box (removed) | `in game` (2026-12-26, redrawn in the portraits' pixel style: `custom/b3_guild_desk_v2.glb`, 3,470 tris, 1 texture, design A "corner stones", Claude's pick of three while Raphael was away (`picked/B3_desk_corner_stones.png`, views `B3_turn_desk_*`): rune-lit corner stones, the hourglass on the front, a cash chest, an open book, a bell, candles, scroll shelves; the stool and the quill in the ink pot are separate pieces; built by `tools/blender/quest_desk/`). Before it (2026-09-25, Story 25.7: `custom/b3_guild_desk.gltf` 458 tris in `scenes/game/GuildDesk.tscn`, facing the room; the Quest Dealer's `work_point` stool behind it, a `chronicle_point` for H5) · rough-hewn restyle picked 2026-12-02 (`picked/B3_guild_desk_rough.png`; the stool and quill must stay separate pieces), not modelled |
| B4 Mission Board | current 3 × 2 m board (removed) | `in game` (2026-09-25, Story 25.7: `custom/b4_mission_board.gltf` 1,180 tris in `scenes/game/GuildNoticeBoard.tscn`; one pinned notice per open contract, up to 8. The notices stand in for H8's contract scrolls until v1). **v2, 2026-12-30: the map table**, `custom/b4_map_table.glb` (3,374 tris, solid; one 2048 px sheet made from the quest desk's tiles and, since 2026-12-31, one 1536 px sheet cut from the approved drawing of the parchment, job `B4_quest_map_top_parchment`), built by script in `tools/blender/map_table/`; `notice_01..08` are red wax seals on the parchment; its dark walnut rim frames the World Map screen. The old board's file is still in the folder |
| B5 Wall of the Fallen + plaque | Codex list (Epic 18/19) | `placeholder in game` (Story 19.3, 2026-12-03), swap at `data/legacy/memorial.json` `wall.plaque_scenes` / `header_scene`; art `planned` (Batch 2) |
| Back shelf + keg rack (B12) + tinted kegs (H2) | old B2 parts, `Keg` | `in game` (2026-12-26, redrawn to match the counter: `custom/b12_back_bar_v2.glb` 8,805 tris, two stepped tops, bottles, shelves, two kegs at the back; same scripts as B2. Before: Story 25.6: `custom/b12_back_bar.gltf`, kept in the repo, 2,558 tris, a round island round the pillar's base inside the bar, bottles on two tiers, beer and mead kegs with taps) |
| B7 Stairs to the quarters + bed | `stairs_wood_decorated` | `placeholder` (2026-11-29, the tavern rebuild: scripted stairs on the guild dais up to a door in the west wall, in `scenes/game/GuildDais.tscn` from `tools/tavern/make_guild_dais.py`; the quarters and the bed are still `planned`) |
| B8 Infirmary cot | nothing | `planned` (backlog) |
| T1 tavern seating (the tavern rebuild, 2026-11-29, layout C2; Raphael: "rework the tavern chairs and stools ... a clean slate"): `t1_chair` 144 tris, `t1_armchair` 144, `t1_fireside_bench` 324 (curved, 3 seats), `t1_low_stool` 64, `t1_round_table` 92 | the stock tables, chairs, benches and stools | `in game` (2026-11-29: `custom/t1_*.gltf` from `tools/tavern/export_tavern_seating.py` (`<art>/blender/tavern_seating_t1.blend`), wrapped in `scenes/game/tavern/*.tscn` with their seat markers (`seat_height` 0.45); 8 round tables with 3 chairs each fanned toward the stage, 2 benches and 2 armchairs round the hearth; the tables' colliders sit on physics layer 3, which the player hits and the patrons don't; **the table, chair and bar stool redrawn 2026-12-27** (drawing `T1_seating_oak`, Raphael: "keep style 1 for now"): `custom/t1_round_table_v2.gltf` 252 tris, `t1_chair_v2.gltf` 210, `t1_bar_stool_v2.gltf` 244, one shared sheet `t1_seating_atlas.png`, from `tools/blender/seating/`; same sizes, seats and colliders; the armchairs, benches and low stool are still the 2026-11-29 ones) |
| The entrance corner (2026-12-26, Raphael: "Plants and table"): `EntrancePlanter.tscn`, `PlantStand.tscn`, a door rug, a ninth `t1_round_table` with 2 chairs | an empty dark corner | `in game`: boxes built in the scenes; plants `nature_kit/Fern_1` and `Plant_1_Big` (Quaternius, CC0); two standing lanterns from `hall_look.gd` |
| The guild dais (the back 5 m of the hall, 0.6 m up, with steps, a railing, the stairs up to the guildmaster's room and a chained cellar trapdoor) | the partition, `IndoorNorthwall`, the barriers | `placeholder` (2026-11-29: scripted boxes with the inked planks, `scenes/game/GuildDais.tscn` from `tools/tavern/make_guild_dais.py`; the desk, the board, the memorial and the lectern stand on it) |
| The bard's stage (a round platform on the west wall, a step ring, a red curtain, the bard's mark) | nothing | `placeholder` (2026-11-29: scripted cylinders and pleats, `scenes/game/BardStage.tscn` from `tools/tavern/make_bard_stage.py`; its `BardMark` is the bard's perform point) |
| The inked plank floor (2 m tile, ink joints and nail heads) | the hall's procedural planks | `in game` (2026-11-29: `assets/environment/hall/planks_ink_2m.png`, approved "Much better", drawn by `hall_floor.gdshader` with the Prior stone ring, the hearth's flagstones and the compass rose) |
| Table candles, left tankards, the hearth rug | nothing | `placeholder` (2026-11-29: code-made in `scripts/game/hall_dressing.gd`: a candle on every round table, a tankard on every third, a flat-coloured oval rug in the fireside arc) |
| Dragon Eye Book (Codex set-piece, B15 + U12) | placeholders | `placeholder` in game (2026-11-01, Stories 18.1/18.5): the book UI's spread is drawn in code (swap at `data/config/codex_book.json` `spread`, + `spread_margins`, `pages`); the hall book is `scenes/game/CodexLectern.tscn`'s simple meshes (a tome on a book rest on `TrunkLargeA`, a pulsing teal eye; swap the body at `codex_book.json` `lectern_body`). Art: Story 25.19 (parked), UI skin 25.20. **Concept picked 2026-11-28** (n8n `B15_dragon_eye_book`, Nano Banana 2.1, `<art>/picked/B15_dragon_eye_book.png`): a closed emerald-leather grimoire with raised spine bands, brass corners and clasp, a raised gold ring and a gold line-drawn dragon around a glassy green eye with a sharp black slit pupil; the reference for the 3D book (not built yet) |

Stock models in use today:

| Asset (stock file) | Folder | Notes | Status |
|---|---|---|---|
| `TavernCounterCircular` | furniture | local-only file; replaced by B2 (Story 25.6), no longer used by MainTavern | `replaced` |
| `table` | furniture | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `bench` | furniture | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `Chair 3` | furniture | ×3 under `Furniture/Chairs`; source unknown (§9) | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `Chair 5` | furniture | ×2 under `Furniture/Chairs`; source unknown (§9) | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `barrel` | furniture | also used in exterior | `stock` (outside only: the tavern rebuild of 2026-11-29 took the hall's barrels out) |
| `table_long_tablecloth_decorated_A` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `table_medium_tablecloth` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `table_small` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `table_small_decorated_A` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `stool` | decorations | becomes `bar_stool` | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `stairs_wood_decorated` | decorations | see B7 | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `wall_doorway_door` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `pillar_decorated` | decorations | a structural column, not the Hourglass Pillar | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `barrier` | decorations | | `replaced` (removed from MainTavern by the tavern rebuild, 2026-11-29: the T1 seating and the guild dais took over) |
| `barrier_colum_half` | decorations | | `stock` |
| `torch_mounted` | decorations | | `stock` |
| `candle_thin_lit` | decorations | | `stock` |
| `banner_shield_red` | decorations | | `stock` |
| `keg` | decorations | kit with `keg_decorated`, `barrel_small` | `stock` |
| `keg_decorated` | decorations | | `stock` |
| `barrel_small` | decorations | | `stock` |
| `trunk_large_A` | decorations | | `stock` |
| `bottle_B_green` | decorations | small prop kit: bottle, plate, coins, key | `stock` |
| `plate` | decorations | | `stock` |
| `coin_stack_medium` | decorations | | `stock` |
| `key` | decorations | | `stock` |

Interior kits to build: **tables & seating** (4 tables, bench, stool), **barrels & kegs** (4),
**small props** (bottle, plate, coins, key, candle), **wall pieces** (doorway, torch, banner,
barrier ×2, column).

---

## 2. Exterior world — `scenes/world/ExteriorWorld.tscn` (42 files used, 2026-12-01)

*Rows corrected 2026-12-01: since Story 25.35 (2026-11-04) the town and the forest are the two
Quaternius kits (CC0), so the KayKit buildings and trees are `replaced` here (the map still uses
them, §3). The town v2 items are in §2.1; how each is built is in `11_TOWN_LAYOUT_PLAN.md` §9.*

| Asset (stock file) | Folder | Notes | Status |
|---|---|---|---|
| A1 The Guild Tavern (walkable) | — | replaces `building_tavern_blue` ×3 | `in game` (2026-09-25, Story 25.8: `custom/a1_guild_tavern.gltf`; 2026-11-05, Story 25.36: rebuilt from the kit, 88k tris; solid, door faces the camera side) |
| A3 Yard dressing: firewood, lantern post, hitching rail, farm plots | — | backlog in `08` | `planned` (KayKit placeholders placed in Story 25.29: firewood, wheelbarrow, sacks, bucket by the plots) |
| A6 The hill, path and town bridge | — | terrain + path + stream + bridge | `in game` (2026-09-25, Story 25.29: `custom/a6_exterior_terrain.gltf` 16,232 tris with a trimesh collider; `custom/a6_bridge.gltf` 840 tris; 2026-11-04: the street ribbons `custom/a6_town_streets.gltf`; **v2 2026-12-03:** the 270 x 200 m terrain (107k tris, its own collider), the cobbled, dirt and track ribbons, `custom/a6_bridge_main.gltf` on the tavern road, `village_kit/S_millbridge` (three arches and the mill's platform, 4.3k tris), `custom/a6_farm_fields.gltf` (fields, crops, walls, fences, hedges); **2026-12-24:** the tavern's terrace `custom/a6_terrace.gltf` (dry-stone wall, 16 steps, colliders; `tools/exterior/terrace.py`), the ground painted by vertex colours) |
| E11 Village (Story 25.35) | village_kit | 16 houses on a street grid (H01, H08, H11 of the 12 variants), roofs in many colours | `in game` (2026-11-04) |
| E7 / E19 / E20 / E21 Smithy, pottery, watermill, fountain | village_kit | `S_smithy`, `S_pottery`, `S_millhouse` (2026-12-03, made from `S_watermill` for the mill bridge: no trough, a bigger wheel turned by `water_wheel.gd`; `S_watermill` is only its source now), `S_fountain_v2` (2026-12-30, drawn first, his pick "C for fountain": stone pillar, one pipe, a trough for the animals; 1,794 tris, one 256 px sheet `e21_fountain_atlas.png`, moving water by `fountain_water.gd` + `fountain_water.gdshader`; made by `tools/blender/fountain/`; the first `S_fountain` is no longer placed, the town planner still reads its size) | `in game` (2026-11-04; the mill house 2026-12-03; the redrawn fountain 2026-12-30) |
| E29 and the farms | village_kit | `S_barn`, `S_cartshed`, `S_hopyard`, `S_garden`, `S_haybale`, `P_wagon` (`export_farm.py`) | `in game` (2026-12-03) |
| Houses H01–H12 | village_kit | rough-baked, 17k–88k tris each; 9 variants not placed yet | `exported` (3 `in game`) |
| Forest | town_kit, nature_kit | our own firs, round trees, apple trees, bushes and stones since 2026-12-24; the nature kit keeps the ferns and dead trees; 625 pieces inside the walls, 327 outside | `in game` (2026-11-04; 2026-12-24) |
| `building_tavern_blue` | hexagons/blue | replaced by A1 | `replaced` (2026-09-25; file kept on disk) |
| `building_blacksmith_blue`, `building_home_A_blue`, `building_market_blue`, `building_watermill_blue`, `building_well_blue` | hexagons/blue | the map still uses the first four | `replaced` here (2026-11-04, Story 25.35) |
| `rock_single_A/B`, `tree_single_A/B` | hexagons/nature | shared with the map kit | `replaced` here by the nature kit (2026-11-04) |
| `barrel`, `crate_A_big`, `crate_open`, `tent`, `sack`, `wheelbarrow`, `bucket_empty`, `resource_lumber` | hexagons/props | street life and the tavern yard | `stock` |
| `barrel` | furniture | by the tavern (the hall's went with the 2026-11-29 rebuild) | `stock` |

Note (answered 2026-11-04, T-1): the exterior has its own full-size buildings, the Quaternius kit,
not the map's KayKit pieces scaled up.

### 2.1 Town v2 (planned 2026-12-01, `11_TOWN_LAYOUT_PLAN.md` §9)

IDs from the BMAD asset catalogue; new ones from E23. Route: **Py** = a Python script writes it
(no Blender), **Kit** = Quaternius pieces assembled by a `tools/blender/village_kit/` script,
**Prim** = scripted primitives (`qprops` style), **GD** = Godot-side (shader, particles, MultiMesh).

| ID | Asset | Route | Status |
|---|---|---|---|
| A6 v2 | Terrain v2 (plateau, valley, Ruin Ridge, Church Hill, airship bluff, waterfall cliff, river bed) + road ribbons (cobble, dirt, track) | Py | `planned` |
| A6b | Stone arch bridge on the tavern road | Kit + Prim | `planned` |
| E1 | Cemetery walls + gate (the gravestones are Epic 19's) | Kit | `concept` + placeholder in game (2026-12-04: `picked/E1_cemetery_rough.png`; Story 19.2 builds a box wall with a gate gap, box gravestones (E2) and earth mounds (E3); swap at `data/legacy/memorial.json` `cemetery.border_scene` / `stone_scenes` / `mound_scene` and `lore_graves.json` `body`) |
| E5 | Church + bell tower | Kit (concept first) | `planned` |
| E10 | Notice board on the square | Prim | `planned` |
| E13 | The hop yard's four growth states: bare, shoots, half, ripe (`12_FARM_AND_BREWING.md` §4) | Prim (`qfarm.hopyard(stage=n)`, the plants layer) | `planned` |
| E44 | Crop clumps for the town's fields (static) | Prim + GD | `planned` |
| E14 | The guild's hop yard + kitchen garden (+ hay bales) | Prim + Kit (`qfarm.py`, refined 2026-12-01: kit wood and fence; built and rendered in a scratch Blender scene, `11_town/11_town_qfarm.jpg`; not saved, not exported) | `planned` |
| E16 | Orchards | GD (nature kit trees, scaled and tinted) | `planned` |
| E17 | Town gate + toll post | Kit | `planned` |
| E22 / C15 | Airship port (mooring mast, stone landing quay, gangway) + the airship | Kit + Prim (`qport.py`, written out by `export_airship.py`; concept `<art>/refs/airship_port_steampunk_v2.png`) | `exported` (a hand-built test, `custom/e22_airship_hand.gltf`: port 4,660 tris, ship 7,887; seen only in `OutdoorPreview`, not placed in town, and not yet called final by Raphael. 2026-12-11, Raphael: "rather than a wooden platform id prefer a stone one": the landing is a fieldstone quay with corner piers, a parapet and a stone stair, no longer a wooden deck on stilts; the mast stands on a stone footing and its timber no longer shows as hoops. Sheet `<art>/generated/airship_stone_quay_2026-12-11.jpg`. A one-piece Spellcast test, `custom/e22_airship_spellcast.gltf`, is beside it: smaller, its brass black) |
| E23 | River flow (water moving downstream) | Py + GD | `planned` |
| E24 | Waterfall (sheet, foam, mist) | Prim + GD | `planned` |
| E25 | River banks: stepping stones, pebbles, boulders | Kit (nature) + GD | `planned` |
| E26 | Church stair | Kit | `planned` |
| E27 | Town hall + clock tower | Kit | `planned` |
| E28 | Sawmill with its own water wheel | Kit + Prim | `planned` |
| E29 | Barn + farmstead | Kit | `planned` |
| E30 | Prior Ruins: a dungeon-like building, a large pillar-chapel that adventurers come and go from (Raphael 2026-12-01; not an hourglass) | Kit + Prim (concept first) | `planned` |
| E31 | Low stone walls (`Prop_ExteriorBorder_*`) | Kit + GD | `planned` |
| E32 | Wooden fences (`Prop_WoodenFence_*`) | Kit + GD | `planned` |
| E33 | Hedgerows | GD (nature kit bushes) | `planned` |
| E34 | Pasture dressing (fences, hay bales) | Kit + Prim | `planned` |
| E35 | Coloured market stalls | Prim + Kit | `planned` |
| E36 | Lamp posts and lanterns (replace `exterior_look`'s code placeholders) | Prim | `planned` |
| E37 | Benches, flower boxes, vines | Prim + Kit | `planned` |

### 2.2 Farming and brewing (planned 2026-12-01, `12_FARM_AND_BREWING.md` §4)

| ID | Asset | Route | Status |
|---|---|---|---|
| E15 | Brewhouse pavilion: an open lean-to on the tavern's brewhouse wing | Kit (`qbrew.py`, new) | `concept` (2026-12-02: `picked/E15_brewhouse_rough.png`; a one-piece Spellcast test, `custom/e15_brewhouse_spellcast.gltf`, 6,805 tris, seen only in `OutdoorPreview`, not placed: E38–E41 need separate pieces with states) |
| E38 | Brew copper on a firebox, hood and flue (cold / boiling) | Prim + GD (steam) | `planned` |
| E39 | Mash tun with its paddle (empty / full) | Prim | `planned` |
| E40 | Fermenting vat, one and an upgrade (empty / fermenting / ready) | Prim + GD (foam) | `planned` |
| E41 | Casks and a stillage (0–6 casks shown) | Prim | `planned` |
| E42 | Brewing tools and malt sacks | Prim + KayKit | `planned` |
| H14 | Produce: hop sacks, a hop basket (the pile shows the store) | Prim + KayKit | `planned` |
| H15 | Farm tools: hoe, basket, hop ladder | Prim | `planned` |
| E45 / E46 / E47 | Later lines: mead (skeps, honey press), cider (orchard states, press), wine (vine states, press, barrels) | Prim + Kit | `planned` |

---

## 3. World-map kit — `HexMapGenerator.gd` + `HexagoneWorld.tscn` (53 used)

(27 tavern + 14 exterior + 53 map + 5 characters = 99; 10 files are shared between the map and the
exterior or the tavern, which leaves the 89 unique files.)

**Base, coast and river tiles** (the ground itself):

| Asset | Variants in use | Notes | Status |
|---|---|---|---|
| Hex base | `hex_grass`, `hex_water` | 2.0 m across flats, top at 0 | `stock` |
| Coast | `hex_coast_A` … `E` (5) | one coast kit | `stock` |
| River | `hex_river_A_curvy`, `hex_river_B`, `hex_river_F` (3) | 12 more river shapes on disk, unused | `stock` |
| Roads | none used yet | 15 on disk; `08` §5-D wants roads for `missing_caravan` | `stock` (unused) |

**Nature** (30 files, about 12 base shapes):

| Base shape | Files in use | Status |
|---|---|---|
| Tree A | `trees_A_small`, `trees_A_medium`, `trees_A_large` | `stock` |
| Tree B | `trees_B_small`, `trees_B_medium`, `trees_B_large` | `stock` |
| Single trees | `tree_single_A`, `tree_single_B` (also exterior) | `stock` |
| Hills | `hill_single_A`, `hill_single_B`, `hills_A_trees`, `hills_B_trees`, `hills_C_trees` | `stock` |
| Mountain A | `mountain_A_grass`, `mountain_A_grass_trees` | `stock` |
| Mountain B | `mountain_B`, `mountain_B_grass`, `mountain_B_grass_trees` | `stock` |
| Mountain C | `mountain_C_grass`, `mountain_C_grass_trees` | `stock` |
| Rocks | `rock_single_A`, `rock_single_B`, `rock_single_C` (A, B also exterior) | `stock` |
| Water plants | `waterlily_A`, `waterlily_B`, `waterplant_A`, `waterplant_B`, `waterplant_C` | `stock` |
| Clouds | `cloud_big`, `cloud_small` (hexworld) | `stock` |

**Buildings** (map-scale toppers, 12 used):

| Asset | Used in | Notes | Status |
|---|---|---|---|
| A2 Guild Tavern (hex miniature) | map-gen `TAVERN_TOPPER` | derived from A1 | `in game` (2026-09-25, Story 25.8: `custom/a2_guild_tavern_mini.gltf`, 996 tris) |
| C9 Home marker (guild banner) | map-gen `HOME_MARKER`, tavern hex | shares the sign's hourglass emblem | `in game` (2026-09-25, Story 25.8: `custom/c9_home_marker.gltf`, 116 tris) |
| `building_tavern_blue` | map-gen, exterior | replaced by A2 | `replaced` (2026-09-25; file kept on disk) |
| `building_castle_blue` | map-gen | capital / fortress missions | `stock` |
| `building_barracks_blue` | map-gen | | `stock` |
| `building_blacksmith_blue` | map-gen, exterior | | `stock` |
| `building_church_blue` | map-gen | | `stock` |
| `building_home_A_blue` | map-gen, exterior, hexworld | village missions | `stock` |
| `building_lumbermill_blue` | map-gen | | `stock` |
| `building_market_blue` | map-gen, exterior | market-town missions | `stock` |
| `building_mine_blue` | map-gen, hexworld | `rare_ore_mining` | `stock` |
| `building_watermill_blue` | map-gen, exterior | | `stock` |
| `building_windmill_blue` | map-gen | | `stock` |

**Map props and UI:**

| Asset | Used in | Status |
|---|---|---|
| `bucket_water` | hexworld | `stock` |
| `flag` (ui) | hexworld | `stock` |

---

## 4. Hex landmarks (mission sites) — from `08` §5-D

| Asset | Mission templates | Status |
|---|---|---|
| D1 Prior Ruins (gate asset) | `ancient_artifact`, Hidden missions | `in game` (2026-09-24, Story 25.2: `custom/d1_prior_ruins.gltf`, 1,956 tris; the reserved ruin hex next to the tavern) |
| D2 Demon Cult Crypt | `demon_cult_investigation` | `in game` (2026-11-08: `custom/d2_demon_crypt.gltf`, 1,148 tris, after the picked concept (crypt v2); built headless in Blender, `tools/blender/map_landmarks/build_map_landmarks.py -- missions`; 1-2 per World Gen v2 world, far from towns) |
| D3 Dragon's Lair (+ skull) | `dragon_reconnaissance` | `in game` (2026-11-08: `custom/d3_dragon_lair.gltf`, 608 tris, after the card's words (no concept yet); the skull modelled, not Route 2; one per world beside the mountains) |
| D4 Bandit Hideout | `bandit_camp` | `in game` (2026-11-08: `custom/d4_bandit_hideout.gltf`, 1,186 tris, modelled, not assembled from KayKit props; 2-3 per world, forest near towns) · rough-hewn restyle picked 2026-12-02 (`picked/D4_bandit_hideout_rough.png`), not modelled |
| D5 Goblin Warren | `goblin_patrol` | `in game` (2026-11-08: `custom/d5_goblin_warren.gltf`, 442 tris; 3-5 per world, hills or forest; one is made sure of near the tavern on settling) |
| D6 Slime Bog | `slime_extermination` | `in game` (2026-11-08: `custom/d6_slime_bog.gltf`, 700 tris, the slimes `slime_01`-`03` their own objects; 3-5 per world beside water; one near the tavern on settling) |
| D7 Herb Glade | `herb_collection` | `in game` (2026-11-08: `custom/d7_herb_glade.gltf`, 524 tris; 3-5 per world, grass first; one near the tavern on settling) |
| D8 Den Fa's Hermit Tower | Hidden missions hub | `in game` (2026-11-08: `custom/d8_hermit_tower.gltf`, 700 tris, 2.0 m; built headless in Blender by `tools/blender/map_landmarks/build_map_landmarks.py`; World Gen v2 puts one per world on the land farthest from every town) |
| D20 Prior pillar (map) | none yet (a monument; contracts may land on it) | `in game` (2026-11-08: `custom/d20_prior_pillar.gltf`, 706 tris, 1.3 m, the hourglass and runes `emissive_prior_teal`; 3-7 per World Gen v2 world, and one in the square of a `town_b`) |
| D21 Standing stones | none yet (a monument) | `in game` (2026-11-08: `custom/d21_standing_stones.gltf`, 512 tris, seven stones round an altar with one teal rune; 2-4 per world, hills preferred) |
| Demon Lord's Fortress | endgame | `in game` on the world map (2026-12-24, `custom/dark_land/demon_fortress.glb`); nothing to do there yet |
| D9 Refugee camp | none (a monument; `refugee_escort` stays posted in a town) | `in game` (2026-12-01: concept `D9_refugee_camp` v1 → `custom/d9_refugee_camp.gltf`, 1,704 tris; 1-2 per world beside a town, "The Emblewick Shelters") |
| D10 Broken caravan | `missing_caravan` ("a lost caravan to find") | `in game` (2026-12-01: concept `D10_broken_caravan` v1 → `custom/d10_broken_caravan.gltf`, 1,602 tris; a landmark, 1-2 per world on open land between towns, "The Glenk Wagons") |
| D22 The master's dojo | none yet (03_STORY_BIBLE "The master's dojo": the agreement later) | `in game` (2026-12-01: concept `D22_master_dojo` v2 → `custom/d22_master_dojo.gltf`, 1,678 tris; one on every map, hills near towns preferred, "The Master's Dojo") |
| D23 Cult sacrificial altar | none yet (could host `demon_cult_investigation` beside D2) | `in game` (2026-12-01: concept `D23_cult_altar` v1 → `custom/d23_cult_altar.gltf`, 1,550 tris, a {7/3} sigil in `emissive_demon`; 1-2 per world far from towns, "The Black Ring of Orrhessa") |
| D24 Fallen Prior colossus | `water_carrying`, `pond_quarrel`, `under_the_hand` | `in game`, remade 2026-12-27 as an open stone hand that holds a pond (concept `D24_colossus_hand` v2, `build_strange_places.py`, same file `custom/d24_fallen_colossus.gltf`, 2,980 tris, runes in teal on its bracelet; wide picture `picked/place_fallen_colossus.png`, three views of it on its contracts' scrolls); the statue in three pieces of 2026-12-01 is in git; 1-2 per world on open ground, "The Colossus of Auvaeth" |
| D25 The Cold Hearth (Fable's pitch: an older guild tavern burned out round its Prior pillar) | none yet (could host `ancient_artifact`) | `in game` (2026-12-01: concept `D25_cold_hearth` v2 → `custom/d25_cold_hearth.gltf`, 2,748 tris; one per world on open land a few hexes from a town, "The Cold Hearth") |
| D27 The stone mushrooms | `roofs_to_carry`, `twelve_roofs`, `house_on_mushroom` | `in game` (2026-12-27: concept `D27_stone_mushrooms` v1 → `custom/d27_stone_mushrooms.gltf`, 2,777 tris; 1-2 per world, in the woods first, "The Stone Mushrooms of Greyhit"; wide picture `picked/place_stone_mushrooms.png`, three views of it on its contracts' scrolls) |
| D28 The purple lake | `salt_raking`, `cart_in_salt`, `cracking_pillar` | `in game` (2026-12-27: concept `D28_purple_lake` v1 → `custom/d28_purple_lake.gltf`, 2,954 tris; 1-2 per world on open land away from towns, "The Purple Lake of Willowby"; wide picture `picked/place_purple_lake.png`, three views of it on its contracts' scrolls) |

D2-D7 are placed by World Gen v2 and named ("The Thorbrook Bog"); their templates name them in
`data/missions/mission_types.json` (`landmark`) and `WorldManager._pick_hex` puts the contract there when one is in reach
(2026-11-08, failsafe Test 74). Concepts for D3-D7 can still be run in n8n to refine the models. **2026-12-01:** D3-D8
concepts made (n8n, `08` §5-F; the in-game models are unchanged), and D9, D10, D22-D25 built by
`build_map_landmarks.py -- hexes_v2` (previews in `<art>/shots/map_landmarks/`). World Gen v2 places them since
2026-12-01 (`MONUMENTS_LATE` / `LANDMARKS_LATE`, `_place_late`: after the places to settle, from their own RNG, named
last, so a seed's world is otherwise unchanged); only new worlds get them.

The other mission templates use map buildings from §3 (mine, tower, castle, market, village,
river crossing).

**Map settlements and watchtowers (C14, 2026-11-08):** World Gen v2 sizes its settlements, and each takes a scene of
scaled KayKit pieces on its hex (`assets/environment/custom/map_towns/*.tscn`, built by `tools/world/build_map_towns.gd`):
`hamlet_a` (houses, a well), `hamlet_b` (houses, a windmill), `town_a` (a market), `town_b` (a church round a D20
pillar), `city_keep` (the castle) and `city_quarter_a/b` (a tower, houses, a smithy or a well) on up to three hexes round
it, and `watchtower` (KayKit's tower on rocks). `scripts/world/map_town.gd` gives the buildings their culture's colour
by swapping KayKit's team swatch in a copy of the atlas (`map_towns/hexagons_medieval_heartland.png` red,
`_southreach.png` ochre, from `tools/world/make_town_atlases.py`; the northmark keeps the blue). `in game`; placeholder
until bespoke town art: the layouts are lists in the build tool.

**Map mountains, woods and hills (C1, 2026-12-24):** `assets/environment/custom/map_pieces/map_pieces.glb`, 19 pieces of 42 to
1,200 triangles from `tools/blender/map_landmarks/build_map_pieces.py` (headless Blender): `peak_a..d`, `wood_pine_a..c`,
`wood_oak_a..c`, `hill_pine/oak/bare`, `knoll_a/b`, `copse_pine/oak`, `tree_pine/oak`. `scripts/world/hex_look.gd` swaps them in for
KayKit's toppers in the "painted" look; KayKit's rocks, water plants and buildings stay. `in game`.

**The town's own pieces (toward "Town 2", 2026-12-24):** `assets/environment/custom/town_kit/`, 22 glTFs from
`tools/exterior/build_town_pieces.py` (plain Python): `fir_a..d` (424 to 696 triangles), `oak_a/b`, `apple_a`, `bush_a/b`, `reeds_a/b`,
`tuft_a/b`, `boulder_a..c`, `pebbles_a`, `haystack`, `beehive`, `log_pile`, `jetty` (own collider), `rowboat`. Vertex colours, no
textures; `town_paint.gdshader` puts the light and the wind on. Placed by `gen_town_v2.py`; the reeds, stones, grass and chimney smoke
by `scripts/world/town_dressing.gd`. `in game`.

**The dark land (C6, D9, 2026-12-24):** `assets/environment/custom/dark_land/`, from `tools/blender/map_landmarks/build_dark_land.py`
(headless Blender): `demon_fortress.glb` (11,205 triangles, after the picked concept "Fortress 4", over seven hexes, 5.7 m tall),
`dark_crag_a..c` (200 to 250), `dead_wood_a..b` (559). No textures: vertex colours and one glowing material. Placed by
`world_gen_v2.gd` `_dark_land()`; the ash, the cracks and the Chasm are `hex_painted.gdshader`. `in game`.

---

## 5. Characters — patrons, villagers, player, the cat, Den Fa and the staff (17 used)

| Asset (stock file) | Used in | Status |
|---|---|---|
| The player (G1) | the player, everywhere | `in game` (2026-12-26, Raphael: "Put him in"): the old soldier, his pick of portrait 41, `assets/characters/custom/g1_player_soldier_real.glb` (Spellcast from T-pose drawings, painted from them, a rig fitted to him; 19,330 tris, 1 surface, a 2048 px texture, 76 clips + `Run_Soldier`, `Walk_Brisk`, `Walk_Soldier`; made in `<art>/spellcast/old_soldier/`). The man before him, kept to go back: (2026-10-04, Story 25.31, route RL: `assets/characters/custom/g1_player_real.glb` from `data/characters/player.json` (`player.gd` reads it; no body in `Player.tscn`): one man (AH-1), a weathered retired adventurer, a long coat, the sword worn at his hip; REAL-1, 9,180 tris, 2 surfaces, 76 clips, Running_A at 0.715). **Fallback:** the KayKit `Rogue` |
| Class bodies (G2–G7): Fighter, Rogue, Mage, Healer, Barbarian, Ranger | the adventurer patrons (~15%, `townsfolk.json` `adventurer_*`), `classes.json` | `in game`. **The Fighter** (2026-12-27, redrawn from portrait 1, the Bartender's way: `assets/characters/custom/g2_fighter_painted_real.glb`; Spellcast from his drawings, painted from them, a rig fitted to him with a bone for each steel plate; 19,917 tris with sword and shield, 2 surfaces, one 2048 px texture, 76 clips, `Walking_A` and `Running_A` his own; made in `<art>/spellcast/fighter/`; the body before him stays to go back). **The Rogue** (2026-12-27, redrawn from portrait 1b, the same way: `assets/characters/custom/g3_rogue_painted_real.glb`; 21,336 tris with her daggers, 2 surfaces, one 2048 px texture, 76 clips, 64 bones: real fingers that close on a tankard, a ponytail that swings; made in `<art>/spellcast/rogue/`; the body before her stays to go back). **The Healer, the Barbarian and the Ranger** (2026-12-27, redrawn from their portraits, the same way: `assets/characters/custom/g5_healer_painted_real.glb`, `g6_barbarian_painted_real.glb`, `g7_ranger_painted_real.glb`; 22,017 / 22,539 / 22,541 tris with staff, axe, bow and quiver, one 2048 px texture each, 76 clips, real fingers, the Ranger's braid swings; made in `<art>/spellcast/_next_four/`; the bodies before them stay to go back). **The Mage** (2026-12-27, redrawn from portrait 1, the same way: `assets/characters/custom/g4_mage_painted_real.glb`, 21,633 tris with staff and shoulder bag, one 2048 px texture, 76 clips, 70 bones: real fingers, a robe and a bag that move with his legs; made in `<art>/spellcast/mage/`; the body before him stays to go back). The rest (2026-10-04, Story 25.31 S3, route RL: `assets/characters/custom/g2_fighter_real.glb` … `g7_ranger_real.glb`; the men on REAL-1, the women on REAL-2; 7,600–9,056 tris, 2 surfaces, 76 clips; carried weapons and staves are hidden hand props (R-9), the Healer's crystal glows as a prop). The 25.28 inked reskins were folded into this. **Fallbacks:** the stock `Knight`, `Rogue`, `Mage`, `Barbarian` and 25.9's `healer.glb` / `ranger.glb` |
| `Knight` | the Fighter's fallback body; LookDev's scale reference | `stock` (fallback only; no longer visible in the demo) |
| `Barbarian` | the Barbarian's fallback body | `stock` (fallback only) |
| `Mage` | the Mage's fallback, `RealisticPatron.tscn`'s built-in last resort, the staff's `LAST_RESORT_BODY` | `stock` (fallback only) |
| `Rogue` | the Rogue's and the player's fallback, the player's `LAST_RESORT_BODY` | `stock` (fallback only) |
| `Rogue_Hooded` | `RealisticPatron.FALLBACK_MODELS` only (the hooded adventurer retired, AH-6) | `stock` (fallback only) |
| Healer (G5, KayKit-rig) | the realistic Healer's fallback | `fallback` (2026-09-25, Story 25.9: `assets/characters/custom/healer.glb`, the Mage body recoloured cream-white with a hood, tabard, satchel and crystal staff; 6,285 tris, 76 clips). Replaced the missing `Cleric.glb` |
| Ranger (G7, KayKit-rig) | the realistic Ranger's fallback | `fallback` (2026-09-25, Story 25.9: `assets/characters/custom/ranger.glb`, Rogue_Hooded recoloured forest green and brown with a longbow and a quiver; 4,369 tris, 76 clips) |
| Townsfolk (G19, G24): farmer, local, traveller, guard, merchant, old woman | patrons (~85%), villagers in ExteriorWorld | `in game` (**redrawn 2026-12-28** from their design sheets, the classes' way: `assets/characters/custom/g19_<id>_painted_real.glb`; 20,308 to 21,888 tris, the merchant 25,680 with his open coat; 2 surfaces, one 2048 px webp texture each, 76 clips, own walks and jogs, five-finger hands; the traveller's backpack and bedroll, the merchant's purse and feather, the old woman's stick, which she leans on in town with two clips of her own (78); made in `<art>/spellcast/_villagers/`. The bodies before them, kept to go back: 2026-10-04, Story 25.31 S2, route RL: `assets/characters/custom/g19_<id>_real.glb`, one GLB each from its pick; five men on REAL-1, the old woman on REAL-2; 6,522–9,530 tris, 2 surfaces, 76 clips; the guard's morion (AH-9); hands empty, the old woman's cane a hidden prop). **Fallbacks:** the Story 25.14 KayKit-kit bodies, `townsfolk_*.glb` (4,169–6,221 tris), listed with origin types and weights in `data/characters/townsfolk.json` |
| The Cat (G11) + her basket (B20) | MainTavern (asleep in her basket while the fire burns, on the round bar's counter while it is out), ExteriorWorld (a short stroll by the path from the bridge) | `in game`, redrawn 2026-12-28: `assets/characters/custom/g11_the_cat_painted_real.glb`, her own 38-bone rig, 20,741 tris, clips Sleep/Idle/Walk + Pet, Wake, LieDown, JumpDown, JumpUp, Hop (before: 2026-09-25, Story 25.15: `assets/characters/custom/g11_the_cat.glb`, 22 bones, 1,310 tris; `assets/environment/custom/b20_cat_basket.gltf`, 298 tris; `scenes/game/TheCat.tscn` + `scripts/game/the_cat.gd`: pettable, decision F0). The body planned in Story 25.32 (`g11_the_cat_real.glb`) is replaced by this one; the basket is still the first |
| Den Fa, the Architect (G9) | MainTavern (seated on the hearth's bench, the demo's first contact) | `in game` (**redrawn 2026-12-27**: `assets/characters/custom/g9_den_fa_painted_real.glb`, his portrait in the pixel style on the cast's skeleton with the golden wings of v8, see `EPIC_PROGRESS.md`. Before it, **v8 of 2026-11-29**: `assets/characters/custom/g9_den_fa_real_v8.glb`, the golden-winged redesign, see "v8 in game" at the end of this row. Before it, 2026-10-04, Story 25.32, route RL on his own rig: `assets/characters/custom/g9_den_fa_real_v6.glb` (v6 2026-10-04 after Raphael's v5 verdict "The shoulders are not broad enough. The legs are too slim.": broader shoulders (span 0.74 m, v5 0.67; capped by the chimney face when he sits) and chunkier legs, the same rig and clips; v5 `g9_den_fa_real.glb` on disk) from his pick without the wings (R-8): 30 `d_` bones (25.10's minus the 12 wing bones, rest and clips unchanged), one `DenFa_Body`, 6,076 tris, 2 surfaces (the body atlas + `den_fa_mask`), 1 texture 1024², 2.91 m; `DenFa.tscn` look "realistic", the mask kept as imported by `anime_look.gd`; Stage D verdict pending. Before it, 2026-09-25, Story 25.10: `g9_den_fa.glb` (on disk, unused: the one-line rollback), his own 42-bone rig, 2,546 tris, 2.91 m, clips Idle/Sit/Walk + Point/StandUp/SitDown; `scenes/game/DenFa.tscn` + `scripts/game/den_fa.gd`; the mirror mask reflects the hall through `HearthProbe`). **Redesign concept picked 2026-11-28** (n8n `C_G9_den_fa_v2`, Nano Banana 2.1, `<art>/picked/C_G9_den_fa_v2.png`, a front/side/back turnaround after Raphael's 2015 art): a black high-collared frock coat with a silver spider web across the chest and the upper back, a red standing collar and cuffs, gold buttons, white gloves, the silver mirror mask and bat ears kept, and **golden dragon wings** (reopens R-8). **v7 in Blender, look pass (2026-11-28, not in game):** `<art>/blender/g9_den_fa_real_v7.blend` by `tools/blender/realistic/den_fa/real_den_fa_v7.py` + `real_den_fa_v7_paint.py` (v6's builder and files untouched): v6's rig + 16 wing bones (46), v6's body parts over a new atlas (`g9_den_fa_real_v7_body.png`), the coat to mid-thigh, trousers over black dress shoes, a fur tuft, the folded wings (scaled gold bones, three two-bone fingers, claws, ragged membranes) in the atlas' unused boxes; 8,046 tris, 2 surfaces, 1 texture, 2.91 m, `check()` all OK; sheets `<art>/shots/den_fa/v7/`. **v7b refine pass (2026-11-29, same files):** a short red collar over a fur ruff with cheek tufts framing the mask and a spiky fur back of the head, broader ears, each trouser leg one tube to a break over a fuller dress shoe (v7's knee read as a boot top), heavier wings (thicker scaled bones, the upper arm arching over the shoulder, bigger claws, pleated membranes), brighter gold and beige fur; 9,120 tris, `check()` all OK; seated: no body hits on the bench / wall / chimney, the wood-store sightline as v6 (fuller gloves hid logs 7-8, so v6's gloves stay); sheets `<art>/shots/den_fa/v7b/`. **v8, the pick's proportions (2026-11-29, Raphael on v7b: bigger wings, smaller head):** `real_den_fa_v8.py` -> `<art>/blender/g9_den_fa_real_v8.blend` (v7b kept): the legs and hips unchanged (his bench fit), the trunk longer (shoulders 1.99 -> 2.12 m), the head and mask at 80 % on the collar (chin 2.30), the ears to the same 2.91 m tips and turned out 30 deg, the arms a quarter shorter (fingertips ~1.17, the pick 1.20), the hem at 1.00, the wings bigger (leading finger 0.86 m out); v7b's parts moved bone by bone onto the new skeleton, the wings built new; 9,120 tris, `check()` all OK; sheets `<art>/shots/den_fa/v8/`. This moves the 30 body bones: the 25.10 compare (DC-3) no longer applies, the six clips are still v6's and must be rebuilt on v8 (with v6's clips, Sit puts 7 chest vertices in the wall / chimney; the wood-store sightline is clear at every t, the hand now higher). **v8 clips (2026-11-29):** `real_den_fa_v8_anims.py` rebuilds the six clips on v8's skeleton: 25.10's body poses (two arm poses re-aimed for the shorter arms), the wings tucked when seated (each wing bone aimed behind his back, the lower finger bones compressed so the tips rest above the bench), 45 % folded standing, 80 % walking. Proved: the seated clips clear the bench / wall / chimney, the wood-store sightline is clear, self-clips clean but 2 thigh vertices at the coat's front opening seated. His standing spot by the hearth was too tight for wings (turning there swept them into the chimney; the walk to the bar crossed the chimney corner, his body too since v6). **v8 in game (2026-11-29, Raphael: "move both"):** the standing spot 0.30 m further from the chimney (`SEAT_SIDE` 0.48 -> 0.78 in `den_fa.gd` and the Sit clip; the seated hips where they were) and `bar_route` (-3.712, -7.206) -> (-3.10, -7.55) -> ... in MainTavern (the DenFa node moved with it); the clips rebuilt and re-proved at that spot (every clip, the walk and Idle facing any way clear the bench / wall / chimney; Point clips only facing 60-120 deg off the seat, the pillar is 20 deg the other way; the logs clear seated, but standing at the spot he hides the store's back pair, slots 8-9); `g9_den_fa_real_v8.glb` (46 bones, 9,120 tris, 2 surfaces, 1 texture 1024², the extracted `g9_den_fa_real_v8_g9_den_fa_real_v7_body.png`), `DenFa.tscn` on it (its TalkZone 0.30 m to his left, still over his seated body, and `den_fa.gd` `TALK_ANCHOR` keeps E's distance anchor there: the hand-off of E between him, the cat and the fire as before), `den_fa.gd` MASK_SEATED (0.446, 1.826, -0.295), MASK_STANDING (-0.007, 2.434, 0.177), BUBBLE_SEATED 2.44; `speakers.json` names v8 but the dialogue portrait is still v6's render (re-render with the portrait studio); Test 18 checks the 46 bones (the wings on `d_chest`) and the 0.78 side. The route passed 0.56 m from the cat's basket (Test 18 wants 0.8 m), so the basket and the cat slid 0.66 m along the hearth front (MainTavern `CatBasket` (-2.26, -7.06), `TheCat` (-2.29, -6.94), was (-2.92, -7.02) / (-2.95, -6.90)). The walk now clears the basket by 0.82 m, and she is still 2.47 m from the fire's tending spot (Test 17 wants at most 2.5 m; moving her 0.28 m toward the room would have broken that). This is a separate change Raphael can veto: revert those two lines plus `CAT_WORLD` and the two E-test player spots in the suite. Verdict pending |
| The Bartender (G12) | MainTavern (inside the round bar: wipes at the serve points, pours at the taps, restocks at the kegs) | `in game` (2026-12-26, redrawn from his portrait, front Version 3 his pick: `assets/characters/custom/g12_bartender_painted_real.glb`; Spellcast from T-pose drawings, painted from them, a rig fitted to him; 19,580 tris with the cloth in his hand, 1 surface, a 2048 px texture, 81 clips, `Walking_A` and `Walk_Bar` new; made in `<art>/spellcast/bartender/`). The man before him, kept to go back: (2026-10-04, Story 25.31 S1, route RL: `assets/characters/custom/g12_bartender_real.glb`, the burly barkeep from the realistic spike and his pick, on REAL-1; 9,082 tris with his two cloths, 2 surfaces, 81 clips = the 76 + his five bar clips re-posed on his reach; his body block in `staff.json` `barkeep.body`, `look: "realistic"`). **Fallback** (`barkeep.fallback_model_path`), from 2026-09-26, Story 25.13, the art and the seam; the logic is Epic 16's: `assets/characters/custom/g12_bartender.glb`, the Barbarian body as a burly barkeep (apron, belt cloth, rolled sleeves); 4,473 tris, 83 clips = 76 KayKit + the seven staff clips (his Walk_Bar/Wipe/Serve/Pour/Restock and the dealer's Write/Brief: actions are file-global in the shared g12_g13_staff.blend); `scenes/game/Bartender.tscn` + `scripts/game/bartender.gd`) |
| The Quest Dealer (G13) | MainTavern (seated at the guild desk B3: writes, briefs while the RecruitmentPopup is open) | `in game` (2026-12-26, redrawn from her portrait, the Bartender's way: `assets/characters/custom/g13_quest_dealer_painted_real.glb`; her second painted body: he found the first one needed rework and too rough, picked drawing A of a slimmer her and asked for Spellcast again; Spellcast from those drawings, painted from them, a rig fitted to her with collar bones and two coat bones; 19,107 tris with the quill in her hand, 1 surface each, a 2048 px texture, 79 clips, `Walking_A` and `Walk_Bar` new, `Write` leaning over the book; made in `<art>/spellcast/quest_dealer/` `3d2/`, `paint2/`, `skeleton2/`; the first painted body is kept in `first_body_in_game/` there). The body before her, kept to go back: (2026-10-04, Story 25.31 S1, route RL (R-2): `assets/characters/custom/g13_quest_dealer_real.glb`, the silver-haired elf remade realistic on REAL-2 from her pick; 9,156 tris with the quill (shown only while she writes), 2 surfaces, 79 clips; her body block re-measured (`hip_back` 0.45); `look: "realistic"`. **Her fallback** is the anime body's re-export with the face-seam fix, `g13_quest_dealer_anime_v2.glb` (Q3); the anime GLB and the KayKit g13 stay on disk.) Before it, 2026-09-27, Story 25.30, route AN: `assets/characters/custom/g13_quest_dealer_anime.glb`, the silver-haired elf after Raphael's reference rebuilt as an anime body on the shared base (long platinum hair, elf ears, the gold circlet with a red gem, painted teal eyes, the high-collared plum coat with gold trim, a quill); one skinned `Dealer_Body` with 2 surfaces (face + palette; cap 3) and the `Dealer_Quill` prop on `handslot.r`; 9,459 tris with the quill (budget 10,000); top 2.138 m; 79 clips = the 76 KayKit clips retargeted + her own Walk_Bar/Write/Brief (none of the Bartender's); the toon look and ink outline applied at load (`"look": "anime"`, `scripts/game/anime_look.gd`); her body numbers in `staff.json` `silver_elf.body`; `scenes/game/QuestDealer.tscn` + `scripts/game/quest_dealer.gd`). **The old fallback:** the 25.13 KayKit body, `g13_quest_dealer.glb` (the Mage body with the Rogue head; 4,815 tris, 83 clips), was the anime dealer's `fallback_model_path` until Story 25.31 (silver_elf's is now the anime v2 above). It stays on disk with its `.import` and its extracted PNGs (`g13_quest_dealer_dealer_mage.png`, `g13_quest_dealer_dealer_rogue.png`), and `<art>/blender/g12_g13_staff.blend` stays its source. More looks are planned as `staff.json` variants (Epic 16.2) |
| Tamsin, the village seamstress (G28) | MainTavern (Story 28.4: walks in on her visit evenings and stands at the foot of the bard stage) | `placeholder` (in game 2026-12-08, Story 28.4; Raphael: "its' all place gholders untill I get the kickstarter"). **Since 2026-12-30 her redrawn body**, `assets/characters/custom/g28_seamstress_painted_real.glb` (from her new portrait, his front Version 2; 71 bones, 76 clips, 28,781 tris, one 2048 px sheet; own walk 1.20 m/s, a skirt that moves with her legs, real fingers, loose hair that stirs: `ponytail.gd` `Tamsin_Body`; scripts in `<art>/spellcast/tamsin/`, put in by `in_game/put_tamsin.py`). **The body before it stays on disk to go back:** `assets/characters/custom/g28_seamstress_real.glb`, made in Spellcast (his concept 3 redrawn in a T-pose by Qwen, then Pixal3D from front and back) with route RL's rig fitted inside it (`<art>/spellcast/tamsin/tpose/skeleton/`, `rig_her.py ... arm_out=10 tex=tamsinT_tex_v3.webp`): 25 joints, 77 clips, the concept's face and colours projected onto her texture (v3). Set by data only: `data/narrative/seamstress.json` `body` is a variant object (`model_path`, `look` realistic, `walk_ground_speed` 1.06, now 1.2, `head_top` 1.737); a body that doesn't load falls back to the visitors' fallback. **Swap:** a paid artist's body goes in by changing `model_path`. Known: she reads dark in the hall's unlit middle (the hall's light, as for the player) |
| KayKit skeletons (4 files) | on disk, unused | `stock` (unused) |

Since Story 25.14 patrons are mostly townsfolk whose body matches their origin; the class bodies above still visit as travelling adventurers (~15% since the hooded Rogue retired, decision E1, AH-6).

**No stock KayKit human body is visible in the demo (Story 25.31, 2026-10-04):** the player, the Bartender, the Quest Dealer, every patron (townsfolk and adventurers) and every villager load a route RL body from data; the KayKit and Story 25.9/25.13/25.14 bodies remain only as fallbacks (shown on a broken install) and LookDev's Knight. Den Fa and the Cat (their own rigs) are restyled in Story 25.32. The unused legacy scenes `scenes/npcs/Patron{Farmer,Knight,Mage,Rogue}.tscn` (no scene or script instances them) still reference KayKit textures.

**Route RL (decided 2026-10-04, R-1; the whole human cast built in Story 25.31):** an RL character is
a realistic body built from its base, REAL-1 (`<art>/blender/realistic_base.blend`, men, 1.86 m) or
REAL-2 (`realistic_base_w.blend`, women, 1.70 m): KayKit's skeleton (all 41 joints) with its rest pose
re-proportioned to an adult and all 76 KayKit clips retargeted (the hips and root keys × the leg
ratio, the sits re-fitted to the 0.45 m chairs, one arm pass). A character is a save-as of its base:
its parts, a head texture projected from its picked concept sheet and a painted body atlas merged
into one skinned `<Role>_Body` (≤ 3 surfaces; props separate on their slots, carried ones hidden by
the game), plus the role's own clips, exported to a new `.glb`. The toon look and the ink outline are
applied at load when the data says `"look": "realistic"`, and each body is named by a data path with
a fallback, so paid artists' bodies swap in after the Kickstarter by changing `model_path`. Scripts:
`tools/blender/realistic/README.md`; the spec: `08` §1. The hall and town budgets with the whole cast:
`08` §1 "Budgets".

**Route AN (decided 2026-09-26; built: the Quest Dealer, Story 25.30; since 2026-10-04 only her fallback body):** an AN character is an
anime body built from the shared base `<art>/blender/anime_base.blend`. The base keeps KayKit's
skeleton (all 41 joints) with its rest pose stretched to about 3.5 heads (shorter legs and a longer
torso, so a seated body has room above the desk) and all 76 KayKit clips retargeted: the hips and
root keys scaled by the leg ratio, the three Sit_Chair_* clips re-fitted to the game's 0.44 m seats.
A character is a save-as of the base: its parts, a palette atlas and a painted face merged into one
skinned `<Role>_Body` (≤ 3 surfaces; props stay separate on item bones), plus the role's own clips,
exported to a new `.glb`. The toon look and the shared ink outline are applied at load when the data
says `"look": "anime"`, and each body is named by a data path with a fallback, so paid artists'
bodies swap in after the Kickstarter by changing `model_path`. Scripts and the chain:
`tools/blender/anime/README.md`; the spec: `08` §1's appendix. The rest of the cast went realistic
instead (route RL, above).
This replaces the earlier proposal (new inked meshes on the unchanged KayKit rig, tested first on
the player's `Rogue`).

**Proven 2026-09-25 (spike + Story 25.9), the earlier KayKit route:** outfit variants on KayKit bodies (a recoloured atlas plus bone-attached or skinned pieces) keep all 76 animations; the Healer and the Ranger are built that way. Recipe: `eternal_guild_art/spike/README.md`.

---

## 6. 2D art

| Asset | Where | Notes | Status |
|---|---|---|---|
| Class portraits | `assets/portraits/` (13 images: barbarian ×2, drow-girl, fighter-girl, fighter, healer ×2, mage ×2, ranger, rogue ×2, unnamed; every demo class has a PNG since Story 25.9) | loaded by class name in `scripts/ui/portrait_socket.gd` (`res://assets/portraits/<class>.png`) | `stock` |
| UI images | `assets/ui/` (3 images) | | `stock` |
| P9 dialogue portraits: Den Fa, the Quest Dealer, the Bartender | engine renders, 512 × 512 (git history) | in-engine renders by the portrait studio (Story 25.17); out of the game since 2026-12-02, replaced by P10; the studio still renders previews with `out=` | `replaced` |
| P10 dialogue portraits, pixel: the ten talkers | `assets/characters/portraits/npc/{stranger,drunk,mourner,rival,den_fa,quest_dealer,bartender,elder,bard,royal_messenger}.png` (256 × 256) | drawn through n8n (`P10_npc_*`), locked by Raphael 2026-12-02; shown pixel for pixel by the dialogue box via `data/dialogue/speakers.json` (`drawn`) | `in game` |
| P10 dialogue portrait, pixel: Tamsin, the seamstress | `assets/characters/portraits/npc/seamstress.png` (256 × 256; also `<art>/game_ready/npc/seamstress.png`) | drawn through n8n (`P10_npc_seamstress_needle`, try 1 of 2, his pick 2026-12-30 ("use the one threading the needle"): needle, red thread, pincushion and measuring tape in place of the maid job's two tankards; the picture before it: `P10_npc_tavern_maid`, try b, 2026-12-08, kept in `<art>/_backup/seamstress_portrait_2026-12-08/`), made 256 px by the talkers' recipe (the middle pixel of every 4 × 4 cell, no colour reduction); her row in `data/dialogue/speakers.json` (`drawn` true) | `in game` (Story 28.4) |
| The guild's tapestry panels (Story 28.4) | the bard stage's curtain, MainTavern: one 0.5 × 0.7 m panel for each milestone she has woven (at most 5: The First Door, The Road Back, The King's Coin, The Apron, The Sign) | placeholders: the cloth is `assets/shaders/hall_banner.gdshader` (which also paints the old guild's emblem faintly under each mark) with the milestone's mark, built by `scripts/game/guild_tapestry.gd`. **Swap:** `data/narrative/seamstress.json` `tapestry.panel_scenes` (`{milestone id: scene path}`; a path that fails falls back to the placeholder) | `placeholder` |
| P10 hired faces, pixel: the talk portraits (idea A12), three a class | `assets/characters/portraits/talk/<class>_<n>.png`, n 1 to 3 (barbarian, fighter, healer, mage, ranger, rogue: 18 files, 256 × 256, lossless, no mipmaps) | drawn through n8n (`P10_<class>_*`), locked by Raphael 2026-12-02 (the style his "nice B", picked `P10_ranger_pixel.png`; the size 256 px); in the game since 2026-12-04: each hire keeps one (`face`, `PortraitSocket.pick_face` / `face_for`), shown on the dispatch tokens and the morning report, and since Story 28.3 (2026-12-06) in the talk window, one art pixel to one screen pixel; no face: their Tarot card in the same slot. A new file in the folder is used with no list or code change. Beast-kin faces (idea A13) come from `game_config.json` › `beastkin_faces` | `in game` |
| K1–K3 key art | `<art>/picked/` | inked, picked 2026-09-24 | `concept` (done as key art) |
| K4 Den Fa reading the codex | `<art>/picked/K4_den_fa_codex.png` | painted, picked 2026-11-28 (n8n `K4_den_fa_codex`, Nano Banana Pro): his redesign (black spider-web coat, golden dragon wings) reading the Dragon Eye Book in a cluttered stone study, after Raphael's 2015 painting | `concept` (done as key art) |
| N11 main menu background | `assets/ui/main_menu_background.png` (1920 × 1080, cropped from `<art>/picked/N11_menu_keyart.png`) | inked, picked 2026-11-30 (n8n `N11_menu_keyart` v1, Nano Banana 2.1, refs: the Inheritance tavern page, the intro's road, Death): the guild tavern at dusk, the darkness on the left horizon, the Cat on the doorstep. The title is drawn by `scenes/MainMenu.tscn` in Mate SC, not baked in. The old `tavernbackgroundimage.png` stays on disk | `in game` |
| N12 mission pictures ×28 | `assets/ui/missions/mission_<id>.jpg` (1152 × 420, cut from `<art>/picked/mission_<id>.png` by `tools/ui/make_mission_pictures.py`, one framing per picture; the strange places' nine are three views each of `place_*.png`, 2026-12-27) | inked, made 2026-12-17 (n8n, Nano Banana 2.1; picked by Claude on Raphael's "use your picks"): the place and its trouble before anyone from the guild arrives. On the contract scroll since 2026-12-27, under the title (`world_map_board.gd` `_add_picture`), found by the mission's id | `in game` |

---

## 7. Planned assets from the design docs

From a full read of `documentation/design/` (not `old/`), `EPIC_PROGRESS.md`, `TECH_DEBT.md` and
the content JSON in `data/`, done 2026-09-24. Sources are file:line. The loot entries come from the
`shiningsun` branch, where Epic 12 is built.

**Also read:** the July 2026 art-direction brief written for the artist Guilo, which lives outside
this repo in the BMAD workspace: `F:\bmad - shiningsun desktop\_bmad-output\planning-artifacts\art-direction-brief.md`
("art brief" below). The commissioned tavern artwork that set the inked style (08 §1) matches its
recommended first piece, "The Threshold". The brief's written target was "painterly pixel"; the
delivered piece is inked, and the style lock follows the delivered piece. The brief also calls the
pillar "stone-and-roots": the B6 concept has no roots yet.

### 7.1 Tarot cards: the biggest 2D set

| Asset | Count | Status | Source |
|---|---|---|---|
| Tarot portraits: 22 Major + 56 Minor, each with an `art_brief` in `data/tarot_deck.json` | 78 | `planned`. Placeholder paths; `assets/characters/portraits/tarot/` doesn't exist yet | `tarot_deck.json`, 01_VISION:29-30, 03_STORY_BIBLE:58-61 |
| Emotional variants `_wounded` / `_dead` (socket already built) | up to 156 | `planned` | `scripts/ui/portrait_socket.gd`:21-25 |
| Reversed (corrupted) cards | open | `planned` | 06_Character_Design:40-41 |
| Evolution stages (e.g. Gareth: Seven of Swords → Chariot → Justice → Emperor) | open | `planned` (Epic 17 ~5%) | 06_Character_Design:36,47-65 |
| Reserved cards: Den Fa = Hermit IX, player = World XXI | 2 of the 78 | standing decision | 03_STORY_BIBLE:33,62 |
| P5 card frame | 1 (Minor/Major, upright/reversed later) | `placeholder` in game (2026-10-31, Story 4.2): `assets/ui/tarot/placeholder_tarot_frame.png`, generated by `tools/ui/make_placeholder_tarot_frame.py` from `data/config/tarot_card.json`; Story 25.22's frame set swaps in at tarot_card.json `frame` | asset-catalogue P5 |
| P6 card back | 1 | `placeholder` in game (2026-11-01, Story 18.2): drawn in code by `TarotCard.set_back()` (the field colour, a gold rule, a teal eye) on the Codex's locked slots and at the start of the card reveal (Story 17.3, 2026-12-04); swap at `data/config/tarot_card.json` `back` (Story 25.22) | asset-catalogue P6 |
| The card reveal (Story 17.3): backdrop, title, flip, buttons | 1 screen | `placeholder` in game (2026-12-04): `scripts/ui/tarot_reveal.gd` builds it in code (a dim backdrop, the title in Mate SC, a scale-x flip, two plain buttons); colours and card size in `data/reveal/tarot_reveal.json` `look`, the two times in `game_config.json` `tarot_reveal_*`. Swap: 25.20's UI skin for the frame and buttons, 25.22's card back and paintings (a card's `portrait` path, no code change); a drawn flip would replace the tween in `tarot_reveal.gd` `_ready`. No sound yet (Epic 24 / 25.24). Temperance and Death show the Ranger and Rogue class silhouettes (P8) until their paintings exist | Story 17.3 |
| P7 suit icons ×4 + Major numerals | 4 + 22 | numerals drawn as text (0, I … XXI); suits as labels in suit colours until 25.22's icons fill tarot_card.json `suits.<suit>.icon` | asset-catalogue P7 |
| P8 class silhouettes (the demo's Tarot art, D-1) | 6 | `in game` (2026-10-31, Story 4.2): `assets/ui/tarot/silhouettes/<class>.png`, rendered from the realistic class bodies by `scenes/dev/SilhouetteStudio.tscn`, tinted the class colour on the card (all six again on 2026-12-27, from the redrawn bodies); a painting at a card's `portrait` path replaces its silhouette | asset-catalogue P8 |

### 7.2 Characters and NPCs

| Asset | Count | Status | Source |
|---|---|---|---|
| **Healer model**: `data/classes.json` mapped Healer to `Cleric.glb`, which wasn't on disk | 1 | `in game` (2026-09-25, Story 25.9: `custom/healer.glb`) | classes.json:52 |
| Den Fa, "the Architect": 6'4", sylphlike, **bat ears**, **four wings of bare bone (no membrane)** *(2026-10-04, R-8, Raphael: "Den fa without the bone wings": dropped; the rest stands)*, a **featureless mirror mask**, "assembled rather than born" (Hermit IX, lantern, magic hourglass) | 1 hero character | `in game` (2026-09-25, Story 25.10: `custom/g9_den_fa.glb`, `scenes/game/DenFa.tscn`; seated by the hearth, talkable with placeholder lines until Story 10.3; realistic without wings since 2026-10-04, Story 25.32: `custom/g9_den_fa_real_v6.glb`, v6). Lantern + hourglass (H10) stay v1 | 03_STORY_BIBLE:30-38; art brief:29 |
| **Onibi**, the hearth fire-spirit (a shooting-star being living in the fire; LimboAI FSM planned) | 1 | `planned` | art brief:26,30; BMAD game-architecture.md:294,387 |
| Bard (visiting NPC, Epic 9) | 1 | `planned` | EPIC_PROGRESS:258-260 |
| Disturbance NPCs: pickpocket, drunk, rare visitor | 3 | `planned` | EPIC_PROGRESS:332 |
| Villagers + guards (G24): town ambient, overheard barks (the Villager's Voice) | 6 in the demo | `in game` (2026-09-25, Story 25.14: `scenes/npcs/Villager.tscn` placed in ExteriorWorld, three at posts and three on loops; lines in `data/dialogue/villager_barks.json`) | narrative-design.md §Ambient World Population |
| Staff NPCs (Epic 16): the Bartender (G12) and the Quest Dealer (G13) | 2 in the demo | `in game` (2026-09-26, Story 25.13: bodies, seven staff clips, `staff_npc.gd` controllers with a cosmetic autopilot, the `GuildBus.staff_hired` / `staff_fired` seam; in the demo profile both are there from day 1). Hiring, wages and the full work logic stay Epic 16; other staff roles stay `planned` | EPIC_PROGRESS:343,361; narrative-design.md Dialogue Framework 562/564 |
| Farm hands (off-roster workers) | open | ⚑ proposal | 03_STORY_BIBLE:109-110 |
| Recruits and applicants | reuse class models | `planned` | ADVENTURER_PRESENCE_SYSTEM:13,130 |
| The Cat (FR-112): the same cat in every scene, never explained | 1 | `in game` in the tavern and the town (2026-09-25, Story 25.15); the cemetery, church and alley get her when those scenes exist | epics FR-112, AR D11 |
| Beast-kin race (foxes, badgers, wolves, cats) | open | design only | 06_Character_Design:22-24 |
| Character animations: idle, walk, wave, sit/cheer/stand (patrons) | per model | partly built | ADVENTURER_PRESENCE_SYSTEM:42-43,91 |

**Enemies need no art.** The player never sees a mission (01_VISION:34-35), and bespoke mission
illustrations are ruled out (05_REVEAL_REWORK_PLAN:110).

### 7.3 Tavern and exterior (beyond §1–§2)

| Asset | Status | Source |
|---|---|---|
| Cellar (opened at upgrade tier 1; the pillar's roots) | ⚑ proposal | 03_STORY_BIBLE:94-95 |
| Tavern upgrade tiers (count not given) | `planned`, feature flag off | 03_STORY_BIBLE:25 |
| "Great Hall" final interior | aspirational | 04_Art_and_Interaction:27 |
| Avatar spots: door, lobby, fire, medical corner, rest | markers, not art | ADVENTURER_PRESENCE_SYSTEM:113-117 |
| Farmland: hops, orchard, vines (= A3 in §2) | ⚑ proposal, Epic 15 at 0% | 03_STORY_BIBLE:102-112 |
| Town bridge at the end of the tavern path | reference | 04_Art_and_Interaction:61 |
| City hub: church, apothecary, alley (Epic 23) | `planned`, 0% | EPIC_PROGRESS:350 |
| 4 exterior trees with broken `_Color1.fbx` references | broken today, "not urgent" | session.md:98-100 |

### 7.4 World map (beyond §3–§4)

| Asset | Status | Source |
|---|---|---|
| 5 capitals + their landmarks (Orrery of the Silent Sky, Weeping Monoliths, Sunken Archives, Mirror of Heat, Rift of Whispers) | data only, "currently dead/unused" | capitals.json:3-66, 02_STATE:35 |
| Biomes with no tiles: high mountain, desert, volcanic, deadland | data only | capitals.json:7,46,59 |
| Priors Deep dungeon | parked, late game | 02_STATE:49 |
| Dungeon tower (map landmark) | `planned` | art brief:27 |
| The chasm at the world's edge | `planned` | art brief:27 |
| Faction territories (assassin, noble/merchant, vice) | future scope | 07_World_Design:52-54 |

### 7.5 Items and props

| Asset | Status | Source |
|---|---|---|
| Drinks: beer, mead; later cider and wine (mugs, bottles, barrels) | beer/mead in data; cider/wine ⚑. H1: the beer tankard (full/empty) is in game (Story 25.6, held while drinking). Story 28.1 (2026-12-05) added a horn cup for mead and a stoneware mug for cider, each full and empty (`assets/environment/custom/h1_mead_horn_*.gltf`, `h1_cider_mug_*.gltf`: one surface, 120 to 156 triangles, DRAFT shapes made by `tools/props/gen_drink_vessels.py`); the hired hold them in the hall from dusk, all of it poured from the one beer stock. The wine vessel waits | game_config.json:34, 03_STORY_BIBLE:105-108 |
| Firewood bundles, gold coins | firewood: H3 `custom/h3_firewood_log.gltf` in game (logs on the andirons and in the hearth's wood store, Story 25.5); `h3_firewood_bundle.gltf` built, not yet placed (carrying comes later). Gold coins: stock or VFX | EPIC_PROGRESS:131,139 |
| Equipment (10) and Prior artifacts (6) | built on `shiningsun` as text; the spec says **no icon assets** | LOOT_AND_EQUIPMENT_SYSTEM:112-165,253 |

### 7.6 UI

Codex → "Dragon Eye Book" theming; mission cards (skull danger icons); roster cards/tokens; reveal
panel (warm/muted/dark tones, "no skull iconography spam"); HUD with 5 reputation tiers;
interaction feedback ("floating icons and/or glowing runes on the floor"; the fireplace's is built
since Story 25.23 (V5): `scenes/game/FloorRuneCue.tscn`, a warm-gold rune ring at the hearth's
interact_point while the fire owns E; the other zones' old InteractionInfo planes still don't show);
speech bubbles; narrative panels (Den Fa, Hidden Threshold, Kingdom Chronicle, not
started); Story 10.1's story panels, `placeholder` since 2026-11-07 (`assets/ui/panels/placeholder_panel_<name>.png`,
`tools/ui/make_placeholder_panels.py`; swap: write the inked art at the same path, or point the panel's or page's
`illustration` in `data/narrative/panels.json` elsewhere): `the_inheritance_tavern`, `the_inheritance` (the pillar) and
`the_inheritance_stranger` (the opening's three pages; `in game` since 2026-11-29 as AI-generated inked art,
`assets/ui/panels/panel_the_inheritance_<tavern|pillar|stranger>.png`, 1920x1080, Gemini Nano Banana 2.1 through the n8n
v2 pipeline, jobs `panel_the_inheritance_<page>`, picked by Raphael; their placeholders stay as the rollback), `the_kings_request` (the King's panel), `the_first_death`
(shipped off); since Story 5.1 (2026-12-09) the tutorial's three stops, `tutorial_bar` (a bar counter with tankards), `tutorial_fireplace` (the hearth, two empty stools) and `tutorial_entrance` (the front door open on daylight): Pillow placeholders (`python tools/ui/make_placeholder_panels.py tutorial_bar tutorial_fireplace tutorial_entrance`), swapped the same way; the New Game intro's six slides (the Priors, the Forgetting, you, the letter, the road, the map):
`in game` since 2026-11-28 as AI-generated inked art (`assets/ui/panels/intro_<id>.png`, 1920x1080, Gemini Nano Banana
2.1 through the n8n v2 pipeline, jobs `intro_<id>`; source and disclosure in that folder's LICENSE-SOURCE.md); the
2026-11-07 placeholders (`placeholder_intro_<id>.png`, `tools/ui/make_placeholder_intro.py`) stay as the rollback; its words
in the "Chronicle" style since 2026-11-28 (`intro.json` `text_style`: Simonetta body, the opening words in Mate SC gold
capitals), the game's first bundled fonts (`assets/fonts/`, SIL OFL 1.1; Story 25.20's UI fonts can build on them); New Game's map table (2026-11-08, `scripts/world/map_table.gd`): the stock
`table.glb` is real, the scroll's paper, its two rollers and the window's frame are `placeholder` (plain shapes built in
code: a noise-textured box, cylinders, dark bars), to be replaced by modelled pieces. Sources: 04_Art_and_Interaction:42-66, EPIC_PROGRESS:9,206-252,329-346,
05_REVEAL_REWORK_PLAN:99.

### 7.7 VFX

Fire burn states (dormant, high, low, dying) and the last fire going out at the end of a run; teal
rune and hourglass glow; glowing floor runes for interaction (the fireplace's built, 25.23); the hall's
light (25.23, V10 and V11: moods today / moody_a / moody_b and six day phases as data in
`game_config.json`, `scripts/game/tavern_lighting.gd`; warm pools from the hearth, torches, candles,
the board's sconces and a bar pool; window spot lights, leaded panes and additive light cards (`tools/tavern/gen_window_light.py`), the fake god rays,
since volumetric fog shafts don't render under the orthographic camera; the picks are Raphael's); coin burst; minigame target glow;
speech-bubble pop and fade; hex reveal animation (lift, tumble, flip, settle), which the
WorldMapBoard doesn't have yet. Sources: EPIC_PROGRESS:132-140,252, 03_STORY_BIBLE:116,
session.md:40-51, 02_STATE:23.

### 7.8 Key art and marketing

Kickstarter visuals = **reveal + tarot art + pillar** (02_STATE:50). K1–K3 inked key art exists
(§6).

### 7.9 Open decisions that change the counts

1. **Who makes the tarot art:** a commissioned artist ("Guilo", EPIC_PROGRESS:426) or the
   Nano Banana prompt set (03_STORY_BIBLE:67-68)? That's 78+ images either way. The July art brief
   says each card gets "a permanent commissioned portrait" (art brief:28).
7. **End-of-Day Reveal panels:** focused 2D portrait panels, "a returning adventurer, alone,
   named, no numbers". They're campaign-blocking per the art brief (:23,31). Are they the tarot
   portraits reused, or their own paintings?
2. **Tarot variants:** how many reversed and evolution cards, and are `_wounded` / `_dead` separate
   paintings or overlays? This decides whether the set is 78 or 200+.
3. **Classes:** 4 (`shiningsun`, commit `ba86178`), 5 (`classes.json` here) or 6
   (`game_config.json`:27)? Each class needs a character model and portraits.
4. **Portrait style:** painterly Ghibli (04_Art_and_Interaction:17-20) vs pixel + Berserk shadow
   (01_VISION:50-52). The locked inked look (08 §1) may settle it.
5. **Beast-kin:** are they visual (their own models and portraits) or text only?
6. **Settlements:** max 10 (01_VISION:37) vs 20–30 (07_World_Design:37). This decides how many
   capital and landmark pieces the map needs.

---

## 8. On disk but unused (81 files)

Don't remake these unless the game starts using them. If a wave needs one (for example roads for
`missing_caravan`), move its row into the right section first.

| Folder | Unused files |
|---|---|
| `hexagons/roads` | 15 (all) |
| `hexagons/rivers` | 12 |
| `hexagons/rivers/waterless` | 15 (all) |
| `hexagons/coast/waterless` | 5 (all) |
| `hexagons/props` | 10 (22 before Story 25.29) |
| `hexagons/nature` | 8 (12 before Story 25.29) |
| `hexagons/blue` | 5 (6 before Story 25.29) |
| `furniture` | 3 (`candle.obj`, `crate.glb`, `stairs_wide.obj`) |
| `characters/kaykit_skeletons` | 4 (all) |
| `hexagons/base` | 3 |
| `characters/kaykit_adventurers` | 1 |

---

## 8.1 Audio placeholders (Stories 24.1-24.3, 2026-12-09)

19 sounds in `assets/audio/placeholder/` (`placeholder_*.wav`, PCM16 mono 22050 Hz, loops with a `smpl` chunk), all **made in
code** by `tools/audio/gen_placeholder_audio.py` (seeded: the same files every run) and **project-owned** (`LICENSE-SOURCE.md`
there). Each is a key in `data/sound_manifest.json` with `placeholder: true` and its recipe as the source: five ambience layers
(room tone, fire, murmur, rain/wind, the pillar's hum), seven music beds (morning, day, evening, late night, reveal, menu,
exterior) and seven reveal cues (open, success, failed, wounded, the death's sting, the held death tone, the new day). A real
recording or score replaces one by its manifest path; no code changes (Story 25.24). Raphael's music reference: Caves of Qud.

**The Bard's first real song (2026-12-09):** `assets/audio/music/bard_tavern_last_song.ogg`, "The Tavern's Last Song",
**AI-generated with Suno** from a prompt written here, downloaded as MP3 by Raphael, cut into a loop (the whole song, a
3 s rest, `loop=true`). Played through `data/narrative/bard.json` `music_path` (not the manifest: the Bard's own key).
**Licence: non-commercial until Raphael confirms the plan it was made on** (`LICENSE-SOURCE.md` there). Remake or
replace it before a public demo or the Kickstarter; declare the AI audio in Steam's content survey.

## 9. Sources unknown (ART-6)

*Added 2026-09-24 (Story 25.1).* Every third-party pack folder now has a `LICENSE-SOURCE.md`. KayKit
(Adventurers, Skeletons, Dungeon Remastered 1.1, Medieval Hexagon 1.0) and Kenney are **CC0**, and
`TavernCounterCircular.glb` is project-owned. The files below have **no known source or licence**.
**Replace them, or find their source, before anything ships** (Steam/Kickstarter credits, and Steam's
AI-content disclosure).

| File(s) | Folder | In use? | Note |
|---|---|---|---|
| `barrel.glb`, `bench.glb`, `crate.glb`, `table.glb` + `*_albedo.png` | `environment/furniture` | yes (not crate) | PBR albedo textures; not KayKit |
| `Chair 3.obj`, `Chair 5.obj` | `environment/furniture` | yes | from a `chair.blend`; `.mtl` missing |
| `stonefireplace.jpg` | `environment/furniture` | no | |
| `barbarian.jpg`, `drow-girl.jpg`, `fighter-girl.jpg`, `healer.jpg`, `mage portrait.jpg`, `rogue.jpg`, `unnamed.jpg`, `fighter.png`, `healer.png`, `mage.png`, `rogue.png` | `portraits` | the PNGs, via `portrait_socket.gd` | JPGs carry Picasa metadata |
| `fighter.png`, `knight.png`, `mage.png`, `rogue.png` | `characters/portraits` | no | |
| `coins.mp3`, `cointinkle.wav` | `audio/sfx` | yes (`sfx_manager.gd`, through `data/sound_manifest.json` since Story 24.3) | still unknown (2026-12-09): the manifest says source unknown, placeholder |
| `tavernbackgroundimage.png` | `ui` | no (MainMenu used it until 2026-11-30) | replaced by `main_menu_background.png` (N11, §6) |
| `fire/log.png` | `ui` | yes (fire minigame) | |
