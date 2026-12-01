# Eternal Guild — Farming and Brewing (from hops to the bar)

**Status: plan, 2026-12-01; all seven decisions in §6 taken the same day. Nothing is built.**
**Full game only** (not the demo, as BMAD Epic 15 already had it). Every number is a DRAFT, kept in
data.
**Decided 2026-12-01 (Raphael: "Yes, light loop"): depth B, the light hands-on loop (§2).
Decided the same day ("After the grant"): farming starts only with the farmland grant. And ("Cold,
restore it"): the brewhouse starts cold and is restored for gold. And ("Buy at market"): malt is
bought at the town's market. And ("Yes, minigame"): harvesting has a short minigame (§2.1). And
("Just decoration"): the kitchen garden is decoration, not a crop line. And ("Full game"): none of
it goes into the demo.**

Raphael, 2026-12-01, looking at the refined hop yard (`11_town/11_town_qfarm.jpg`): *"the growing
mechanic on top of that? How are we going to plan that? Does the player just walk up to it and press
E and that's it? We didn't plan any of that part of the farming, and then the transformation of hop
into beer. We'll need a container and all the artifacts for that too."*

**The plain point**

- **Three sources already describe it, and they disagree.** The story bible (§5, 2026-06-09) makes it
  a production choice worked by hired hands ("not a farm sim, one screen"). BMAD Epic 15 has plots
  that grow a stage a day, E to plant and harvest, a harvest minigame and a crafting station. Raphael
  wants growth you can see and the hops-to-beer steps with their containers.
- **Recommended: a light hands-on loop.** Plant → grow (days) → harvest → brew → ferment (days) →
  casks → the bar's beer. About four E moments, each with a visible change in 3D. The day clock does
  the rest. No watering, no weeds. The Garden Manager takes the field work over later.
- **The 3D:** the hop yard in four growth states, harvest props, and a brewhouse **pavilion** built
  onto the tavern's existing brewhouse wing: copper, mash tun, fermenting vats, casks on a rack, each
  showing its state. Mead, cider and wine reuse the same machinery with their own sets.

---

## 1. What exists today

**In the game (code):**

- `GameManager.beer_stock`, in pints. `consume_drink()` is the single authority for drinking; today
  it knows only `"beer"`, and its comment already says to add mead, cider and wine there.
- Beer comes from the bar's stock screen (`tavern_management.gd` `buy_beer_pints`, about 1 gold a
  pint, cheaper in bulk) and sells at `beer_pint_price` (1 gold). Adventurers drink daily, and a
  shortage raises the death chance. Adventurers have a `drink_preference`: beer, mead or none.
- **The pattern to copy is the fire:** buy firewood, E at the hearth, a minigame, a visible fire.
- `scripts/minigames/harvest_minigame.gd`: an empty `HarvestMinigame` on `MinigameInterface`, a
  placeholder.
- The kit tavern (A1, `qtavern.py`) already has a **one-storey stone brewhouse wing with its own
  chimney** and hop vines on its walls. `exterior_look` lights a "brewhouse" window glow.
- The hall's back bar (B12) has a keg rack with taps, "beer and mead now, cider and wine later".
- `tools/blender/village_kit/qfarm.py`: the hop yard, the kitchen garden and hay bales, refined
  2026-12-01, not exported.

**In the design docs:**

