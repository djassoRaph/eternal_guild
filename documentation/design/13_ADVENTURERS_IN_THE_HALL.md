# Eternal Guild — The adventurers in the hall (presence, personality, talk)

**Status: plan, 2026-12-02; all decisions in §11 taken the same day. Nothing is built.**
Every line of dialogue and every number here is a DRAFT; numbers and lines go in data.

Raphael, 2026-12-02, on a RimWorld player's post about their colonist: *"Its having a player write a story about their
experience and their adventurers... attachement."* Then: *"having the adventurers inside the tavern and guild area can be a plus
yes. Seeing them is important. We need to plan this properly and engage their personality from their character traits so their
engagement reactions are not mechanical. Their "AI" can bring some interaction low level conversations. Like that window with
den fa."*

## 0. The plain point

- **Goal:** the player grows attached to one person. The game shows small, true things; the player gives them meaning. The game
  doesn't tell the tale.
- **The hired live in the hall:** at the tables, by the fire, at the bar, and up on the guild's dais reading the board.
- **Each is a person** made of five things they already have or can cheaply get: card, trait, class, quirk, memory. **Each of the
  five has one job** (§2), so nobody is a trait reading itself aloud.
- **Each has one thing on their mind** (§3). Where they sit, who with, and what they say all come from it.
- **You talk to them in Den Fa's window** (§5): three to five lines, once a day each.
- "AI" here means rules choosing among written lines. No online language model: the voice stays yours, it works offline, and it
  can be tested.

## 1. What exists today (recon 2026-12-02)

**Helps us**

| Fact | Where |
|---|---|
| The roster's cap is 8, so everyone can have a body: no render cap needed | `game_config.json:7` |
| 46 seats (44 until 2026-12-26), 7 patrons at most in the evening: 39 are free | `RoundBar.tscn`, `MainTavern.tscn`, `game_config.json` `patron_phase_rates` |
| A body per class (6, realistic), with sit / idle / stand / cheer / interact clips | `classes.json` `model_path` |
| Den Fa's window already takes any speaker name, and can open text built at run time (`Runner.compile_text`) | `dialogue_runner.gd:40, 119` |
| The clock holds while the window is open, so talk costs no time | `day_clock.gd:113` |
| Replies work, and a reply can hand a choice back to the game (`bridge.choose`) | `dialogue_bridge.gd:115` |
| Walk in, stop, be talked to (E), leave: the messenger and the Bard do it. Sit: the patrons do it | `royal_messenger_npc.gd`, `RealisticPatron.gd:576` |
| Every one of the 56 Minor cards carries a one-line meaning (`art_brief`), and a card belongs to one person per run | `tarot_deck.json` |
| Each adventurer is charged one beer a night already; it is only a number today | `GameManager.process_adventurer_beer_consumption` |
| The whole adventurer record is saved, so new fields on it are saved too | `GameManager.get_save_data` |

**In the way**

| Problem | What it means |
|---|---|
| **E is shut near a waiting patron.** Any patron waiting for a drink within 3 m closes E for every zone (`ZonePromptUI.gd:191`) | You couldn't talk to someone at a table in a busy hall. Needs a "nearest wins" rule (§9) |
| **Two Fighters are twins.** One body per class | Nobody gets attached to a twin. Needs a cheap way to tell people apart (§9) |
| **Strangers wear the same bodies.** Six `adventurer_*` patrons are in the crowd (`townsfolk.json:101`) | The hired would be lost among them. They stay (decision 3), so the hired need a mark |
| The window's portrait is fixed per speaker | Needs a portrait passed in: the Tarot card art (`PortraitSocket.resolve_card_art`) |
| The background is erased at hire; nobody remembers anything | `GameManager.gd:3292`; counters only |
| No signal when someone recovers or when a party succeeds | `GameManager.gd:1594, 1356`: the hall wouldn't notice |
| Morale is set by beer but the mission maths never reads it (`calculate_mission_success_with_beer_effects` has no callers) | Since 2026-12-25 a beer shortage comes off the odds (25, 50, 75 points); morale still changes nothing |
| No drinking clip (planned, 25.16), no sweeping, no sleeping | A tankard on the table and lying down have to do |

