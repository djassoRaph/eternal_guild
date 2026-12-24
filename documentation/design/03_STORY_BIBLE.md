# Eternal Guild — Story Bible (DRAFT)

**Status: DRAFT.** Written by Claude from session memory, 2026-06-09. This is
the first time the narrative foundations exist on paper instead of in Raphael's
head. **Every section needs his pass.** Items marked ⚑ are Claude filling gaps
with proposals, not recorded decisions.

---

## 1. The Priors

A lost civilization whose ruins surround every settlement. Their mark is
**teal** — luminous runes carved in stone that still glow faintly. Nobody
living can read them fluently. Their artifacts concern *time*: hourglasses,
generational cycles, the patience of stone.

⚑ Proposed framing: the Priors did not fall to war or plague. They *completed
something* and left. What they completed is the campaign-length mystery. What the player
learns: the pillars are seals, and where one goes dark a Demon King rises
(`narrative-design.md`). The player never
gets a lore-dump; understanding accretes across runs.

The tavern stands on Prior stonework — the hourglass pillar (Phase-1 asset).
It is rooted in the cellar and rises through the middle of the main hall, inside
the round bar. Early on only a worn stub shows above the floor; each tavern
upgrade reveals more of it, the building literally revealing its foundations as
the player invests in it. Fully revealed, it is the hall's centrepiece: a
rune-banded shaft, a glowing teal hourglass, a broken crown. *(Decided
2026-09-24, from the commissioned tavern artwork.)*

## 2. Den Fa

A Prior-remnant advisor figure. Publicly: a quiet, weathered counselor —
secretly one of the King's advisors. He stands outside the tarot deck. He
keeps the Prior pillar network: he finds guild masters, steers them toward
their pillar, and makes sure the seals hold (`narrative-design.md`).

Missions carry a `mission_source` flag: **King-sanctioned** (official, safer,
political) versus **Hidden** (Den Fa's own errands — Prior sites, things the
crown must not know). The player slowly realizes the Hidden missions are
assembling toward something.


## 3. The legacy loop

*2026-12-17 (Raphael): the hourglass is not the engine of the loop and Den Fa
does not own one. The pillar's hourglass is its look, nothing more (as the GDD
decision log of 2026-06-23 already said).*

*2026-12-18 (Raphael): the tavern survives because it is linked to the Prior
ruins. Each settlement's tavern is a different one, and the Priors' stones always
make the same one. That is why the hall is the same in every run
(`14_TAVERN_UPGRADES.md` §7). The game never says so.*

One adventurer from the ending roster becomes the next run's protagonist,
opening a new tavern in a different settlement. **Max 10 settlements.** Each
settlement is a chapter; the full campaign is the guild's name spreading across
the map, generation by generation. Replayability comes from legacy, not
proceduralism — the world map is generated once per run and never regenerated.

## 4. Tarot as roster

- **22 Major Arcana** — named story adventurers with full Journey Through the
  Arcana arcs (see 06_Character_Design.md for the system and the Gareth case
  study).
- **56 Minor Arcana** — supporting cast, procedurally flavored, no written arcs.
  The road still marks them, and any of them can turn out to be the hero
  (GDD, *Every adventurer has a journey*, 2026-12-24).
- **The World (XXI)** is the player's card — the old soldier in the Prior-rune
  circle. (Standing decision, overridable.)
- **Suit tinting** (standing mechanical hook, overridable): Swords → sacrificial,
  Cups → bonded, Wands → blaze-of-glory, Pentacles → survivor. Suit colors an
  adventurer's behavior at the moment it matters most.
- Full 78-card portrait prompt set exists (eternal_guild_tarot_portrait_prompts.md).
  Test batch validated 2026-06-09 — style holds across the set.

## 5. The player's journey — a run, dreamed out

*(⚑ This whole section is the proposed arc of one settlement-run, written
2026-06-09 at Raphael's request. The brewing ladder and the farmland grant are
NEW design — flagged as such. Validate before any of it touches code.)*

**Days 1–10 — Embers.** The tavern is one room and a cold fireplace. Two or
three patrons a night. The player learns the rhythm: wood, fire, beer, gold.
The first adventurer hired is barely affordable — a Page, a nobody with a
Minor Arcana card and a flaw. The first missions are errands: deliver a
message, gather herbs at the water's edge. The first reveal is small and
almost always kind. The game is teaching the ritual before it earns the right
to break it.

**Days 10–30 — The first tax.** Pressure arrives. Wages plus the looming
1000-gold tax force the first real choices: hire a third adventurer or stock
beer? Take the Hidden mission Den Fa quietly slides across the bar — better
pay, worse odds? Somewhere in here, the first wounded return happens, and the
player learns the reveal can hurt. The tax payment is the act break.

