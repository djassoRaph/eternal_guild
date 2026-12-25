# Eternal Guild — Talking to the town (lore drops)

**Status: a design note, 2026-12-05. Nothing is built. Every line, number and rule is Claude's DRAFT; Raphael rewrites any of it.**
Idea V5, **in the demo since 2026-12-05** (his words: *"Into the demo"*): Story 10.8, `10-8-the-town-remembers.md` in BMAD, roadmap
D11e. The townsfolk portraits (idea A14) stay his "post demo": the talk window shows each speaker's plate with initials until then.

Raphael, 2026-12-05, after asking how Starsector's narrative context and wording could apply here: *"we don't have 'factions' inside
Eternal Guild. But ... we have individuals characters and such ? portraits people to talk too. I'd like the player to get lore drops by
talking to villagers or people and so and such throughout the game"*.

**Why:** the world's past is written (the Priors, the hourglass, the guild before, Den Fa), but the player meets it only by chance: a
villager's bark overheard in passing, a grave in the cemetery. Nobody in town can be talked to. This makes the town the place where the
past is told, one piece at a time.

---

## 0. What we take from Starsector

Starsector's setting is a region cut off when the network that joined it to the rest of human space shut down. Everyone lives in the ruins
of a bigger civilisation they can't rebuild. Ours has the same shape: the Priors are that civilisation, the Forgetting is the fall, the
hourglass pillars are its network, and Den Fa is someone who remembers.

We take its method, not its words or its world:

1. **One subject, many mouths.** Each kind of person knows a piece and has a reason to tell it their way. Two of them disagree. Nobody has
   it whole; the player puts it together.
2. **Describe, then speak.** One line of what you see, then what they say.
3. **Always secondhand.** "My gran said", "a buyer in the capital". Only the hourglass, the graves and the dungeon are firsthand, and they
   say nothing.
4. **A ladder.** People say more as the guild becomes known.

**Factions without factions.** In Starsector a faction is mostly a shared way of seeing the past. Here each *kind of person* carries that
bias (§2) and speaks for something the narrative already has: the lord, the market, the road, family memory. If nations come (§8), they
add a second bias on top.

## 1. How it plays

1. A villager in town shows the E prompt when the player is near. E opens the talk window Den Fa's talk uses (Story 10.2,
   `speakers.json`), with the speaker's portrait: one line in italics, what you see; then one to three lines, what they say. No choices.
   One key closes it.
2. **The player asks nothing.** Each drop names its subject in its first words, so it makes sense heard in any order.
3. **One new drop per person per day.** After that, or when they have nothing new at this stage, they show no E and bark as before:
   the prompt itself tells the player there is something to hear. *(Story 10.8, TR-2: the first cut of §6, taken from the start. Small
   talk on E, so that E always answers, can come later.)*
4. **A drop is told once per run.** Any person of that kind can tell it; whoever is asked first does. Which one: the lowest stage first,
   then the order in the file. No dice, so loading a save gives the same drop as playing on.
5. **The overheard barks stay as they are** (`villager_barks.json`, Story 25.14). The barks are the town's mood; the drops are its
   memory. A villager being talked to doesn't bark.
6. **They talk to each other** *(2026-12-25, Raphael: "do they talk among each other?", "Build it")*. As the player comes into town, one
   or two pairs already stand face to face; when the player is near, they say two to four lines in bubbles, then part. Everyday things,
   or the guild's news: somebody died, a party came home, the tax is due. Two a day at most, each once a run. The lines, kept by Raphael 2026-12-25 ("Keep the lines"):
   `data/dialogue/town_chats.json`.

## 2. The kinds of people and their bias

The six townsfolk bodies that exist (`data/characters/townsfolk.json`). Each needs a portrait (A14) and a speaker in `speakers.json`. Until
a portrait is drawn, the window shows the plate with initials, as it does for any speaker without one.

| Kind (`townsfolk.json` id) | Speaks for | How they see the past | Who they quote |
|---|---|---|---|
| Farmer (`farmer`) | the land, the seasons | signs, weather, what works; a little superstitious | "my father" |
| Old woman (`old_woman`) | family memory | by people, not dates; the longest view in town | "my gran" |
| Guard (`guard`) | the lord | the official line, half believed | "the lord's records" |
| Merchant (`merchant`) | the market, the capital | what a thing is worth and who is buying it | "a buyer in the capital" |
| Traveller (`traveller`) | other towns | compares; sees the pattern no local can | "three towns back" |
| Townsperson (`local`) | the tavern's own past | gossip; knows a man who knew a man | "my uncle" |

Later kinds, once they have bodies: the Chapel's priest, a Mages' Guild clerk, a dwarf, an airship trader, a Crystalian
(narrative-design, Factions and Organisations).

## 3. The ladder