| Source | What it says |
|---|---|
| `03_STORY_BIBLE.md` §5 (2026-06-09, flagged NEW) | The **farmland grant** (around Days 60–90): the town gives the guild a parcel. *"Not a farming minigame — a production choice"*: hops (cheaper beer, better margins), an orchard (cider: a new patron tier, better tips), vines (wine: the prestige drink, patrons who carry rumours). The brewing ladder beer → cider → wine is the tavern's visible status arc. Worked by off-roster hands; *"one production-choice screen and three resource lines, not a farm sim. If it grows past that, cut it."* |
| BMAD `epics.md` Epic 15 (post-demo) | FR-53 the grant is a lord's quest reward at **Trusted**. FR-54 grow (time-based, a minigame at harvest) → process (needs a building, time-based) → stock. FR-54b a **brewery must be built or bought** first. FR-54e a harvest minigame per crop, skipped once a Garden Manager is hired. FR-54f processing takes **N days a batch, passive, no minigame**. FR-55 home-made drink replaces bought stock unit for unit, with a capped surplus. FR-83 apiary → mead hall → mead. FR-77–82 each drink draws its own patrons and adventurer classes. |
| Stories 15.1–15.3 | 15.1 a saved `farmland` array (`plot_id`, `crop_type`, `growth_stage`, `max_stage`, `yield_amount`), crops in a data file, a stub mesh is fine, F12 readouts. 15.2 one stage a day; at full growth, interact to harvest (`EconomyBus.harvest_completed`); interact with an empty plot to plant. 15.3 a crafting station with a recipe panel; the drink goes to the bar's stock (`EconomyBus.drink_produced`). |
| Epic 16 | The Garden Manager (at Honored) automates the farmland (FR-66). |
| Asset catalogue | E13 farm plots + growth stages, E14 hop trellis + apiary, E15 brewery + mead hall, E16 orchard, cider press, vineyard, winery; H1 drink vessels, H2 kegs by drink, H14 produce (sacks and crates), H15 tools; S18 farm and brewing sounds. **No brewing equipment.** |

**Where they disagree:** the story bible says no new verbs and one screen; Epic 15 adds plant,
harvest and craft verbs and a minigame; Story 15.3's craft is instant, while FR-54f says a batch
takes days. §2 settles all three.

---

## 2. The loop (recommended)

```
 the land  →  plant  →  grow (days)  →  harvest  →  hops in store
                                                        │
 the bar's beer  ←  casks  ←  ferment (days)  ←  brew day  ←┘
```

| Step | The player | Time | What you see (3D) | What you see (2D) |
|---|---|---|---|---|
| **The land** | earns the grant (FR-53: a lord's quest reward at Trusted); **no farming before it** (decision 2) | — | before the grant, the walled fields by the tavern (`11_TOWN_LAYOUT_PLAN.md` §3, district 1) lie **fallow**: weeds, a broken fence, no gate. The grant clears them into the hop yard | a letter in the hall's mail |
| **Plant** | E at an empty plot → choose the crop (hops; later more) → pays for rhizomes | — | bare poles and strings | the plant panel |
| **Grow** | nothing | one stage a day (Story 15.2), at the night's rollover | the plot's model swaps: bare → shoots → half-grown → ripe with cones | hover: the crop, its stage, days left |
| **Harvest** | E at a ripe plot → a short harvest minigame (FR-54e; decided, §2.1) for a bonus, or Esc for the base yield | — | the plot goes back to bare poles; hop sacks pile up by the brewhouse | "+4 sacks of hops" |
| **Restore the brewhouse** (once) | the brewhouse wing starts **cold** (decision 3). E at its door → "Restore the brewhouse: N gold" (FR-54b "built or bought") | — | cold: boarded door, the lean-to fallen, a cracked old vat and a dull copper under dust · restored: the pavilion up, the vessels clean, smoke ready in the chimney | the restore panel (the price, what it unlocks) |
| **Buy malt** | walk to the market square; E at the grain merchant's stall (the town's Merchant villager already stands at a stall) → buy sacks of malt (decision 4). They're delivered to the brewhouse: no carrying | — | the malt pile by the brewhouse grows | the market panel (price, sacks, the store's count) |
| **Brew day** | E at the restored brewhouse → choose a recipe (House Ale: hops + malt) → starts it if a fermenting vat is free | the boil is instant | the copper steams, the vat fills | the brewing panel: recipes, vessels, days left |
| **Ferment** | nothing | N days a batch (FR-54f) | foam on the vat, bubbling | the vessel's days left |
| **Casks** | E at the brewhouse (or automatic) | — | casks appear on the rack | "House Ale: 20 pints to the cellar" |
| **The bar** | nothing new | — | the hall's keg rack | the Ledger's beer line |