**The docs disagree.** The GDD says "hired adventurers occupy the tavern" (gdd.md:183). The epics and the architecture say
"roster entry only, NO 3D scene presence" (epics.md:265, game-architecture.md:920). Raphael's word of 2026-12-02 settles it for
the GDD's side; those two need a correction. `ADVENTURER_PRESENCE_SYSTEM.md` stays right on the main rule (**the body is a view of
the data: it never owns a fact, and it is corrected whenever the data says otherwise**). Its cap of 10-12, its "no conversations"
and its random spots are replaced by this plan.

## 2. Who they are: five sources, one job each

| Source | Its one job | Today |
|---|---|---|
| **Trait** | **What they care about.** Which events matter to them, and how much | 5, all numbers only |
| **Card suit** | **How a feeling comes out** | unused |
| **Class** | **Their words.** A rogue and a healer see different things in the same room | used for stats and one report line |
| **Quirk** | **Their habit.** One small thing they always do, seen before it is ever mentioned | doesn't exist |
| **Memory** | **What it is about.** Names, places, days: only things that really happened | doesn't exist |

And one more, kept for last: **the card's own meaning is their secret.** The Nine of Swords is "dread, the sleepless night": the
player may notice months of nights by the fire before that person says a word about sleep.

**How a feeling comes out (suit)**

| Suit | Way | Someone has died |
|---|---|---|
| Wands | **Says it**, wants to act | "Give me that road again." |
| Cups | **Turns to others** | asks you to look after someone else |
| Swords | **Hides it** behind facts or dry jokes | corrects a detail of the story |
| Pentacles | **Does something** with their hands | mends the dead one's strap |

The 22 Major cards have no suit. Until their own stories are written they take the suit of their traditional element (fire Wands,
water Cups, air Swords, earth Pentacles).

**What they care about (trait)**

| Trait | Cares most | Cares least | In the hall |
|---|---|---|---|
| Brave | being kept back, others' danger | pay, comfort | sits nearest the door; reads the hard contracts |
| Lucky | chance, company, near misses | plans | dice on the table; changes seat often |
| Experienced | the young ones, mistakes, the tavern's habits | praise | same seat every night, back to the wall |
| Reckless | waiting, rest, rules | their own wounds | up and down all evening; won't sit when hurt |
| Greedy | shares, wages, what things cost | fame | at the bar; knows everyone's pay |

Five traits × four suits = 20 ways to take the same news, before class, quirk and memory.

## 3. One thing on their mind

Each adventurer always has **one concern**. It is the whole trick: it makes the seat, the company, the gesture and the words agree.

- **Chosen** in the morning after the reports, and again at a strong event. Each candidate has a weight; the trait scales it.
- **Lasts** two to four days, then fades or is replaced by something stronger.
- **Seen first, said second.** Someone who never talks to them can still read it.

| Concern | From | First sign in the hall |
|---|---|---|
| New here | hired in the last 3 days | stands near the door, then picks a seat and keeps it |
| Good day | came back well | at a table with whoever went too |
| Bad day | failed, came back whole | away from the table they used to share |
| Hurt | WOUNDED | by the fire, doesn't get up |
| Someone died | a companion of a past quest; or the same class; or a seat neighbour | near the empty seat, or as far from it as the hall allows |
| Kept waiting | READY 4+ days, others sent | at the board, on the dais |
| Worn out | 3 quests in 5 days | asleep at the table, or gone up early |
| Short of beer / unpaid | shortage days | glass turned over |
| A contract they want | one on the board suits trait or class | stands in front of that notice |
| Nothing much | none of the above | their quirk, their seat, small talk from the card |

**The empty seat.** When someone dies, their seat stays empty for three days: no patron and no adventurer takes it. No text says why.

## 4. Living in the hall

- **Who is there:** READY, RESTING and WOUNDED. ON_MISSION people are gone from the dispatch to the night they return. Returns
  happen overnight (`advance_day`), so the morning after a quest the survivors are at a table, resting.
- **Where:** their own seat (chosen from trait, then kept for good), the fire, the bar, the dais (the board, the desk), the Bard's
  stage when he plays, the pillar. Every hour or two, at most one or two people move.
