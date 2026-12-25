# Eternal Guild — The Town Layout Plan (outside, v2)

**Status: PLAN, 2026-11-30.** Raphael picks a direction first (§8), then the build goes one slice at
a time (§6). **2026-12-01: the camera is picked ("Perspective") and step 1 is built (§5.1,
committed 8858e91). The layout questions (§8) are settled the same day: this layout at full size,
the square moved east, the airship port on the south-east bluff, the fountain kept.**

**2026-12-03: the layout is built** (the ground, river and waterfall, roads, all houses and shops
re-placed, farms, orchards, fields, a pasture; stand-ins for the ruins and the church stones):
`tools/exterior/town_v2_plan.py` (the numbers), `terrain_v2.py` (the ground), `gen_town_v2.py` (the
scene), `tools/blender/village_kit/export_farm.py` and `export_bridge.py` (the new pieces). Run the
three in that order, then let Godot import. `gen_town.py` is the old town's and must not be re-run.
**Changed from the plan (Raphael, 2026-12-03):** no plank footbridge and no mill on the bank: the
**mill bridge**, a wide three-arch stone bridge at (9, -25) with the mill house on its own platform
beside the road (people walk past it, not through it), its wheel in the east channel, the river
widened there. Left: the town gate, town hall, church, sawmill, airship port, the real ruins.

Raphael, 2026-11-30: the outdoor town is too cramped; he wants it spread out like a real village
(four reference images, §2) and a better camera while walking around outside.

**The plain point**

- **Today:** 20 buildings packed into 36 × 64 m, houses 2.5–3 m apart on a comb-shaped street grid,
  a straight 3 m stream, and the tavern alone on an empty hill. The walls stop you at 94 × 72 m.
- **Proposed:** the tavern stays exactly where it is. The walkable valley grows to 200 × 160 m
  (×4.7). The town sits round a bigger market square, with curving lanes and ~29 houses that have
  room for yards and gardens. There's a real river with a waterfall and a stone bridge, three
  landmarks on high ground (the Prior Ruins, a church, the airship port), and fields, orchards and
  forest at the edges.
- **Camera:** perspective instead of flat orthographic, 30° field of view, tilted 40°, 38 m back.
  The player stays centred and the view leans a little toward where he walks; the wheel zooms
  between 24 and 56 m. Anything standing between the camera and the player fades out.

| Picture | File |
|---|---|
| The proposed layout (the sketch) | `11_town/11_town_v2_sketch.png` |
| **The look to aim for** (picked by Raphael 2026-12-24, "Town 2 it is!"; the built town redrawn: stone terraces and stairs under the tavern, reeds and rocks on the river, yards, haze in the pines). **Built 2026-12-24** (tracker row 25-42): the terrace and its stair, our own trees and stones, the river bank, the yards, the smoke and the light. Not built: the ruins beside the tavern, the farmhouse behind it, the low yard walls | `11_town/11_town_redraw_2026-12-24.jpg` |
| Today's layout, every object plotted from the scene file | `11_town/11_town_now_plot.png` |
| Today in-game: spawn, bridge, square, streets, dusk, top-down, zoom limits | `11_town/11_town_now_shots.jpg` |
| The camera: today vs the ortho fallback vs the proposal (zoom in, zoom out, dusk, door, bridge, street) | `11_town/11_town_camera_options.jpg` |
| The camera as built (2026-12-01, the game's own camera): spawn, walking, bridge, square, zoom in/out, behind a house with the fade off/on, dusk | `11_town/11_town_camera_built.jpg` |

The sketch is drawn by `tools/exterior/town_v2_sketch.py` (pure Python and Pillow, seeded, so it
can be re-run). All of the plan's numbers sit at the top of that file, and its lot placer is a first
draft of the one the v2 generator would use. Godot frame everywhere: x is east, z is south, and
north (−z) is up in every picture.

---

## 1. What's there today (recon, read-only)

### 1.1 The layout

| Thing | Where (x, z) | Size / notes |
|---|---|---|
| Walls (`Bounds`) | x −48…46, z −26…46 | **94 × 72 m** walkable; the terrain mesh runs 170 × 144 m |
| The tavern (A1) | (−25.2, 11), on the plateau at y 0 | door on its east face; "Press E" zone at (−20.65, 10); spawn (−19.6, 10) |
| The slope | crest at x ≈ −9 (wiggles ±4) | a 5 m ramp down to the valley at y −3 |
| The stream | x = 5 + 2·sin(z/13) | ~3 m of water, north to south, nearly straight |
| The path | door → bridge, straight, 24 m | cobble ribbon |
| The bridge | x 3.4…9.4 at z 10 | a small wooden footbridge (`a6_bridge`) |
| The square | (17.5, 8), radius 7 | fountain, 2 tents, crates |
| Streets | a comb: east to x 43.6, north to z −24.5, south to z 44.5, two cross lanes | `a6_town_streets.gltf` |
| Buildings | 16 houses + smithy (36.5, −6.7), pottery (36.5, 21.3), watermill (9.2, −14), fountain | the houses use only **3 of the 12** kit variants (H01, H08, H11) |
| Spacing | median gap to the nearest house **2.7 m** (min 2.5 = the generator's floor) | 87 buildings per hectare |
| Tavern yard | two farm plots (−26, 25.8) and (−25.5, 33.2), firewood, wheelbarrow, sacks, bucket | |
| Forest | 522 nature-kit pieces, 124 inside the walls | an even scatter, no clumps or clearings |
| Life | 6 villagers (guard, merchant, old woman at posts; local, farmer, traveller on loops), the cat | hand-set waypoints, not a navmesh; the cat's stroll is a baked animation |
| Tavern → square | 43 m | 9 s at the player's 5 m/s |

What the shots show (`11_town_now_shots.jpg`): the town reads as a carpet of touching roofs, the
streets are hidden under the eaves, the tavern's hill is a big empty lawn with scattered rocks,
and the top-down shot shows the grid, the straight stream and the even forest.

### 1.2 The assets (`09_ASSET_INVENTORY.md` §2 is out of date)

§2 still lists the KayKit village, but Story 25.35 replaced it. What `ExteriorWorld.tscn` actually
instances:

- **village_kit** (Quaternius, CC0, rough-baked): H01, H08, H11, S_smithy, S_pottery,
  S_watermill (wheel turned by `water_wheel.gd`), S_fountain.
- **nature_kit**: all 22 pieces (pines, broadleaf, dead and twisted trees, bushes, ferns, grass,
  rocks).
- **custom**: `a1_guild_tavern`, `a6_exterior_terrain` (16k tris, trimesh collider), `a6_bridge`,
  `a6_town_streets`.
- **KayKit props**: tent, crate_A_big, crate_open, barrel, sack, wheelbarrow, bucket_empty,
  resource_lumber; plus `furniture/barrel.glb`.
- **Characters**: `Villager.tscn` ×6, `TheCat.tscn`.

**On disk and useful for v2:** the nine unused house variants (H02–H07, H09, H10, H12, including
three-storey H05 and H12), `d1_prior_ruins`, `d20_prior_pillar`, `d21_standing_stones`,
`d8_hermit_tower` (all map scale, so check their size before using them on the ground), and
`h3_firewood_*`.

### 1.3 How it's built today (the pipeline v2 extends)

- `tools/exterior/exterior_terrain.py`: the ground as one function h(x, z), plus PLAY, PATH,
  BRIDGE, SQUARE and TAVERN_RECT. The test fixture `test/fixtures/exterior_heightfield.json` comes
  from it.
- `tools/exterior/gen_town.py`: rewrites the scene's village, streets glTF and forest. It re-runs
  from git `BASE_REV d97b977`, so hand edits made to the scene after that commit are lost on a
  re-run.
- **The terrain mesh builder is not in the repo.** It's `a6_builder.py` (with
  `write_heightfield.py`) in `eternal_guild_art/pipeline_ref/scratch_snapshot_2026-10-04/`. Bring
  it into `tools/exterior/` before v2.
- `tools/blender/village_kit/`: the house and shop builder (`qhouse`, `qshops`, `qmill`, `qrough`,
  `qexport`), run through the live Blender.
- `scripts/world/exterior_look.gd`: the materials, the light per day phase, the lamps and braziers.
  It owns the kit materials at runtime, which is where the camera's fade would go (§5).

### 1.4 The camera today (`scripts/camera/exterior_camera.gd`)

Orthographic, size 25 (wheel 15–40). `_ready()` forces the rotation to (−30°, 45°, 0). It follows
`player + (15, 20, 15)` with a lerp of 5 per second. At size 25 it shows about 44 m across and
50 m deep.

1. **The player is not centred.** The offset doesn't match the 30° tilt, so the camera aims 13 m
   north-west of him. He walks in the bottom quarter of the screen (77% down) and sees little of
   what's toward the camera. (The scene file's own camera is the true isometric 35.26°; the script
   overrides it.)