### 2.1 The harvest minigame (decided 2026-12-01: "Yes, minigame")

Built like the fireplace's (`scenes/ui/script/FireplaceMinigamePanel.gd`: a 2D panel, two short
phases, `minigame_completed(success, quality)`, and the 3D world answering each move). DRAFT:

- **E at a ripe plot** opens a 2D panel over the game (CanvasLayer, the paper style): a hop bine
  drawn hanging from its wire, ripe cones on it, a basket below.
- **Pick (about 12 seconds):** click or drag the ripe cones into the basket before the time runs out.
  Each cone that lands ticks the basket's fill bar.
- **The result:** quality = the share of the cones picked. Quality ≥ 0.6 gives **+1 sack** on top of
  the base yield (§3). **Esc or Close always gives the base yield: the minigame can only add,
  never take away.**
- **The world answers:** the plot's bines come down to bare strings, and the sacks land on the
  pile by the brewhouse.
- It fills the empty `HarvestMinigame` (`scripts/minigames/harvest_minigame.gd`, on
  `MinigameInterface`). The Garden Manager (Epic 16) skips it and takes the base yield (FR-54e).
- The same panel serves the later crops with their own drawing (apples off a branch, grapes into a
  basket).
- **2D art:** the bine, a cone, the basket and the panel's frame; code-drawn placeholders first,
  then the n8n pipeline (`08_ASSET_PROMPT_PACK.md`).

**So: does the player just press E?** Yes, at four moments (plant, harvest, start a brew, collect),
and each E changes something you can see. Between them the days do the work. That is Epic 15's shape
and the story bible's scale ("not a farm sim"): no watering, no weeds, no quality grades.

**The three depths, for the record:**

| Depth | What it is | Verdict |
|---|---|---|
| A. Hands do it all | One screen assigns each field; the drink shows up in stock. No E at the plots | the story bible's version; nothing to see or touch |
| **B. Light hands-on** | the four E moments above, an optional harvest minigame, growth and brewing on the day clock | **chosen** (Raphael, 2026-12-01: "Yes, light loop") |
| C. Farm sim | watering, weeds, seasons, quality, recipes | against the scope rule; not recommended |

**How it plays with what's there:**

- **Cheaper beer, better margins** (story bible): a home-brewed pint costs a fraction of a bought one
  (§3). Buying at the bar stays the fallback, so the farm is an upgrade, never a trap.
- **FR-55:** home beer is the same `beer_stock` (unit for unit), so the patrons, the adventurers'
  daily pint and the shortage rule need no change. The cellar's cap stops stockpiling.
- **The Garden Manager** (Epic 16, at Honored) plants and harvests at the base yield and skips the
  minigame. The Bartender already restocks the bar, so collecting casks can be his job too.
- **The ladder:** mead (an apiary; `mead` is already a drink preference), then cider (an orchard),
  then wine (vines). Each is a crop or hive, a processing step and its containers: new data and new
  3D, the same code.

---

## 3. Numbers (DRAFT; all in data)