| Stage | When | What they say |
|---|---|---|
| 1 Stranger | from Day 1 | short and clipped: what anyone in town knows |
| 2 Known | reputation tier Known (Day 2 in the demo's pacing) | what they'd tell a neighbour |
| 3 Trusted | tier Trusted (Day 4 in the demo's pacing) | what they weren't saying |

This is narrative-design's tavern threshold (outside, clipped; inside, people open up), carried into the town: the town opens up as the
guild earns it. The tiers are `reputation_tiers` labels in `game_config.json`, as Den Fa's states use (`den_fa_state_tiers`).

### 3.1 The trail: the stones beside the tavern (Story 10.9, 2026-12-18)

The drops lead somewhere. Each one about the Priors or the hourglass is a clue. The third one heard in a run finds the Prior Ruins
beside the tavern, which the World Map hides until then: a line in Latest News, then the one who told it calls the player back and
says where, then a banner. Nothing counts the clues on screen: two odd things are just two odd things.

- The data: `trail` in `data/narrative/town_talk.json`. The six call-backs: `~ stones_<kind>` in `data/dialogue/townsfolk.dialogue`.
- A call-back follows §5, and: it says the stones are **beside the tavern**, with no direction and no kind of land (their hex differs
  each run: grass, forest, mountain or coast).
- It isn't a drop: it uses up nobody's day, and it plays once.
- What is inside the stones is Story 10.10.

## 4. The six subjects

Each subject: what is true, for the writer only (from narrative-design and the story bible, never said whole); then its six drops, one per
kind; then what the player can put together.

### 4.1 The guild before yours

**True:** a guild held this tavern before. It burned one night (narrative-design, Beat 15: "the night the last guild burned"); the
hourglass did not. Den Fa sat by its fire. Before it, other guilds (the legacy loop). The cemetery already hints at this
(`lore_graves.json`: *"A tall friend paid for this stone. He did not stay for the service."*).

| Kind | Stage | You see | They say |
|---|---|---|---|
| Old woman | 1 | *She answers without looking up.* | "There was a guild up there before yours. My gran sold them eggs. Paid on time, she said. Right up until nobody came down for the eggs." |
| Farmer | 1 | *He looks up the hill longer than he needs to.* | "That last guild up the hill burned, you know. Bad winter for it. Funny thing: the roof went, and that big glass of yours didn't even crack." |
| Guard | 1 | *He says it like it's written on a board somewhere.* | "Lord's records say your hall stood empty thirty years. Lord's records say a lot of things." |
| Merchant | 2 | *She talks about it the way she talks about prices.* | "The old guild's seal still fetches silver in the capital. Odd, for a guild that burned down. Somebody's still buying." |
| Traveller | 2 | *He talks like a man who never stays.* | "Every old guild I've met swears it was the first in its town. Every one is wrong. Yours too, I'd wager." |
| Townsperson | 3 | *He lowers his voice, though nobody's listening.* | "My uncle drank at the old guild, back then. Said the regulars had a tall friend who sat by the fire. Couldn't tell you his face. Said nobody could." |

**Put together:** there was a guild; it burned; the glass survived; someone still collects its seal; there were others before it; a
faceless friend sat by its fire. The records and the eggs don't agree on how long the hall stood empty, and that's on purpose.

### 4.2 The hourglass

**True:** Prior stonework, rooted in the cellar, rising through the hall: a glowing teal hourglass. The sand never runs out (a villager
bark says so). It hums, lower on days the dungeon is strained (narrative-design, Audio). Den Fa turns it when a run ends. There are others
across the land (the map's `prior_pillar` monuments; the Resonance, Beat 23).

| Kind | Stage | You see | They say |
|---|---|---|---|
| Farmer | 1 | *He squints, as if he could see it from here.* | "That glass up at your place glows brighter before a hard frost. My father planted by it. Never lost a crop he planted by it." |
| Old woman | 1 | *She says it like a secret everyone knows.* | "Don't let them tell you that glass of yours is sand. Sand runs out." |
| Guard | 2 | *He sounds like he's said this before.* | "The lord sent a mason up to look at your glass once. Mason came back, packed his tools and left town. Lord's ruling since: tavern property. Not our business." |
| Merchant | 2 | *She says the sum like a prayer.* | "A buyer in the capital offered good money for a chip of that glass of yours. Nobody's ever managed a chip." |
| Traveller | 2 | *He has clearly counted.* | "I've seen glasses like yours all over. One in a field, one in a ruin, one in a town square. Nobody ever asks why they're there." |
| Townsperson | 2 | *He glances up the hill first.* | "My mother swept those floors once, before your time. Said that glass hums if you put your ear to it. Said some nights it hums lower, like it's tired." |

**Put together:** it is old; it doesn't run out; it can't be chipped; the lord keeps away from it; there are others; it hums and has bad
nights.

### 4.3 The Priors

**True:** a lost civilisation. Teal runes nobody living can read; ruins round every settlement; their things concern time. Folklore calls
them builders or gods. The story bible's proposal (⚑, not decided): they didn't fall; they finished something and left.

| Kind | Stage | You see | They say |
|---|---|---|---|
| Old woman | 1 | *She says it the way she'd say the weather.* | "My gran called them the Old Ones. Said they didn't die out. Said they finished." |
| Farmer | 1 | *He sounds more tired of them than afraid.* | "The plough turns up the old builders' stones every spring. Blue-green lines in them, like veins. Can't read them. Can't scrub them off. We make walls of them." |
| Guard | 2 | *He takes a moment over the last part.* | "Ruins are the lord's. Whatever's in them is the lord's. Whatever comes out of them... is also the lord's." |
| Merchant | 2 | *She sounds sorry about it.* | "Old-world pieces sell, as long as they're small and quiet. The big ones hum. Nobody wants a hum in the house." |
| Traveller | 2 | *He says it like a man who's walked it.* | "Out past the last farms the old ruins get bigger, not smaller. Like whoever built them was heading somewhere." |
| Townsperson | 3 | *He waits until nobody's near.* | "The Chapel calls the Old Ones builders. The Mages' Guild won't call them anything, and won't say why." |

**Put together:** they are under every field; their things hum and can't be broken; they didn't die but finished; they were going
somewhere; and the Mages' Guild (Den Fa's) keeps quiet about them.

### 4.4 The Chasm and the dark

**True:** the Chasm is the edge of the known world. Beyond it: the dark lands, dragons, the Demon King, *"always spoken of as singular
and distant until suddenly it isn't"* (narrative-design). The full truth, which the drops only brush: the dark rises where a pillar goes
dark. The cemetery: *"She went to see what lay beyond the Chasm. Only her boots came back."*

| Kind | Stage | You see | They say |
|---|---|---|---|
| Farmer | 1 | *He doesn't laugh.* | "The geese went south early this year. All of them, the same morning. Geese know things." |
| Guard | 1 | *It clearly bothers him.* | "Patrols don't go past the old marker stones anymore. Nobody gave the order. They just stopped." |
| Traveller | 1 | *He isn't joking.* | "Out past the hills the farms are empty and the doors are shut from the outside. Folk don't do that unless they mean to come back." |
| Merchant | 2 | *She nearly shrugs it off.* | "Iron's dear and getting dearer. When iron goes up, somebody's expecting trouble. I just sell it." |
| Old woman | 2 | *She says it gently.* | "When I was a girl, the dark was a story about the far side of the Chasm. It's a shorter story now." |
| Townsperson | 3 | *He doesn't smile when he says it.* | "My brother says the dark comes where the old lights go out. Then he says he's joking." |

**Put together:** something is coming; the far farms are emptying; trade expects war; the Chasm feels nearer; maybe the old lights are
what keeps it back.

### 4.5 The Chronicle

**True:** the *Kingdom Chronicle* is printed in the capital. Den Fa owns the press. It tells the guild's story his way, and it is never
wrong about what the guild will do next (narrative-design, Found Documents).

| Kind | Stage | You see | They say |
|---|---|---|---|
| Guard | 1 | *He means it.* | "If it's in the Chronicle, the lord reads it at breakfast. If it isn't, it didn't happen. Simpler that way." |
| Merchant | 1 | *She has worked it out on paper; you can tell.* | "Prices go up the day after the Chronicle comes. Every time. Either it reads the market or the market reads it." |
| Farmer | 1 | *He sounds almost impressed.* | "The Chronicle's printed in the capital, carted all the way here, and it still knows whose cow got out." |
| Old woman | 2 | *She is enjoying this.* | "I can't read. My grandson reads me the Chronicle. It's kinder about your guild than he is." |
| Traveller | 2 | *He has been thinking about it for a few towns.* | "Every town I pass gets the same Chronicle. Same words, same day. Somebody's got very fast horses." |
| Townsperson | 3 | *He keeps his voice flat.* | "The Chronicle prints what your guild will do before you do it. My wife keeps the old ones. She checks." |

**Put together:** whoever prints it knows everything, reaches everywhere at once, and writes the guild's future before the guild does.

### 4.6 The tall one by the fire

**True:** Den Fa, never named in a drop. Very tall, a mirror mask, the Mages' Guild; a calm falls around him; seen at court when he
couldn't have travelled (Beat 14); centuries old; he finds guild masters. **No drop may spoil the Discord (Beat 15): nothing about his
mask slipping, his ears or music.**

| Kind | Stage | You see | They say |
|---|---|---|---|
| Old woman | 2 | *She lowers her voice for this one.* | "There's always been someone by that fire up at the tavern, my gran said. Tall. Polite. She never once saw him eat." |
| Guard | 2 | *He doesn't look at you.* | "That tall fellow from the Mages' Guild goes up and down the hill road. Never shows a pass. Never gets asked for one. I don't ask either." |
| Merchant | 2 | *She still sounds puzzled by it.* | "The tall one from the Mages' Guild paid me once, in coin so old I didn't know the king on it. Good silver, mind." |
| Farmer | 3 | *It still puzzles him.* | "Passed that tall fellow on the road at dusk. My dog sat down and wouldn't move till he'd gone. Not scared. Calm. Too calm, for that dog." |
| Traveller | 3 | *He has decided not to worry about it.* | "Saw a tall man in a mask at court, three towns back, the same night a fellow here swears he was by your fire. Must be two of them." |
| Townsperson | 3 | *He laughs, but only once.* | "Ask anyone what the tall one at your fire looks like. Go on, ask them. They'll tell you he's tall." |

**Put together:** he has always been here; he outlived a king; he can be in two places at once; animals go still around him; nobody can
say what he looks like.

**The count:** 36 drops, 13 at stage 1, 16 at stage 2, 7 at stage 3. About 1,100 words.

## 5. Rules for writing a drop

- **The "you see" line** is voice, eyes, a pause, how they say it. Never posture, place, or a thing in their hands: the body may be walking
  or standing, holding nothing. Never what the player feels.
- **The first words name the subject.** The player asked nothing.
- **No generated names written in.** Towns, kingdoms and people are named per run. "The capital", "the lord", "the Chapel", "the Mages'
  Guild" are titles, not names. When a name is wanted, it is a slot filled from the run, as `rumours.json` does with `{place}`.
- **Short:** one to three sentences. Big things said small.
- **It never confirms and never explains.** Nobody names Den Fa, the Priors' purpose or the Demon King's nature.
- **Nothing about the player's own guild that might be untrue:** no named job, no named adventurer (the rule of 28.2's memories).
- Gentle, dry, no profanity, no modern words (narrative-design, Dialogue Style).
- Nothing spoils the Discord.

## 6. What it touches when built (the real size: about one story)

- `data/dialogue/lore_drops.json` (new): `{id, subject, kind, stage, see, say: []}`, the 36 rows; the stage tiers.
- `data/dialogue/speakers.json`: six speakers, one per kind.
- `scripts/npcs/villager.gd`: an E zone (ZonePromptUI's nearest-wins E). E opens the talk window with a drop.
- A small pure picker beside it, loaded by path (like `bard_rules.gd`): kind, stage, heard, told today → a drop, or none (no E).
- The save: the heard ids and who talked today. A new run starts empty (see §7.2).
- Six portraits (A14), from the n8n pipeline in the talk portraits' pixel style, 256 px.
- A failsafe test: the picker, the order, no repeats, the save round trip, a load giving the same drop.

**Not in it:** choices; a "what you've heard" page; named recurring townspeople; drops that turn into contracts; kinds with no body yet.

**Cut order, if it grows** (Story 10.8, TR-12; small talk is already out): a walker turning to face the player (they still stop) → the
townsperson's three stage 3 drops → the Chronicle's six.

## 7. Open (his)

1. **Sort:** full game (A14 is his "post demo") or the demo?
2. **Across runs:** a new run's town is a new town. Does a drop heard in run 1 come back in run 2? Proposal: no. The heard list is kept
   across runs, like the codex, and each later run gets drops of its own (written later). Until those exist, a new run starts empty.
3. **The Chronicle** isn't in the game yet (only its paper colour in the HUD). Does §4.5 wait for it, or do the drops come first and make
   the player curious about it?
4. **Stage 3:** reputation only, or also "the guild has lost someone"?
5. **A "what you've heard" page** in Den Fa's book (the codex, Epic 18)? narrative-design says lore isn't told through codex entries; a
   list of what people said isn't exposition, but it's his call.
6. **Drops that carry a contract lead** (Starsector's bar jobs; the old idea Q1, "rumours bring work").

## 8. Nations (his idea, the same evening; not designed here)

Raphael, 2026-12-05: *"well each time we run a new map we could have 'factions' like nations inside the map randomly generated non ?"*,
then *"each faction has a capital city and then they trade amung eachother"*. It is idea M6 in `epics.md`, "Ideas not sorted yet".

What exists: narrative-design already generates per run "kingdom names", "one or more kingdom capitals" and a "recent political
history" (World Overview). In the code, World Gen v2 has places of three sizes (hamlet, town, city; `map_places.gd`) and no nation,
capital, border or trade.

If it comes, this design takes it in two ways: a speaker can also belong to a nation, which gives a second bias (Starsector's factions
proper), and "the capital" becomes a slot. Nothing here waits for it.