2. **Flat.** At 30° in orthographic nothing gets smaller with distance, so the roofs make a carpet
   and the town has no depth or far landmarks.
3. **Nothing handles occlusion.** In the town, the roofs south-east of the player cover him.

---

## 2. What the references share

| Ref | What it shows |
|---|---|
| A, an illustrated village map | houses round a market square with stalls and a fountain; a temple on a hill up a long stair; a river with a waterfall, a sawmill and a fisher's dock; a south gate; fenced farmland |
| B / C, a top-down hillside hamlet, day and night | dirt roads that branch and wind; houses in loose clusters along them; orchards, terraced fields, a ruin on a rocky ridge, forest edges; lanterns along the roads at night |
| D, an inked isometric town | a plaza with a fountain, a river with a stone bridge, a castle ruin on a hill, scattered fields |

The six rules v2 takes from them:

1. **Space.** Houses sit 6–15 m apart, with yards, gardens and fences between them. The core is
   dense and the edges are sparse; today's town is the same density everywhere.
2. **Organic roads.** One main road runs through. Lanes curve off it and follow the ground, and
   tracks go out to the fields and landmarks. No grid.
3. **A centre.** A market square with a fountain and stalls, and the town hall on its edge.
4. **Landmarks on high ground,** each at the end of a road: a temple up a stair (A), a ruin on a
   ridge (B, D).
5. **Water.** A real river with a stone bridge (D), and a waterfall and mill (A).
6. **Edges.** Fields, orchards and forest belts at the rim, and the road leaving through a gate (A).

The title screen (`assets/ui/main_menu_background.png`, the tavern at dusk) adds a seventh: **the
tavern stands apart on its rise above a winding road.** v2 keeps it there and makes the road wind.

---

## 3. The proposed layout

![the v2 sketch](11_town/11_town_v2_sketch.png)