| Thing | Proposal |
|---|---|
| Hop growth | 4 stages, 1 a day: ripe on day 4. A ripe plot waits (no rot) |
| Hop yield | 4 sacks a plot; +1 for a good harvest minigame |
| Plots | none before the grant (decision 2); the grant gives the walled fields: 3 plots (the hop yard and two more) |
| House Ale | 4 sacks of hops + 2 sacks of malt → 20 pints after 3 days in a fermenting vat |
| Malt | bought at the market (decision 4): ~2 gold a sack; up to 10 sacks a visit, so one trip covers several brews |
| Cost per pint | ~0.3 gold home-brewed, against ~1 gold bought |
| Restoring the brewhouse | ~100 gold, once (decision 3); offered from the grant on (no hops, no reason to brew) |
| Vessels | one fermenting vat with the restoration; a second one bought (an upgrade) |
| Cellar cap | 60 pints of home beer (FR-55's surplus cap) |

Data files: `data/farm/crops.json` (crop, stages, days per stage, yield, rhizome price),
`data/farm/recipes.json` (Story 15.3's shape: `output_drink`, `output_amount`, `inputs`, plus `days`
for FR-54f), `game_config.json` keys for the caps. Each has a fallback when missing, like the rest.

---

## 4. The 3D: every piece, and its state

IDs continue `11_TOWN_LAYOUT_PLAN.md` §9 (catalogue IDs where they exist, new ones from E38).
Routes as there: **Kit** = Quaternius pieces in a `village_kit` script, **Prim** = scripted primitives,
**GD** = Godot (shader, particles).

**The farm**

| ID | Piece | States it shows | How it's made | Budget |
|---|---|---|---|---|
| E14 | Hop yard (built, refined 2026-12-01) | — | `qfarm.hopyard`; export split in two: the **base** (fence, poles, wires, ridges) and the **plants** | 21k now |
| E13 | Hop yard growth states | **fallow** (before the grant: weeds, a leaning broken fence, no poles), then **4: bare** (strings only), **shoots** (knee-high), **half** (bines halfway up, no cones), **ripe** (full, cones) | `qfarm.hopyard(stage=n)` builds only the plants layer for stage n; `qfarm.fallow(w, d)` the before-grant field (nature-kit grass and weeds, a few fence lengths down); Godot swaps them on the plot | ≤ 12k for the ripe layer; fallow ≤ 5k |
| E14 | Kitchen garden | none: **decoration** (decision 6), always the same; it sits by the hop yard once the grant clears the fields | `qfarm.garden` | 4.7k |
| H14 | Produce: hop sacks, a wicker hop basket | the pile by the brewhouse grows with the store (1, 3, 6+ sacks) | Prim (`qfarm.py`: a sack by lathe, a basket) + KayKit `sack` | ≤ 400 each |
| H15 | Farm tools: hoe, basket, a hop ladder | dressing at the yard | Prim | ≤ 300 each |

**The brewhouse (the hops-to-beer artefacts)**

| ID | Piece | States it shows | How it's made | Budget |
|---|---|---|---|---|
| E15 | **Brewhouse pavilion**: an open lean-to on the tavern's brewhouse wing, so the camera sees the work (the smithy's open forge pavilion is the pattern, `qshops.smithy`) | **derelict** (before the restoration, decision 3: the lean-to fallen in, boards over the wing's door, a cracked old vat, a dull copper, cobwebs and leaves) / **restored and idle** / **working** (smoke from the wing's chimney) | Kit (`qbrew.py`, new: `Corner_Exterior_Wood` posts, a `Roof_Wooden_2x1` lean-to roof, `Prop_Support` braces), placed against A1's wing | ≤ 12k |
| E38 | **Brew copper**: a big copper kettle on a stone firebox, a hood and flue | cold / boiling (steam, a fire glow in the firebox) | Prim (`qbrew.py`: lathe kettle, `MI_RedBrick` firebox, hood) · GD steam particles, the firebox light | ≤ 3k |
| E39 | **Mash tun**: a wooden tub with a stirring paddle and a tap | empty / full (mash) | Prim (lathe tub in kit wood, staves and iron bands like `qprops.barrel`) | ≤ 2k |
| E40 | **Fermenting vat** (one, a second as the upgrade): a tall open oak vat with a lid and a ladder | empty / fermenting (foam, slow bubbles) / ready | Prim · GD foam shader on a top disc | ≤ 2.5k each |
| E41 | **Casks and a stillage** (the cask rack) | 0–6 casks on the rack, by the stock waiting | Prim (`qprops.barrel` at cask size, on a timber stillage) | ≤ 1k a cask |
| E42 | **Brewing tools and malt**: malt sacks, buckets, a funnel, a hop scoop, a cooling trough | dressing; the malt pile shows the malt in store | Prim + KayKit `sack`, `bucket` | ≤ 300 each |
| E35 | **The grain merchant's stall** at the market (one of the coloured stalls, `11_TOWN_LAYOUT_PLAN.md` §9.6): open malt and grain sacks, a scoop, a hanging scale | — | Prim + KayKit `sack` on the E35 stall | ≤ 3k |
| H2 / B12 | Kegs at the bar | in game (B12) | — | — |