**Days 30–60 — A name.** The guild is known now. The King's notice arrives as
`mission_source: king` contracts — escorts, patrols, formal work with seals on
it. The roster grows toward its economic ceiling. A Major Arcana adventurer
walks in for the first time — someone with a *story*, whose card will evolve.
Tavern upgrade tier 1: the cellar is opened, and the first Prior stones show
in the excavation. Den Fa starts visiting more often.

**Days 60–90 — Heavy lifting.** High-tier missions: three-adventurer parties,
real danger ratings. This is where the death beat earns its design — the
player has had these people for sixty days. The reveal is now the night's
weather: some evenings golden, some evenings you count the silhouettes twice.

**The farmland grant (⚑ NEW).** Recognition made material: the local town
delegates a parcel of farmland to the guild. Not a farming minigame — a
*production choice*. The player assigns the land: **hops** (cheaper beer,
better margins), **orchard** (cider — new patron tier, better tips), and
eventually **vines** (wine — slow, expensive, the prestige drink that draws
the kind of patron who carries rumors and story hooks). The brewing ladder
beer → cider → wine is the tavern's visible status arc, the same way the
excavated pillar is its visible mystery arc. The land is worked by off-roster
hands; it costs gold and time, not new gameplay verbs. **Scope note: this is
one production-choice screen and three resource lines, not a farm sim. If it
grows past that, cut it.**

**The master's dojo (⚑ IDEA, 2026-11-30, Raphael: "somewhere down the line in
the story a master will want to open a dojo in the area", a quest line or a
random event, "to help build like the farm"; rules added the same day).** A
travelling master runs a dojo near the guild. Raphael's rules:

- **Only if the map has one.** The dojo is a place on the world map, a hex,
  not a building at the tavern (a new World Gen v2 monument kind beside the
  watchtower and the Hermit's Tower). The map is generated once at New Game,
  so a run either has a dojo near the guild or it doesn't: no dojo, no master.
  The map table's "Work nearby" lines can show it when the player picks where
  to start.
- **The agreement waits for reputation.** Once the guild reaches a reputation
  tier, the master offers an agreement: the guild's low-level recruits go
  through him first (Raphael: "so low level guys go through him first to clear
  out low level individuals"). **He trains them and weeds them out** (decided
  2026-11-30): a new recruit below a set level spends some days at the dojo
  before taking contracts and comes back stronger; the ones who can't take it
  wash out and leave the guild (they leave; nobody dies at the dojo).
- **Optional.** The player can refuse the agreement, or end it later, and play
  the whole run without it. Nothing forces a recruit through the dojo.
- **How he first shows up.** He can visit early as one of the hall's
  disturbances (Story 14.4; those only come while reputation is under 50, so
  this is him sizing up the guild before any agreement is possible), or
  through rumours about the dojo hex. A short quest line can lead up to the
  agreement: clear the ground round the dojo, fetch what he needs.

⚑ Also open: which tier (suggestion: Trusted, 50, right after his early
visit); what the agreement costs (a fee per recruit, or a share of their first
pay); how many days the training takes and what it raises; who the master is
(an original character; homage candidates: the dojo of masters from *Kenichi:
The Mightiest Disciple*, or the old master from *Dragon Ball*, by the rules of
`10_HOMAGE_CAST.md`). **Same scope rule as the farmland: one place on the map,
one quest line and one agreement, not a training sim.**

**The tournament (⚑ IDEA, 2026-11-30, Raphael: "like dragon ball, you can send
out your best adventurer to the 'tournament' of the year").** Once a year a
fighting tournament is held in the land's city (World Gen v2's `city`), and the
guild may send one adventurer, usually its best. Proposal: it is a special
contract on the board, so it uses the normal dispatch (`send_on_mission`) and
comes back at the Reveal like any other, the Bard telling the fights (Story
9.5). The fighter is away for the travel and the bouts, so the guild works
without its best for a few days; that is the price. A win brings gold and a lot
of reputation; a bad loss means injury, not death (⚑ proposal). Optional, like
the dojo. The wink is in `10_HOMAGE_CAST.md` §4. ⚑ Open: the game counts days,
not years, so "once a year" needs a rule (a fixed day every N days, or once a
run); who may enter (one fighter, or a pair); whether a dojo-trained recruit
can enter. **Scope rule: one contract type and one date, not a fighting
game.**

**Endgame of a run.** The Hidden missions converge on a Prior site. The King
asks for the guild's five best for the Demon King's realm. The Tarot is read
over the credits, five cards for five fates, and the player chooses one
adventurer, who steps forward. The next settlement unlocks. The tavern empties; the fire goes
out for the last time; the legacy begins again somewhere new.

## 6. Tone reference

Grimgar melancholy, Spiritfarer's cosy-about-death, Ghibli warmth indoors,
Mignola shadow outdoors. The reveal is the game's heartbeat; everything in
this bible exists to make the person walking through that door matter.