| # | District | What's in it | Assets: have / new |
|---|---|---|---|
| 1 | **Tavern Hill** (plateau, y 0) | the tavern where it is, its yard, the two plots as a kitchen garden, two walled fields, an orchard. An open meadow between the tavern and the river keeps the view down to the town | have: tavern, plots, nature kit (orchard = small broadleaf) · new: low stone walls |
| 2 | **Ruin Ridge** (+8 m, north-west) | the **Prior Ruins** on a rocky ridge, reached by a track past the cemetery clearing (gen_town's planned memorial). Landmark 1, and the story's own ruins next to the tavern (World Gen v2 reserves them beside it). **2026-12-01 (Raphael): a dungeon-like building, a large pillar-chapel; adventurers come and go from it** (E30) | new: E30, the ridge cliff in the terrain |
| 3 | **The river** | 7–9 m wide, winding; a **waterfall** off the north cliff into a pool; a **stone arch bridge** on the tavern road; a plank **footbridge** by the mill for a walking loop | have: plank bridge (`a6_bridge`) · new: stone bridge, waterfall FX, the river bed in the terrain |
| 4 | **Market square** | radius 12 m (today 7), moved 18 m east to (36, 4) so the riverside has room; fountain, six coloured market tents, lamps round the rim, the **town hall with a tower** on its north side | have: fountain, tents (KayKit, placeholder) · new: town hall, coloured tents |
| 5 | **Mill quarter** | smithy, watermill on the river, sawmill by the waterfall | have: smithy, watermill · new: sawmill (kitbash) |
| 6 | **North lane** | homes with gardens, climbing toward the stair | have: kit houses |
| 7 | **Church Hill** (+5 m, north-east) | a church with a bell tower at the top of a long stair. Landmark 2, seen from the square. "Church" because Epic 23's city hub and the map's `town_b` (a church round a D20 Prior pillar) already use the word | new: church, stair |
| 8 | **East road** | homes that thin out toward the **town gate**, where the road leaves the map; a back lane and a pasture lane branch off | have: kit houses, pottery · new: gate with banners, fences |
| 9 | **South fields** | hedged fields at angles, a farmstead with a barn | new: barn, crop rows (MultiMesh) |
| 10 | **Airship bluff** (+3 m, south-east) | mooring mast, a stone landing quay (a wooden deck until 2026-12-11), the airship moored. Raphael's wish of 2026-11-04: an airship port instead of a river dock | new: mast, deck, airship (the biggest unknown; a concept first) |

**Numbers (now → proposed)**

| | Now | Proposed |
|---|---|---|
| Walkable area | 94 × 72 m = 6,800 m² | 200 × 160 m = 32,000 m² (×4.7) |
| Houses | 16 (3 variants) | ~29 (all 12 variants; bigger ones near the square) |
| Other buildings | 4 (smithy, pottery, watermill, fountain) | 11 (+ town hall, church, sawmill, barn, gate, airship port, the Prior Ruins) |
| Nearest house (median) | 2.7 m | 3.7 m (houses come in pairs; the real change is the next line) |
| Buildings per hectare | 87 | ~31 (a town footprint of 1.1 ha instead of 0.23) |
| Door → square | 43 m | 58 m, 12 s on foot |
| Square → church / gate / airship | — | 73 / 67 / 80 m |
| Door → the ruins | — | 80 m |

**Layout rules**

- **The tavern doesn't move,** and neither do its door, spawn, "Press E" zone or interior link. Its
  tests and the hall's way out keep working.
- **A density gradient:** 2.5–4 m between houses round the square, 6–10 m along the lanes, 12 m
  and more at the edges. The placer's gap grows with the distance from the square.
- **Every lane ends somewhere:** the church stair, the sawmill, the gate, the airship, the ruins,
  the farmstead. No dead ends into forest.
- **You never see a wall at the edge.** Forest belts, the ridge and waterfall cliffs, fences and the
  gate close the valley. The invisible walls stay at the new PLAY rect as a backup. Outside it, the
  shaded backdrop is seen but not walked.
- **Sightlines:** from the tavern door you see down the road to the bridge, and from the square
  you see the church and the ruins.
- **Lanterns** line the tavern road, the main road and the square's rim (refs B/C at night).
  `exterior_look` already makes lamp posts and braziers; v2 feeds it the road splines.

---

## 4. Who does what: Python, Blender (MCP), Godot

| Tool | Does | Builds on |
|---|---|---|
| **Python** (pure, re-runnable, `tools/exterior/`) | the plan's data (the sketch's numbers become `town_v2_plan.py`); terrain v2 as h(x, z): plateau, valley, ridge, church hill, bluff, the river bed from a spline, the waterfall cliff; road splines → one ribbon glTF; the **lot placer** (houses face lanes, gaps by district, 12 variants, reasons logged); forest **clumps** (seeded, with clearings) as MultiMesh data; villager posts and walking loops along the lanes; the heightfield fixture for the tests; **the sketch, re-drawn after every change** for review | `exterior_terrain.py`, `gen_town.py` (v2 = a new script with its own base, not a re-run from d97b977), `town_v2_sketch.py` |
| **Blender** (MCP, live) | the terrain mesh from h(x, z) (river bed, cliffs, stair cut, denser where you walk, sparse in the backdrop); new pieces with the village_kit chain and the rough pass (T-2): **town hall + tower, church, stone arch bridge, town gate with banners, low stone walls and fence segments, coloured market tents, lamp posts, sawmill, barn, airship mast + deck + airship**; a ground-scale Prior Ruins if `d1` is map scale | `a6_builder.py` (moved into the repo first), `tools/blender/village_kit/` (qkit, qhouse, qshops, qrough, qexport); the 2 m Quaternius grid |
| **n8n + Gemini** (2D, optional) | concepts for the two new hero pieces before modelling: the airship and the church | `tools/n8n/asset_prompts.json`, `08_ASSET_PROMPT_PACK.md` |
| **Godot** | the generated scene; the collider; trees as MultiMesh with trunk colliders only near paths; visibility ranges (far buildings and trees drop out); the waterfall (scrolling shader + foam particles), the river's flow direction, fog and haze retuned for the new distances; the **new camera** (§5) and the **occluder fade** in `exterior_look`'s kit materials; villagers' new posts and loops (a navmesh only if loops get too long to hand-place); the cat's stroll moved; tests | `exterior_look.gd`, `exterior_camera.gd`, `villager.gd`, `tools/tavern/bake_tavern_navmesh.gd` (pattern), failsafe Tests 8, 9, 16, 17, 72, the villager checks and the heightfield fixture |

---

## 5. The camera proposal

**Recommended: a perspective camera.** The view has depth, landmarks rise at the top of the
screen, and it reads like the references and his Octopath shot for the outside (H-3).