- **On dispatch:** they finish, stand, and walk out by the door. If the player is elsewhere, nothing plays.
- **The evening drink** (decision 6). The nightly ration becomes visible: from dusk each has their own drink, beer, mead or cider in its
  own vessel (those who don't drink have none). As many as there are pints; in a shortage there are none.
- **Pouring one for somebody:** E on their table, one pint from stock. Not asked for, gives nothing. They remember it.
- **They belong together:** people who went out together sit together for a day or two.
- **Re-entering the hall** rebuilds it the same: places come from the data (person, day, hour, concern), not from chance.

## 5. Talking: Den Fa's window

- **E on a seated or standing adventurer** opens the same box: their name, their **Tarot card** as the portrait, three to five
  lines, two or three replies, one of which is always "(Say nothing.)".
- **Once a day each.** A second E the same day: one short line in their way ("Later." / a nod / "You again. Sit, then.").
- **The player's replies are remembered,** and may come back once, days later.
- **No mission effect and no meter** (narrative-design: linear and condition-reactive, no outcome-changing branches), and **one small
  effect** (decision 2): a talk on a hard day, and their concern fades a day sooner. What talk gives is **more of the person**. A hidden closeness (talked, poured, were there when they came back hurt) opens:
  1. where they come from (the background kept at hire);
  2. why the quirk;
  3. the card's secret, one line, once.
- **Built from parts:** an *opener* (what they noticed: concern × trait), a *body* with its replies (how it comes out: concern ×
  suit), a *close*, with names and places filled in from memory. Class gives some openers and asides.

## 6. Not mechanical: the rules

1. **Never name the trait.** No one says "I'm greedy". No label shows in the window.
2. **Body before words.** The seat and the gesture carry the concern; the words may not mention it.
3. **Not everybody reacts.** One event moves two people that evening at most; others come to it days later, or never.
4. **Same news, different meaning.** Two people are never given the same line for one event.
5. **Silence counts.** Some concerns come out as nothing said.
6. **Old things come back.** One talk in four touches something more than five days old.
7. **No line twice** to the same player from the same person; and not from two people within ten days.
8. **One crack.** At the strongest event of their life here, they act against their trait once: the greedy one pays.
9. **The game never explains.** No narrator, no "she is sad", no icon over the head.
10. **Only true things.** Every name, day and place in a line comes from the record.

## 7. Worked example (DRAFT lines)

Thorne died yesterday on the mill road. Three people came back with the news.

**Mira. Rogue, Greedy, Swords.** At the bar. Four small stacks of coins; she keeps squaring them.

> **Mira:** Four shares. I keep counting four.
> - *Three of you came back.*
>   **Mira:** I know how many came back. I was there.
> - *His family should have it.*
>   **Mira:** He hadn't any. I asked him once. I ask everyone.
> - *(Say nothing.)*
>   **Mira:** You can take that glass. Nobody's drinking it.

Three days on, the fourth stack is on the shelf by the fire. Nobody touches it. (That is her crack.)

**Garrick. Fighter, Brave, Wands.** On the dais, in front of the notice. He doesn't turn round.

> **Garrick:** Mill road's still up here.
> - *You want to go back.*
>   **Garrick:** I want it finished. Wanting's got nothing to do with it.
> - *Rest first.*
>   **Garrick:** I sat down this morning. It didn't help.
> - *(Say nothing.)*
>   **Garrick:** Right. You'll tell me, then.

**Elira. Healer, Experienced, Cups.** At the table they shared, beside the empty seat, facing somebody else.

> **Elira:** Doran's not eaten. Would you ask him? He'll say yes to you.
> - *And you?*
>   **Elira:** I ate. I always eat. Ask me in a week.
> - *I'll ask him.*
>   **Elira:** Don't make it about Thorne. Make it about soup.
> - *(Say nothing.)*
>   **Elira:** He used to take the crusts. Thorne. Every night.

None of them says what they feel. A player who likes Elira will have something to tell.

## 8. The data

On the adventurer's own record (saved already): `background` (kept), `quirk`, `seat` (the seat's node, not its index),
`memories` (a capped list of {day, kind, place, with}), `concern` {kind, about, since, until}, `closeness`, `talked_day`, `said`.