**Later lines (same machinery, their own sets)**

| ID | Line | Pieces |
|---|---|---|
| E45 | Mead | an apiary of straw skeps on a bench (bees as a particle swarm); a honey press; darker mead casks |
| E46 | Cider | orchard trees in growth states (blossom, green, apples); a screw cider press; apple crates |
| E47 | Wine | vine rows on trellises in growth states; a wine press; small dark barrels; bottles |

---

## 5. Godot: the systems

- **`scripts/game/farm.gd`**, a child of GameManager like `DayClock` and the Mailbox: the plots, the
  store (hops, malt, later honey, apples, grapes) and the brewing batches. It saves through
  `GameManager.get_save_data()` / `load_save_data()` (the 15.1 `farmland` array, a `farm_store`
  dictionary and a `brew_batches` array), read back defensively. One source of truth: the scenes
  only read it.
- **The day clock moves it:** at the night's rollover, growth goes up a stage and each batch counts
  a day down. Signals on EconomyBus: `harvest_completed(crop, amount)` and
  `drink_produced(drink, amount)` (the names from Stories 15.2 and 15.3).
- **Outside:** each plot is an Area3D zone under ZonePromptUI (the one E owner) with a stage-mesh
  swapper; the brewhouse zone sits at the wing's door. The vessels show their state (steam, foam,
  casks).
- **UI**, 2D on a CanvasLayer in the paper style: the plant panel, the plot's hover line, the harvest
  minigame (fills the `HarvestMinigame` placeholder), the brewing panel (recipes, vessels, days
  left), "ready" markers as 2D screen overlays (the rule: never 3D glow), the Ledger's lines.
- **`consume_drink()`** grows a case per drink as mead, cider and wine arrive.
- **The Garden Manager** (Epic 16) plants and harvests by itself; the Bartender collects the casks.
- **F12:** every plot, the store and each batch readable (15.1), plus "grow a day" and "finish the
  batch".
- **Tests:** growth by day, harvest yields, a batch's days, the stock reaching the bar, save and load,
  the cellar's cap.

---

## 6. Decisions for Raphael

1. ~~**How deep:** B, the light hands-on loop (recommended), or A (hands do it all), or C (farm
   sim)?~~ **B, the light loop** (Raphael, 2026-12-01). This supersedes the story bible's "hands do
   it, one screen" (§5) for the guild's own fields; the scope rule still holds: no farm sim.
2. ~~**When farming starts:** from day 1 with the tavern's small hop yard, or only once the grant
   arrives at Trusted (FR-53)?~~ **After the grant** (Raphael, 2026-12-01). Until then the fields
   by the tavern lie fallow (E13's fallow state), so the grant is something you can see.
3. ~~**The brewhouse:** working from the start, or cold and restored for gold (FR-54b "built or
   bought"), an inheritance moment?~~ **Cold, restored for gold** (Raphael, 2026-12-01): E15 has a
   derelict state, and restoring it is a one-time E at its door (§2, §3).
4. ~~**Malt:** bought at the town's market (it gives the market a job), or folded into the recipe's
   cost?~~ **Bought at the market** (Raphael, 2026-12-01): E at the grain merchant's stall, the
   sacks delivered to the brewhouse (§2, §3, E35 in §4).
5. ~~**The harvest minigame:** yes (FR-54e), or a plain E?~~ **Yes** (Raphael, 2026-12-01): a
   12-second picking panel like the fireplace's; it can only add a sack, never take one (§2.1).
6. ~~**The kitchen garden:** dressing only, or a food line? (Nothing in the game serves food yet.)~~
   **Decoration** (Raphael, 2026-12-01): no plot, no E, no food line.
7. ~~**Demo or full game:** Epic 15 is post-demo. Does any of it move into the demo?~~ **Full game**
   (Raphael, 2026-12-01): Epic 15 stays post-demo. In the demo the fields stay fallow and the
   brewhouse stays cold, as scenery.