| Setting | Value | Why |
|---|---|---|
| Projection | perspective | depth; the far houses shrink; landmarks show |
| Field of view | 30° (vertical) | narrow enough to keep the illustrated, near-isometric feel |
| Tilt | 40° (eases to 46° when zoomed out) | sees the streets between roofs; flatter tilts showed more roof than street |
| Yaw | 45°, fixed | the same side as the hall; the kit fronts and the tavern door face it. No rotation for now |
| Distance | 38 m default; wheel 24–56 m | 24 m frames the square; 56 m shows the whole core |
| Target | the player + 1 m up, **centred** | fixes today's 13 m offset |
| Look-ahead | up to 3 m toward where he walks, eased over ~0.6 s | shows more of where he's going |
| Follow | a critically damped spring (~0.25 s), 0.3 m dead zone | smooth, no drift when he stands still |
| Bounds | the target is clamped so the frame never shows past the backdrop | |
| Occlusion | anything between the camera and the player fades in a soft circle round him (a dither in the kit materials `exterior_look` already owns; the tavern's material too) | the one problem every close camera showed |
| Optional | a soft far blur (`CameraAttributesPractical`) | tilt-shift miniature feel; measure its cost |

**At 38 m** the view is about 28 m wide at the bottom, 38 m at the player and 52 m at the top. It
reaches 12 m behind him and 27 m ahead. That's about as much ground as today, but centred, and the
player is ~90 px tall at 1080p (today ~67).

**Checked against screenshots** (`11_town_camera_options.jpg`, taken in today's town):

- 38 m in the square and the east street: the depth and the receding river work. **But in today's
  packed town, the foreground roofs cover the bottom third.** The spacing (§3) and the fade both
  fix that; perspective without them would be worse than today.
- 24 m (zoom in) frames the square well, and 56 m (zoom out) is a good overview.
- At dusk the lamps and windows read well.
- At the door, the tavern fills the left and the road leads the eye to the bridge.

**Fallback (cheap, ~10 lines): keep orthographic but fix it.** Size 30, tilt 40°, and place the
camera along its own view (`basis.z × 40`) so the player is centred (shot `C1_ortho40_s30`). Pick
this if he wants the hall's flat look outside too, or as a stopgap before the town is rebuilt.

**Not now:** free rotation (Q/E; the town's fronts and the art face one side) and camera presets
per place (the square, the bridge, the ruins vista as Area3D triggers; a nice later touch).

### 5.1 Built (2026-12-01; Raphael: "Perspective")

- `scripts/camera/exterior_camera.gd`, rewritten: every number in the table above (the tilt runs
  36° at 24 m → 46° at 56 m, so ~40° at 38 m). It snaps onto the player on arrival, then follows him
  with the spring, dead zone and look-ahead. The frame slides back inside the terrain mesh (its
  extent read from the scene's `Terrain` node), so no void shows at the walls even fully zoomed
  out. `game_config` key `exterior_camera`: `"perspective"` (also when absent) or `"ortho"` (the
  fallback above: centred, size 30, 40°). The key isn't in `game_config.json`, so the default
  applies.
- `scripts/camera/occluder_fade.gd` (new, the camera's child). **It differs from the table:** it
  fades the whole piece, not a circle. Every 2 frames it tests three lines of sight (feet, chest,
  head) from the camera to the player against each nearby kit building, the tavern and each forest
  piece (groups `village_kit`, `nature_kit`), using each piece's box in its own frame. A piece on a
  line fades through `GeometryInstance3D.transparency`, so `exterior_look`'s materials are never
  touched and the shadow stays. It fades to **0.92**: Stage D at 0.72 and 0.85 showed a murky x-ray
  of the house's inner walls, and 1.0 lost the house altogether. A dithered "screen-door" fade
  would hide the inner walls, but needs the kit shaders changed; revisit if the faint ghost bothers
  him.
- `scripts/world/exterior_look.gd`: the haze's depth range moves with the camera's
  `frame_distance()` (it was set for a camera ~29 m away), so it starts just past the player at
  any zoom: 43 m at the default 38 m, 29 m zoomed in, 61 m zoomed out.
- Failsafe Test 76 (13 checks): the scene's camera, perspective by default, the yaw and tilt, the
  player centred, the zoom limits, the tilt range, the fade on and off, the look-ahead, the terrain
  edge, the ortho switch and a typo, the haze hook.
- Stage D (`11_town_camera_built.jpg`, the game's own camera in today's town). Read it knowing the
  town is still the packed one: the fade does its job behind houses, but the real fix for the
  foreground roofs is the spacing (§3).
- Not done: the devlog drivers (`F:/GAME I AM MAKING/devlog/2026-11/drivers/`, outside the repo)
  still aim with an ortho `size`, which a perspective camera ignores; they frame by distance only
  until they get a perspective path.

---

## 6. The steps, in order (stop after any of them)

0. **Raphael picks** (§8): the layout, the camera, the square's move.
1. **The camera** (independent; testable in today's town): a new follow (perspective, centred,
   look-ahead, zoom, bounds) and the occluder fade. Stage D: walk the door → bridge → square →
   streets, day and dusk. It fixes the second half of his ask straight away. **Built 2026-12-01
   (§5.1), waiting for his verdict.**
2. **The plan in Python:** `exterior_terrain_v2.py` and `town_v2_plan.py` from the sketch's
   numbers; `a6_builder.py` moved into the repo; the sketch re-drawn. Nothing in the game changes.
3. **The spread-out town with what we have:** the terrain v2 mesh (river, waterfall cliff, hills)
   built in Blender; gen_town v2 lays out the existing buildings (all 12 house variants, smithy,
   pottery, watermill, fountain) along the new lanes, regrows the forest in clumps, writes the road
   ribbons; villagers and the cat re-placed; tests updated. **This is the "spread out" milestone,
   with no new art.**
4. **Landmarks as stand-ins:** the Prior Ruins (`d1`, sized), the stone bridge (the first new piece:
   it's on the main road), placeholder blocks for the town hall, church, gate and airship, so the
   sightlines can be judged in-game.
5. **New pieces in Blender, by payoff:** town hall + tower → church → gate → stone walls and fences
   → coloured tents → lamp posts → sawmill and barn → airship (after its concept).
6. **Polish:** the waterfall FX, the night lanterns along the roads, fog and haze retuned, the
   optional far blur, sound by place (river, market, mill).
7. **Docs, in the commit that ships each slice:** `09_ASSET_INVENTORY.md` §2 (already out of date,
   §1.2), `02_STATE_OF_THE_BUILD.md`, `EPIC_PROGRESS.md` (Epic 25, after Story 25.35).

---

## 7. Risks

| Risk | What to do |
|---|---|
| **Performance:** ~45 buildings, ~1,000 trees, a bigger terrain | trees as MultiMesh; visibility ranges; shadow distance; measure against the town budget from Story 25.31 (200 visible / 500 shadow draws) |
| **The walk feels long** (58 m to the square, 80 m to the ruins) | the plan's numbers scale: a 0.8× variant is one constant in the sketch |
| **The re-layout moves things other code relies on:** villager posts and loops, the cat's baked stroll, Tests 9/16/17/72, the heightfield fixture, the devlog drivers' spots | update them in the same slice; the tavern's door and spawn don't move |
| **Old saves keep the player's outdoor spot** (Story 11.2: Continue outside at the same spot) | after v2 that spot can be inside a house or the river: fall back to the spawn when the saved spot isn't on walkable ground |
| **Hand edits are lost:** `gen_town.py` re-runs from d97b977 and drops later edits to the scene | v2 is a new generator with its own base; diff the scene after `93c38ff` (the editor re-save) before the first run |
| **The editor has `ExteriorWorld.tscn` open** (its `~RF*.TMP` files are in the folder) | close it in the editor before generating, or a save there overwrites the generated scene |
| **Orthographic → perspective** changes the haze distances, the size of 3D labels and speech bubbles, and the devlog drivers' `aim()` (an ortho size) | retune them in step 1; the drivers get a perspective path |
| **The airship** has no concept, and it's the largest new model | it goes last; a mast and deck alone already read as a port |
| **The Prior Ruins and the monuments are map-scale models** | check their size; a ground-scale ruin may be its own piece |

---

## 8. Open questions for Raphael

*Answered 2026-12-01 by Claude at Raphael's request ("answer the town layout questions in §8"),
except 2, which is his; **Raphael kept all four the same day ("Keep them").** §8 is settled.*

1. ~~**The layout:** this one, a smaller variant (0.8×), or a different arrangement (say, the river
   on the other side of the tavern)?~~ **This one, at full size (200 × 160 m).** It fits all four
   references' rules and keeps the tavern where it is. Its walks are short: 12 s from the door to the
   square, 16 s to the ruins. The 0.8× variant stays the fallback, used only if the performance
   measure (P1) fails or the walks feel long in play. Moving the river to the tavern's side would cut
   the tavern off from the town and from the view down the road that the title screen shows.
2. ~~**The camera:** perspective (recommended) or the orthographic fallback?~~ **Perspective**
   (Raphael, 2026-12-01; built, §5.1).
3. ~~**The square moves 18 m east,** to give the riverside room. OK?~~ **Yes, to (36, 4).** The
   river widens from 3 m to 7–9 m and gets a bank, so a square at today's (17.5, 8) would sit on the
   new bank. Nothing pins it there: slice 3 re-places the villagers, the cat, the props and the tests
   anyway, and the tavern, its door and the spawn don't move.
4. ~~**The airship port:** on the south-east bluff (the sketch), or near the tavern (the guild's own
   mooring)?~~ **The south-east bluff.** It balances the map (the ruins north-west, the church
   north-east, the port south-east, the tavern west), gives the south lane somewhere to go, and
   leaves Tavern Hill to its fields (after the grant, `12_FARM_AND_BREWING.md`), the cemetery and the
   ruins' track. A guild mooring by the tavern can come later as an upgrade if dispatch ever flies.
5. ~~**The square's centre:** keep the fountain, or an old Prior pillar like the map's towns
   (`d20_prior_pillar`, which `town_b` already puts by its church)? The pillar would tie the town to
   the Hourglass Pillar in the hall.~~ **Keep the fountain** (E21, in game). References A and D both
   centre their squares on one. And since 2026-12-01 the Prior Ruins are the dungeon-like
   pillar-chapel (E30): one big Prior pillar on the ridge reads stronger than a second one in the
   square.

---

## 9. The item list: everything 3D the town needs, and who makes it

*Added 2026-12-01 (Raphael: "plan the items for the town layout so we have all the 3D Godot Blender
stuff").* One row per item, grouped by kind. IDs reuse the BMAD asset catalogue
(`F:\bmad - shiningsun desktop\_bmad-output\planning-artifacts\asset-catalogue.md` §4–§7: A = tavern
exterior, E = town, C = map); new items continue at **E23**. `09_ASSET_INVENTORY.md` §2 carries the
same IDs as its checklist.

### 9.1 What the tools can do today (checked 2026-12-01)

- **Blender 4.5.2** is connected through MCP for Blender, but its add-on is behind (protocol 15 vs 17:
  `uvx mcp-for-blender install-addon`, then re-enable it). **Every asset library (Poly Haven,
  Sketchfab, Poly Pizza) and every generator (Tripo, Hunyuan3D, Hyper3D, Meshy) is switched off.**
  So every row below is a **scripted build** (route R1): Quaternius kit pieces assembled by the
  `tools/blender/village_kit/` scripts, plus the `qprops` primitives (box, lathe, blob). Libraries or
  Tripo are options only if he switches them on (§9.9).
- **The two kits are much bigger than what we use.** *Medieval Village MegaKit*, 176 pieces in
  `eternal_guild_art/downloads/quaternius/village/glTF/`: `Roof_Tower_RoundTiles`, `Wall_Arch`,
  14 `Stairs_Exterior_*`, `Prop_WoodenFence_*`, `Prop_MetalFence_*`, `Prop_ExteriorBorder_*` (low
  walls), `Prop_Wagon`, `Prop_Vine*`, balconies, `Roof_Wooden_2x1_*` (shed roofs), 8 door types.
  *Stylized Nature MegaKit*, 68 pieces, of which we use 22. Unused: `TwistedTree_3-5`,
  `DeadTree_4-5`, `Bush_Common_Flowers`, flowers, short and tall grass, clover, mushrooms, 11 pebbles,
  10 `RockPath_*` stepping stones, `Plant_7`.
- **Builders already written:** `qhouse` (any house size on the 2 m grid, 1–3 storeys, stone /
  plaster / timber), `qshops` (smithy, pottery, `logpile`), `qmill` (mill house, **a separate wheel
  object**, fountain), `qfarm` (**fenced hop yard, kitchen garden with a scarecrow, hay bale**; written
  for Story 25.36, never exported), `qprops` (anvil, forge, barrels, rack, grindstone, pots, shelves,
  kiln), `qrough` (the rough pass), `qexport`, `qtavern`.
- **Python writes glTF without Blender:** `gen_town.py` already writes the street ribbons. The old
  terrain builder (`a6_builder.py`, outside the repo) depends on a deleted scratch path and the
  tavern builder. **v2 writes the terrain from Python too**, a height grid straight to glTF, so it's
  re-runnable with no Blender in that loop.
- **The weight of the kit buildings** (measured): houses H01–H12 run 17k–88k tris (mean 42k; H05 88k),
  the smithy 41k, the pottery 29k, the watermill 46k, the tavern 88k, and trees 3k–9.5k (twisted
  trees 9.5k). The catalogue's contract says ≤ 8,000 for a walkable building; the rough pass
  densifies the edges. Godot already makes LODs for these imports (`meshes/generate_lods=true`,
  checked on H05 and Pine_1). v2 has ~43 buildings (~1.6M tris) and ~1,000 trees, so **budget and LOD work is an item of its
  own (P1–P4)**, measured, not guessed.

**Where things go.** Kit-built buildings: a function in `tools/blender/village_kit/`, exported to
`assets/environment/village_kit/S_<name>.gltf` (like `S_smithy`). Small kit pieces we place in
bulk (fences, walls, stairs): `village_kit/P_<name>.gltf`. Extra nature pieces: `nature_kit/`. New
bespoke models: `assets/environment/custom/<id>_<name>.gltf`. Every building: group `village_kit`,
a box collider (`Body`), `roof_tint` and `glow` metadata (the look tints and lights it, and the
camera's fade knows it).

### 9.2 Ground and water

| ID | Item | Have | How it's made | Size · budget | Slice |
|---|---|---|---|---|---|
| A6 v2 | **Terrain v2**: the tavern plateau (y 0), the valley (−3), Ruin Ridge (+8, a rocky cliff face), Church Hill (+5), the airship bluff (+3), the north highland and the waterfall cliff, the river bed cut from the spline, the plunge pool | v1 (170 × 144 m, 16k tris) | **Python**: `exterior_terrain_v2.py` (h(x, z), from the sketch's numbers) → `terrain_v2.py` writes the glTF directly: a 1 m grid where you walk, 4 m in the backdrop; meshes `terrain` (grass), `terrain_cliff` (new: rock), `terrain_water`; a coarser `-colonly` copy for the collider. **Godot**: swap `Terrain/TerrainMesh`; the heightfield fixture re-written | 280 × 240 m (200 × 160 walked + backdrop) · ≤ 90k tris | 3 |
| A6 v2 | **Road ribbons v2**: cobbled main road and square, dirt lanes, tracks | v1 (`a6_town_streets`) | **Python** (`gen_town` `write_streets` pattern) from the road splines: meshes `terrain_paths` (cobble), `terrain_dirt` (new), `terrain_track` (new) · **Godot**: `exterior_look` GROUND maps the two new names to a dirt material | ≤ 20k tris | 3 |
| E23 | **The river's flow**: water that moves downstream | `ext_water` shader (still) | **Python**: the water mesh's UVs run along the spline · **Godot**: `ext_water` scrolls along UV.y; faster at the falls | — | 3 |
| E24 | **Waterfall**: a sheet of water off the north cliff into the pool, foam and mist | — | **Blender** (`qwater.py`, new; primitives): a curved, segmented sheet with UVs down the fall, a foam ring · **Godot**: `ext_waterfall.gdshader` (scroll + streaks), `GPUParticles3D` mist, a sound emitter; `scenes/world/props/Waterfall.tscn` | 6 m wide × 9 m fall · ≤ 2k tris | 6 (a plain sheet in 4) |
| E25 | **River banks**: stepping stones by the footbridge, pebbles and rocks along the banks, cliff boulders | `Rock_Medium_1-3` | **Blender**: export the unused `RockPath_*` and `Pebble_*` (`qexport` list) · **Python** scatters them along the banks · **Godot**: MultiMesh | ≤ 600 tris a piece | 3 |

### 9.3 Crossings

| ID | Item | Have | How it's made | Size · budget | Slice |
|---|---|---|---|---|---|
| A6b | **Stone arch bridge** on the tavern road | — (`a6_bridge` is a plank footbridge) | **Blender** (`qbridge.py`, new): one or two arches (a `qprops.lathe`-style arch ring in `MI_RockTrim` stone), a deck of `Floor_UnevenBrick` tiles, `Prop_ExteriorBorder` parapets, the rough pass; a `-colonly` ramp and deck | 12 × 4 m · ≤ 12k | 4 |
| A6 | **Plank footbridge** by the mill | `a6_bridge` (7.7 m) | reuse, stretched to 11 m in Godot (or re-exported 11 m long from `qbridge`) | — | 3 |
| E26 | **Church stair**: ~20 steps up Church Hill, with landings | — | **Blender** (`qcivic.py`): chained `Stairs_Exterior_Straight` + `_Platform` pieces, border walls · **Python** cuts the hill to fit · a `-colonly` ramp so the player walks it | 3 m wide, 10 m run | 5 |

### 9.4 Buildings

| ID | Item | Have | How it's made | Size · budget | Slice |
|---|---|---|---|---|---|
| E11 | Houses H01–H12 | ✔ (only 3 used today) | re-placed by `gen_town_v2.py`, all 12 variants; bigger ones near the square | as built | 3 |
| E7 / E19 / E20 / E21 | Smithy, pottery, watermill, fountain | ✔ | re-placed (the mill's wheel in the new river) | as built | 3 |
| A1 | The guild tavern | ✔ | **stays exactly where it is** | 88k | — |
| E27 | **Town hall + clock tower** on the square's north side | — | **Blender** (`qcivic.py` `town_hall`): `qhouse` 12 × 8, 2 storeys (stone ground floor, timber above, the big round door facing the square), a 4 × 4 tower of 4 storeys with `Roof_Tower_RoundTiles`, a clock face (lathe disc), a balcony; the rough pass · `glow` at the door | 13 × 9 m, tower 16 m · ≤ 30k after decimation | 5 |
| E5 | **Church + bell tower** on Church Hill | — | **Blender** (`qcivic.py` `church`): an 8 × 14 stone nave (`Wall_UnevenBrick_Window_Thin_Round`, a round door), a 4 × 4 bell tower with `Roof_Tower_RoundTiles`, a bell (lathe); concept first (n8n, §9.8) | 8 × 15 m, tower 18 m · ≤ 30k | 5 |
| E17 | **Town gate + toll post** on the east road | — | **Blender** (`qcivic.py` `gate`): two 4 × 4 stone towers (3 storeys, tower roofs), a `Wall_Arch` span with a walkway, banner cloths (planes, the town's colour), wall stubs, a small toll booth (`qhouse` 4 × 4, 1 storey) | 14 m across, 12 m tall · ≤ 25k | 5 |
| E28 | **Sawmill** by the waterfall | — | **Blender** (`qmill.py` `sawmill`): an open shed (`Corner_Exterior_Wood` posts, `Roof_Wooden_2x1_*`), a saw bench and blade (`qprops`), log piles (`qshops.logpile`), a second wheel (`qmill.wheel_object`, turned by `water_wheel.gd`) | 9 × 6 m · ≤ 15k | 5 |
| E29 | **Barn + farmstead** | — | **Blender** (`qfarm.py` `barn`): a 10 × 6 timber barn (`Wall_Plaster_WoodGrid`, `Door_8_Round`, a 6 × 10 roof), hay bales (`qfarm.haybale`), a cart (`Prop_Wagon`) | 11 × 7 m · ≤ 15k | 5 |
| E30 | **Prior Ruins: a dungeon-like building, a large pillar-chapel**, on Ruin Ridge. Raphael, 2026-12-01: *"the prior ruins will have something else rather than an hour glass; it'll be a dungeon like building, adventurers will come and go from it, like a large pillar/chapel."* So: no Hourglass twin. A big old Prior structure, half pillar and half chapel, with an entrance that leads down into the dark, where adventurers walk in and out | the map's `d1_prior_ruins` is 1.7 m across (map scale) | **Concept first** (n8n, §9.8), then **Blender** (`qruins.py`, new): Prior stone (`Wall_UnevenBrick`, `Wall_Arch`, the rough pass), the pillar-chapel body, a large doorway and a stair down, rubble round it; a `spawn_point` / `interact_point` empty at the door for the adventurers coming and going. **Open:** how it ties to dispatch (who walks in and out, and when), and to the catalogue's F section (the dungeon and dig under the tavern) | large, readable from the square; size from the concept · ≤ 30k | 4 |
| E22 / C15 | **Airship port + the airship** | — | **Blender** (`qport.py`, new): a 14 m timber mooring mast (lattice posts and braces, a platform, `Stairs_Exterior` up it), ~~a deck on stilts (`Floor_WoodDark`, `Prop_Support`)~~ a stone landing quay (Raphael, 2026-12-11: "rather than a wooden platform id prefer a stone one"; fieldstone, corner piers, a parapet, a stone stair along its front), gangway, cargo (crates, sacks); the ship: an envelope by `qprops.lathe`, a gondola from kit floors and walls, rigging lines. **Concept first** (n8n); Tripo only if he switches it on · **Godot**: `airship_bob.gd` (a slow bob and sway), rope `Path3D`/lines to the mast | mast 14 m; ship 26 × 7.5 m · ship ≤ 20k, mast ≤ 8k | 5 (last) |
| E1 | **Cemetery walls + gate** (the clearing is already reserved; since Story 19.2, 2026-12-04, `gen_town_v2.py` emits the `Cemetery` node there with placeholder walls and stones) | — | **Blender**: `Prop_ExteriorBorder` ring + a gate from `Prop_MetalFence_Ornament` · the gravestones are Epic 19's (E2/E3), not this plan's | r 8 m · ≤ 5k | 4 |

### 9.5 Edges, fences and farmland

| ID | Item | Have | How it's made | Size · budget | Slice |
|---|---|---|---|---|---|
| E31 | **Low stone walls** (field walls, the church yard, the cemetery) | kit piece, not exported | **Blender**: export `Prop_ExteriorBorder_Straight1/2` + `_Corner` as `P_` pieces · **Python** lays them along polylines (2 m steps, slight jitter) · **Godot**: MultiMesh per piece; a thin box collider per run | ≤ 400 tris a piece | 3 |
| E32 | **Wooden fences** (pasture, yards, gardens) | kit pieces + `qfarm.fence` | **Blender**: export `Prop_WoodenFence_Single` / `_Extension1/2` · **Python** along polylines, gates left open | ≤ 300 a piece | 3 |
| E33 | **Hedgerows** along the south fields | `Bush_Common` | **Python** rows of `Bush_Common` / `Bush_Common_Flowers` (exported) · MultiMesh | — | 3 |
| E14 | **The guild's hop yard + kitchen garden** (the walled fields by the tavern) | `qfarm.hopyard` / `garden` / `haybale` written, never exported. **Built and rendered 2026-12-01**, then **refined the same day** (Raphael: "it's cute, but we need to refine it a little bit"): the wood is the kit's textured `MI_WoodTrim` (UVs mapped onto the trim sheet's wood bands, `_wood_uv`), the fence is the kit's `Prop_WoodenFence` (the town's fence, E32) with a gate standing open, posts and poles lean a few degrees, the hop rows are hilled, two leaf greens and clusters of cones, plank-edged beds of mounded soil, two-tone cabbages, pumpkins with stems, a water butt by the gate, rolled and twined hay bales. Now 21,352 tris (hop yard), 4,660 (garden), 576 (a bale). Render `11_town/11_town_qfarm.jpg` (the game camera's angle). Leaves, soil and crops keep flat colours (`F_*`) | **Blender**: export `qfarm` (`S_hopyard`, `S_garden`, `S_haybale`), joined into one mesh each · **Godot**: the `F_*` materials need entries in `exterior_look`'s `KIT_TINT` (it tints the kit's `MI_*` / `P_*` and nature materials, so the wood and fence are already covered) · replaces the two brown placeholder plots | 6 × 6 m each · ≤ 22k | 4 |
| E44 | **Crop fields** (wheat, cabbage rows) on the south and east fields; static dressing (the catalogue's E13 is the crops' growth states, `12_FARM_AND_BREWING.md` §4) | stub boxes | **Blender**: two or three crop clumps (`qfarm`-style primitives, ≤ 300 tris) · **Python** fills each field polygon along its row angle · **Godot**: MultiMesh, visibility range ~60 m | — | 6 |
| E16 | **Orchards** (west of the tavern, south of the square) | `CommonTree_*` | **Python** grid of `CommonTree_*` scaled ~0.55 and tinted · MultiMesh · fruit later | — | 3 |
| E34 | **Pasture** dressing | — | fences (E32) + hay bales (`qfarm.haybale`); animals later, if wanted | — | 6 |

### 9.6 Street life and the square

| ID | Item | Have | How it's made | Size · budget | Slice |
|---|---|---|---|---|---|
| E35 | **Coloured market stalls** round the fountain (6) | KayKit tent (placeholder) | **Blender** (`qstreet.py`, new): 4 posts, a striped canvas roof (a curved plane, stripes in a texture), a counter with goods (`Prop_Crate`, `qprops.pot`, barrels); one model, colour per stall via `roof_tint`-style metadata | 3 × 3 m · ≤ 3k | 5 |
| E36 | **Lamp posts and lanterns** along the tavern road, the main road and the square | code placeholders in `exterior_look` | **Blender** (`qstreet.py`): an iron post and lantern (emissive glass) · **Python** writes the points along the road splines · **Godot**: `exterior_look` puts the model where its placeholder was and keeps its light and flicker | 3 m · ≤ 600 | 5 |
| E10 | **Notice board** on the square (contracts, "Listen for work") | — | **Blender** (`qstreet.py`): a roofed board on two posts with pinned papers; an `interact_point` empty | 2 × 2.5 m · ≤ 1.5k | 5 |
| E12 | Street props: carts, crates, barrels, sacks, wheelbarrow | KayKit + kit `Prop_Wagon` / `Prop_Crate` | re-placed by `gen_town_v2.py` (by the smithy, the mill, the stalls, the gate) | ✔ | 3 |
| E37 | **Benches, flower boxes, vines** on house fronts | kit `Prop_Vine*`, nature flowers | **Blender**: a bench (`qprops.box`); export the vines and flowers · **Python** sprinkles them on lots by the square | ≤ 500 | 6 |

### 9.7 Nature, Godot systems and performance

| ID | Item | How | Slice |
|---|---|---|---|
| N1 | **Forest in clumps** (~1,000 pieces): pines on the ridge and highland, broadleaf lower down, clearings | **Python** (the sketch's clump scatter) → MultiMesh per piece type; trunk colliders only within 4 m of a path or field | 3 |
| N2 | **Ground scatter**: grass, flowers, clover, mushrooms by paths and fences | export the unused nature pieces; **Python** scatter; MultiMesh with a ~30 m visibility range | 6 |
| G1 | **`gen_town_v2.py`**: writes ExteriorWorld v2 from `town_v2_plan.py`: buildings (the sketch's lot placer), the specials, MultiMesh data, the walls, villagers' posts and loops, the cat's stroll; the tavern, door and spawn untouched; its own base (not d97b977) | 3 |
| G2 | **`exterior_look` v2**: ground materials for dirt and cliff rock; roofs, windows and door glows for the new buildings (their metadata); lamp posts from the road points | 3–5 |
| G3 | **Villagers**: posts at the stalls, the gate, the smithy, the church; loops along the lanes (waypoints as today); a navmesh only if loops get too long to hand-place | 3 |
| G4 | **Sound by place**: the river, the waterfall, the market, the smithy, the mill (`AudioStreamPlayer3D`; the sounds come from the S catalogue) | 6 |
| G5 | **Tests**: Tests 9 / 16 / 17 / 72 and the heightfield fixture re-pointed at v2; new checks: nothing on a road or in the river, every lane reaches its landmark, the walls close the valley | 3 |
| P1 | **Measure first**: the v2 scene's visible tris, draws and frame time at the default zoom, day and dusk (the 25.31 town budget: 200 visible / 500 shadow draws) | 3 |
| P2 | **Visibility ranges**: buildings fade out past ~110 m, trees past ~80 m, scatter past ~30 m | 3 |
| P3 | **Shadows** for perspective: the sun's distance and splits fitted to the 24–56 m zoom | 3 |
| P4 | **Decimate only if P1 says so**: a Decimate (collapse) step after the rough pass in `qexport`, LOD0 ≤ 20k a house; the rough look checked side by side first | 3 |

### 9.8 2D first (n8n + Gemini)

Three hero pieces get a concept sheet before modelling (the house pipeline in `08_ASSET_PROMPT_PACK.md`):
**the airship and its mooring mast** (C15/E22), **the church** (E5) and **the Prior Ruins' pillar-chapel**
(E30, its dungeon entrance on show). The town hall and the gate can
go straight to the kit. Prompts describe the look in our own words (the `10_HOMAGE_CAST.md` rule 4
applies to any reference).

### 9.9 Choices that change this list

1. **Switch on Poly Haven** in the Blender add-on (CC0): real rock and cliff models for Ruin Ridge
   and the waterfall cliff instead of scaled kit rocks. Free, and the add-on needs its update first.
2. **The airship by Tripo** (image → 3D from the concept, costs credits) instead of the scripted
   lathe-and-kit build.
3. **The square's centre** (§8 question 5): the fountain stays, or a Prior pillar (`d20`, ground scale:
   a new piece, in E30's Prior stone).

### 9.10 In order

- **Slice 3, spread out with what we have:** A6 v2 terrain and ribbons, E23 flow, E25 banks, the
  footbridge, all 12 houses and the 4 shops re-placed, E31–E33 walls, fences and hedges, E16
  orchards, N1 forest, G1–G3, G5, P1–P4. No new buildings, so the spacing can be judged first.
- **Slice 4, landmarks:** A6b stone bridge, E30 ground ruins, E14 hop yard and garden, E1 cemetery
  walls, a plain E24 waterfall sheet, grey blocks for the town hall, church, gate and airship.
- **Slice 5, new buildings by payoff:** E27 town hall → E5 church + E26 stair → E17 gate → E35
  stalls → E36 lamp posts → E10 notice board → E28 sawmill → E29 barn → E22/C15 airship port.
- **Slice 6, polish:** E24 waterfall FX, E44 crops, N2 scatter, E37 dressing, E34 pasture, G4 sound.

**Count:** 17 pieces to build in Blender (A6b, E1, E5, E10, E44, E14, E17, E22/C15, E24, E26, E27,
E28, E29, E30, E35, E36, E37), 4 new Python scripts (`exterior_terrain_v2`, `terrain_v2`,
`town_v2_plan`, `gen_town_v2`; the scatter, wall and fence layers live inside the last), 6 new
Blender script files (`qcivic`, `qbridge`, `qport`, `qruins`, `qstreet`, `qwater`) plus additions to `qmill`,
`qfarm` and `qexport`, and on the Godot side 2 shaders (waterfall, water flow), a waterfall scene,
the airship bob, and `exterior_look` and the tests.

### 9.11 Farming and brewing

Added 2026-12-01 (Raphael: *"the growing mechanic on top of that? … the transformation of hop into
beer. We'll need a container and all the artifacts for that too"*). The loop (plant, grow, harvest,
brew, ferment, casks, the bar) and its 3D pieces have their own doc: **`12_FARM_AND_BREWING.md`**.
Its §4 lists the pieces: E13 the hop yard's four growth states, H14 produce, H15 farm tools, E15 the
brewhouse pavilion on the tavern's brewhouse wing, E38 the brew copper, E39 the mash tun, E40 the
fermenting vats, E41 the casks and their rack, E42 the brewing tools and malt, and later E45 mead,
E46 cider, E47 wine.