New files: `data/characters/quirks.json`, `data/characters/concerns.json` (weights, trait scales, places), and
`data/dialogue/adventurers/` (openers, bodies, closes, card lines). `traits.json` gains the "cares" numbers beside the stats.

**How much writing:** about 40 openers, 40 short conversations, 56 card habits and 56 card secrets, a few class asides: roughly
4,500 words. I draft, Raphael rewrites (as with Den Fa). A first pass can start with four concerns.

## 9. Code notes (for the build)

- Two new scripts, as the old spec had it: the body (`AdventurerNPC`, from the messenger/Bard chain plus the patron's sitting) and
  the coordinator (compares the hall with `GameManager.adventurers` and puts right what differs). Pure rules in their own file.
- **Not** in group `patrons`: anything in it with `to_save` is saved and restored as a patron (`GameManager.gd:3367`).
- **E: nearest wins.** The waiting patron and the talk zone compete by distance, instead of the patron closing everything.
- Their seats leave the patrons' choice without changing the order of the `patron_seat` group (a saved patron stores the index).
- Signals to add: recovered, party came back well. Listen to `GameBus.day_phase_changed("morning")`, not `day_changed` (it fires
  before recovery and returns).
- **Telling twins apart:** the name in the E prompt, and one visible difference per person. Cheapest first: a cloth tint, then a
  small prop (scarf, hood, satchel) from a short list. Needs a look at the six bodies' materials first.
- Window: a portrait passed in at opening; the bridge gains one adventurer's facts. Test 20 lints every `bridge.` name, so the
  lines stay checked.
- Frame time: the budget (200 draws at 24 bodies) was measured before the hall went to full resolution. Re-measure at step 1.

## 10. Steps (each leaves a working game)

1. **They are there.** The hired sit in the hall by class body, keep their own seat, leave by the door when sent, are back the
   morning after. Twins told apart. **They drink**, each their own (decision 6). No talk.
   **Built 2026-12-05 (Story 28.1, in review; Raphael on the mark and the tint: "Yes, they read").** What differs from this
   plan: the guild mark is a kerchief over the shoulders with a pale trim (a small neckerchief could not be seen); the
   brave sit on the stools by the east door (the hall was rebuilt and the door moved); mead and cider have small vessels
   of their own, made by script, DRAFT. Worth knowing before step 4: a drink in the hand is small at the hall's zoom,
   and most seats turn their back to the camera.
2. **They are somebody.** Background kept, quirk, memories, one concern; seat, company and gesture follow. The empty seat.
   Still no talk: if step 2 can't be read without words, the words won't save it.
   **Built 2026-12-05 (Story 28.2, in review). Its gate was not passed:** Raphael watched the prepared hall of five himself
   and could not read what was on their minds without words. His decision: shelved, no emote or gesture added for it;
   step 3 carries the reading in words (E, an opener from the concern) and doesn't wait on it. So this step's own warning
   above is set aside, by him. What differs from this plan: the only gesture is the good day's `Cheer`; the places are a
   table (the door, the board on the dais, the floor by the fire, a borrowed chair); the twelve quirks are eight things on
   the table or the floor and four habits of place (kept as drafted: "Keep all"); a thing is small at the hall's zoom,
   and at the fireside armchairs it can be hidden.
3. **They talk.** The window, four concerns first (new here, good day, someone died, kept waiting), then the rest.
   **Built 2026-12-06 (Story 28.3, in review).** E on one of yours, once a day, in Den Fa's window with their name and
   their drawn face (else their Tarot card); an opener by trait, a conversation by suit, `(Say nothing.)` always one of
   the replies, and a short line of their suit for every other E. A hard day (someone died, kept waiting) ends a day
   sooner after a first talk, and from the next morning they sit in their own seat; nothing shows it. What differs from
   this plan: New here has two conversations a suit, not one, and a spent opener is left out instead of closing the talk
   (TT-5: with one a suit, about half of five newcomers had nothing to say the first time); replies remembered, old
   things coming back, closeness and the one crack (§5, §6.6, §6.8) are left to the full game (TT-10: in seven days
   almost nothing is five days old). The lines are Claude's, read by Raphael and kept for the demo ("it's okay for
   now"); his own come after the Kickstarter. Open: two mourners of one suit share one conversation, so the second
   gets only short lines; the short lines repeat across the hall and don't know the concern.
4. **They have an evening.** Pouring one, sitting together, short overheard exchanges in speech bubbles between
   two of them.
   **Overheard exchanges built 2026-12-06 (Story 28.5, in review 2026-12-08).** Two of yours seated within 2 m swap
   two or three lines in the patrons' bubble, dusk to closing, while the player is inside the hall within 6 m; three
   an evening at most, by the first speaker's concern (someone died, good day, new here, else nothing much) and suit,
   each heard once a run. Nothing else changes. The lines are Claude's, read by Raphael 2026-12-08 (one his). What
   differs from this plan: pouring one is left to the full game (EV-10), and sitting together is only what 28.1 and
   28.2 already seat. Open: too rare (in a demo evening only one pair sat within 2 m; he kept 2.0 m).
5. **They arrive.** Applicants walk in and wait (the old spec's recruits), with the passers-by idea. Its own plan.

## 11. Decisions

1. ~~**The five jobs** (§2): trait = what they care about; suit = how it comes out; class = words; quirk = habit; memory = content;
   the card's meaning = the secret. *Everything else rests on this one.*~~ **Yes, trimmed for the demo** (Raphael, 2026-12-02): the
   demo has trait, suit, quirk and memory. The class asides and the card's secret wait for the full game (seven days is too short to
   earn a secret). With step 3's first four concerns that is about 20 openers and 16 short conversations to write for the demo.
2. ~~**Talk changes no mission.** Recommended: it opens more of the person, nothing else.~~ **"No, a small effect"** (Raphael, 2026-12-02,
   to the effect as it was put to him): a talk on a bad day makes that concern **fade a day sooner**; it stays off the missions. DRAFT
   details, Claude's: it must be **seen** (next morning they're back in their own seat), because plan 14 cut the washhouse for this same
   effect as "a number nobody sees"; it counts for *bad day*, *someone died* and *kept waiting*, as *bad day* isn't among step 3's
   first four; the empty seat still lasts its three days.
3. ~~**The six stranger "adventurer" patrons.** Recommended: take them out of the crowd now; they come back as applicants (step 5).~~
   **"No, keep them"** (Raphael, 2026-12-02). They are about 15% of patrons (weight 6 of 39) and wear the hired people's bodies, so
   **yours must carry something a stranger never does.** DRAFT, Claude's: one **guild mark** on every hired body (a cloth or a badge,
   the same for all), on top of §9's one difference per person; a stranger never takes the dais or a hired person's seat; E on a
   stranger stays a patron's. Step 1 isn't done until a hired Fighter and a stranger Fighter can be told apart at a glance.
4. ~~**The demo.** Recommended: steps 1 to 3 in the demo. The brief rates "emotional attachment not landing" a high risk, and the
   demo is its proof.~~ **Yes** (Raphael, 2026-12-02, by accepting the sort in `15_IDEAS.md`, H1 and H2): steps 1 to 3, step 3 with its
   first four concerns.
5. ~~**How many quirks** to start: recommended 16, at most one person with each.~~ **12 for the demo** (Raphael, 2026-12-02): the roster
   holds 8, so 4 are spare. Two rules put to him with it, Claude's: a dead person's quirk is never given again in the same run; a quirk
   needs no new animation (an object on the table, a place in the hall, a time of day).
6. **They drink** (Raphael, 2026-12-02, on Story 28.1): *"they drink beer too! or cider or other drinks etc"*. Moved from step 4 to step 1.
   DRAFT, Claude's: the demo shows **what** each one drinks (beer, mead, cider, or nothing), all out of the one bar stock, which is beer
   today; mead and cider with their own stock come with plan 12. `cider` joins `drink_preferences` (`game_config.json:72`: beer, mead, none).
   The tankard is in game; the mead and cider vessels (H1) are not made, and the tankard stands in until they are. Costs nothing more: it is
   the ration already charged overnight.
