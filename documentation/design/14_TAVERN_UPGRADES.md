# Eternal Guild — How the tavern grows (works, rooms, lessons, questions)

**Status: plan, DRAFT, 2026-12-02. Nothing is built.** The decisions in §11 are open. Every number, name and line is a DRAFT.

Raphael, 2026-12-02: *"We need to be able to do évolutions on the tavern. Upgrades. Rooms. Training research etc. Id like some
concept art on modules to integrate onto the tavern."* And: *"at one point on late game I wanted the player to dig up a direct tunnel to
lower levels of the dungeon close by. To offer deeper difficult quests."* Fits `13_ADVENTURERS_IN_THE_HALL.md` and does not redo it.
**§6c to §6e (feelings, events, narrative) aren't about the tavern** and should become their own document when Raphael says so.

## 0. The plain point
- **Upgrades come from a person, not a shop.** A carpenter drinks at your bar, notices what's wrong in your house, and draws what would put it
  right (§2b). Raphael, 2026-12-02: *"Meet a character that works wood? Carpenter that... if you give a drink becomes friendly and suggests
  upgrades?"* **The layout is one sheet:** `<art>/generated/tavern_layout_2026-12-02.png` (§8).
- **The heart never changes; the house grows round it.** Hall, bar, hearth, pillar and dais stay. Round them are **nine places**,
  opened in three steps (Inn, Guildhouse, Great House). **Fifteen works** can be built (17 drafted, 5 and 9 cut); you can't have all.
- **A room does nothing until somebody is in it.** The sickroom needs someone to sit up, the yard needs a teacher, the study a
  reader. With eight people, every room in use is a person not on the road. That is the dilemma, and it isn't about gold.
- **The second floor is where they sleep** (Raphael, 2026-12-02: *"a second floor of the tavern can be some sort of bedding"*): works 1 and 2. It
  **fades into view as you climb**, with a railing that looks down on the hall (his idea the same day). §2c says how modules are built inside.
- **Disasters happen to people you know, and that is where attachment is made** (Raphael: *"attachement to the pawns during trials and
  tribulations"*). Feelings §6c, the event generator §6d, how it becomes a story §6e. One loop: an event marks a person, the others
  remember, the house turns out to lack something, you build it, and it's the place of the next event.
- **A noble may offer to pay for part of the dig** (a random event, his idea the same day): §6b. What they pay for, they own.
- **Rooms are things you do for a person.** You give someone a room. They put things in it. If they die, it stays as it was.
- **Training is one named person teaching another.** The pupil keeps a habit of the teacher's for life.
- **Research is an open question, not a technology.** Somebody sits with it at night; you choose what to believe.
- **The last work is your tunnel** (17): the deepest quests start from your own cellar, and what's down there can come up.
- **No work raises a mission's chance.** Works change days, company, who is home, and what you know.
- **§10 says where this plan is weakest** (and the end of §2b, for the carpenter).

## 1. What exists, what is written, where it clashes (recon 2026-12-02)
**In the game:** no upgrade of any kind. `features.json` has `tavern_upgrades: false` and nothing reads it. The pillar can show five
stages (`hourglass_pillar.gd`), fixed at 4 by `pillar_reveal_stage`. `check_adventurer_level_up` is empty (`GameManager.gd:4355`) and
only party successes call it (`:1377`). A level is just contracts completed: 3 / 8 / 15 / 25 / 40 (`:4468`), and it only lowers the death
chance (35 % to 5 %); apart from levels, each contract won adds 2 % to every later chance (`:1274`). Wounds last 2–5 days. The only ways
out of the guild are death and dismissal. A chained trapdoor and a closed door (the guildmaster's) are props on the dais. Two lit dormers
sit in the roof with nothing behind them (`qtavern.py`, "guest rooms").

**Money: not known.** The ~211 g a day is the *demo's* (`game_config.json`); my ~90 g of costs (16 wages, 7 staff, 32 beer, 33 tax) are the
*full game's*. They can't be set side by side. Every price below is a guess until a full-game run is measured (§9, step 0).

| Written | Where | Clash |
|---|---|---|
| "The tavern interior does not change between runs. It is the one constant" | narrative-design.md:470 | against :439 "the tavern can be expanded", :790 "upgrades persist; prior guild becomes rival", and story bible §1 "each upgrade reveals more of the pillar". The catalogue lists it unresolved (asset-catalogue §17, 5). **§7 settles it** |
| "no demolition/upgrade-grid in v1"; "No tech/research tree" | gdd.md:198, :214 | kept: fixed places, nothing torn down within a run; §6 is questions |
| Upgrade count feeds the Hidden Threshold and the Fame score | epics.md:2512, 3949 | **no story in Epics 1–26 builds one**: both formulas read a thing that doesn't exist |
| "recruit → **house** → assign" | gdd.md:183 | "house" was never designed. Lodging (B7), infirmary cot (B8), cellar hatch (B16) are catalogued only |
| Roster: 5 at start, growing to 78 | gdd.md:126 | config says 8; plan 13 relies on 8. §11, 3 |
| Smithy, apothecary, church in town (gold for a wound); the dojo for raw recruits | epics.md 23.3–4; story bible §5 | no forge or chapel here; the sickroom costs a day, not gold; dojo: §5 |
| The dungeon is **under the tavern** (beats 11, 13; "goes deeper the more it is explored") / **on Ruin Ridge** with its own door, 80 m off (E30) | narrative-design.md:441, :531 / 11_TOWN_LAYOUT_PLAN.md:421, its link left open | **one dungeon, two doors:** 17 |
| Artefacts have "deliberately no mechanical effect" | `artifacts.json` | kept: they raise questions (§6), they give no bonus |
| A lodger rents the chained cellar (Aldous Crane, draft) | 10_HOMAGE_CAST.md §3.1 | fits: opening the cellar (15) is how you meet him |

## 2. The structure
| Step | Opens when | Cost | Places it opens |
|---|---|---|---|
| **Inn** | Day 1 | — | upstairs, the hall, the right yard |
| **Guildhouse** | Trusted (50) and the first tax paid | 400 g, 4 days | the wing, the tower's foot, the cellar, the brewhouse (with the land grant) |
| **Great House** | Respected (100) and **two people with 8 contracts behind them, two of those at danger 3 or more** | 1,200 g, 6 days | the left yard, the tower's top |

You can't buy a Great House over graves: it needs people who have lasted.

**Five rules for every work**

1. **Names on the beam.** You choose one to three people to help raise it (they lose those days). Their names are cut in it. E reads
   them. They stay after the people don't.
2. **Somebody has to be in it.** Each evening you say who keeps what tomorrow. A keeper is seen there and can't be dispatched. Someone RESTING
   may keep a chair, but then the day isn't rest: otherwise there'd always be spare hands and nothing would be given up.
3. **A heated room burns a log a night.** Cold, it does nothing. (No tax on chimneys: 5 % of 1,000 g is 1.7 g a day, nobody would feel it.)
4. **It shows from the town.** One plain sign each: a lit window, smoke, a lantern, a row of tokens.
5. **Nothing is torn down in a run.** A room can change hands; a place can stay empty.

## 2b. How an upgrade happens: Hessa Tenon, carpenter (every name and line DRAFT)
A woman of about sixty from the sawmill (E28, not built), two fingers short, pencil behind her ear. Her family built this hall, *round* the
pillar: *"My grandfather put the roof on. He never cut the hole for that thing. He said it was already there."*

**The loop, every time**

1. **Trouble.** Something that really happened in your house (table below).
2. **She says it,** once, over a drink, in Den Fa's window. Never a list, never a menu: *"They're sleeping on my benches."*
3. **A drawing,** chalked on the table, then pinned by the guild desk. **Only drawings on that wall can be built.** That wall is the upgrade screen.
4. **The bargain:** which ground, who helps, half the gold now.
5. **It goes up in front of you:** pegs and string, then the frame, then the roof, in both scenes. Helpers are seen at it.
6. **The bough.** Last day: a green branch on the ridge, the other half of the gold, names cut in the beam, and she drinks under it.

**Becoming friends.** No meter. **Her seat shows it:** the bar's far end → beside you → the fireside → her tool bag kept behind your bar.
- **Pour her one** (a reply in the talk window; a pint from stock, unsold). Once an evening. It's the evenings that count, not the pints.
- **One evening:** she planes the front door that sticks. Free. That's the first upgrade in the game. **Three:** first drawing. **Later:** she says why.
- *"Don't buy me a drink to ask me a price."* **Pour and bargain the same evening and she puts the cup down.** So it can't be bought like a key.
- **Never pour?** She still builds 1 and 16 at full price and suggests nothing more until the first tax. Nothing is ever locked for good.

| Trouble (the game already knows it) | Who says it | Drawing |
|---|---|---|
| three hired, nights on the benches | Hessa | 1 upstairs |
| the first death | Hessa, who asks how the name is spelled | 16 long table |
| a recruit dead before 3 contracts | an Experienced adventurer, or the Quest Dealer | 6 training yard |
| someone reaches 8 contracts | Hessa: *"That one's stopped looking at the door."* | 2 rooms upstairs |
| an applicant leaves unhired | the Bartender | 3 guest rooms |
| two WOUNDED at once | a Healer: *"Not by the fire. People are eating."* | 4 sickroom |
| the thief's night (a built disturbance) | a Greedy one | 12 strongroom |
| a first artefact | Den Fa: *"A room with a lock. And a north window."* | 11 study |
| Den Fa points at the pillar (beat 10) | you must ask her | 15 cellar |
| someone with 15 contracts, badly hurt | that person | 7 old hands |
| the dig's last stage | Den Fa wants it; **she refuses** | 17 tunnel |

**Pay,** four ways at once: **gold** (half at the drawing, half at the bough) · **oak** (2 to 6 loads, about 15 g each from the sawmill, or two days of
someone's on a log drive, an ordinary contract) · **hands** (one to three people's days, for their names) · and **her own price**, once a step, never gold.
If you can't pay the second half, the scaffold stays up and the rain comes in until you do.

**Plot: one thread through the steps**

1. **Days 2–5. The woman looking at the ceiling.** Nobody says who she is. She orders nothing.
2. **The door that stopped sticking.** Then upstairs. (Demo: this, and one room, one key.)
3. **The first death.** She comes in by daylight for the only time, to ask how the name is spelled.
4. **The first tax, Trusted: "You're staying, then."** Guildhouse. **The raising:** a day when the town comes to lift the frame and the hall drinks.
5. **The chain** (days 30–60; story bible §5 has the cellar opened then, as "tier 1"). *"My father put that on. He shored the first dig. I was nine."*
   As a friend she cuts it herself. If not, the smith does it for 80 g, and she stays away a week.
6. **Her price: Wil,** her nephew. *"Take him on. He won't stay at the bench."* A recruit with no contracts, in your eight. Refuse, and a rival takes
   him. **If he dies** she finishes what she started, cuts his name herself, and never sits down here again.
7. **Respected: the Great House.** She has already drawn the old hands' house. It has one chair too many. She doesn't say whose.
8. **The tunnel: "No."** Three answers: **friend**, she shores it herself on her terms (a gate, a bell, and it's shut the day she says); **strangers**,
   half the price, half the days, and one fall that hurts or kills a digger; **leave it.**
9. **Two floors down,** a prop with her father's mark, and what's beside it. You can bring something up to her, or say you found nothing.
10. **Next run** she built the rival's house. Your carpenter is Wil, if he lived; if not, a stranger with her way of cutting a joint.

**Challenged:** *one drink = one upgrade* would be a vending machine, hence the evening rule and real trouble first. *One person holds every
upgrade*, hence the others who ask and the fallback. *A scripted character can upstage the adventurers* (attachment is the goal): she talks once an
evening, and mostly about **your** people. *Cost:* about the Bard's size (Epic 9, five stories), and it reuses his door, seat and talk code.

## 2c. How a module is built inside (Raphael: *"we need to work on how 'modules' are built inside the tavern"*)
**Sheet:** `<art>/generated/tavern_inside_2026-12-02.png`. **The climb, filmed:** `<art>/generated/tavern_second_floor_2026-12-02.mp4`. Both drawn at the
hall camera's own angle (orthographic, 30° down, 45° round) from the numbers in `MainTavern.tscn` and `make_guild_dais.py`.

**The bay.** The hall is already made of 2 m pieces (10 × 12 bays: the `b9` floors, walls, beams and posts, the `b10` door). Every module is a whole
number of bays, so it joins with no special piece. Places are fixed; which people and which work go in them is yours (gdd.md:198 keeps "no upgrade grid").

| Way in | Works | What happens to the hall |
|---|---|---|
| **a spot on the floor** | 16 | takes two tables' ground, for good |
| **through a wall** | 3 ⇄ 4 (east, low wall); 11 ⇄ 12 (north) | one panel comes out, a doorway goes in, the room begins behind it; always in view |
| **up** | 1, 2 | a second flight from the landing along the west wall, then a walk. Fades in and out |
| **down** | 15, 17 | the hatch. The same trick the other way: the hall's floor fades, the pillar runs through both |

**Six steps, each one seen:** a drawing by the desk → **pegs and string** (the benches under it are lost while it lasts) → **frame** (the people you sent are
at it) → **boards and railing** (you can look down the same night) → **bunks** → later, **partitions between the same beds**. Nothing is torn down.
A finished room is empty: it fills as somebody lives in it (§4).

**The second floor.** Four metres deep (rooms 2.6, walk 1.4), floor at 4.15 m, nine bays along the west wall (z −13.3…4.5), on four posts. Today's stair
stops at a landing (2.0 m) by your own door; the second flight is twelve steps more. **Where you put somebody matters:** rooms 1 and 2 share the
chimney (warm while the hall's fire is kept; 1 hears who comes up, 2 is quiet); room 3 is cold and hears the tables; the bunks are over the Bard.

**Built as grey boxes (2026-12-03; §9 step 1's first half, Raphael: *"There's time. Let's build it."*):** `tools/tavern/make_second_floor.py` →
`scenes/game/SecondFloor.tscn`, `scripts/game/second_floor.gd`. What changed from the drawing: the floor runs north to z −14.4 (the second flight is
3 m long), and it has **three posts**, not four: in the dais' rail (−1.06, −14.32), between two stage tables (−1.9, −3.6) and at the front wall (−1.06, 4.32);
the sheet's middle two stood in the fireside's way in and the stage's aisle. Every seat's route is what it was. A lamp on the landing always burns.
The fade is a **screen-door dissolve** by the height of the player's feet (no alpha, so no murky x-ray), boards first at the stair's head. The bodies are always there.
Nobody but the player goes up: the navmesh leaves the floor out; the King's messenger waits while the player is upstairs.

**The fade** (Raphael: *"fades into view once the player walks up the stairs"*)
- It follows the climb, not a clock: nothing below 2.3 m, all of it at 3.7 m. Stop on the stair and it stops. Coming down, it goes.
- Beds, people, lamps and shadows up there fade with the floor; the hall below dims by about a quarter so the eye goes up.
- `GeometryInstance3D.transparency` already does this outside (`occluder_fade.gd`). **Known danger, written there:** 0.72 to 0.85 left "a murky x-ray".
  So the half-way must be short, or dithered. *To be looked at first, before anything else is modelled.*

**The railing** (Raphael: *"look out onto/down into the tavern"*). **E to lean:** the view widens from 12 to about 20, and the whole hall is under you: who
sits with whom, who's alone. Stay, and someone may come and lean beside you: plan 13's window, the one place nobody else can hear.

**Measured on the drawing:** left solid, the second floor would hide 0 % of the board, the desk and the fire, 4 % of Den Fa's seat, but 48 % of the Bard on the stage,
100 % of the chimney and 92 % of the curtain. So it has to fade. (I'd said a gallery would hide the board and the desk. Along this wall, wrong.)

**Traps:** E picks the nearest zone on the **flat** (`ZonePromptUI.gd:218`), so a bed and the bench under it would fight: height must count. A second
walking mesh upstairs. Posts checked against Den Fa's and the Bard's routes. The camera already follows height (`camera_3d.gd`).

## 3. The works (17 drafted, 15 kept)
**P** people, **$** purse, **?** secrets. ⇄ = same ground, choose one. "Keeper" = somebody's day. All full game unless it says demo.

### 1. Upstairs · P · the second floor · Inn · 120 g, 2 days
- The house already has it outside: a timber storey, two lit dormers, nobody behind them. Inside, **eight bunks on a walk with a railing**, up the
  stair that's on the dais now, past your own door on its landing, and up a second flight (§2c). It fades in as you climb.
- *You see* **feet on the stair**: at closing they go up one by one, and you count who does. Dormers lit from the road. A name on each bunk.
- *For them:* a place to hang things. *Harder:* a dead person's bunk: give it to the newcomer, or keep it and hire one fewer.
### 2. Rooms of their own · P · upstairs, the dormer side · Guildhouse · 300 g, 4 days
- Three rooms, one to a dormer (a third is added), and five bunks left: **three and five, for eight people.** §4.
- *You see* each dormer lit only when that person is home. No log of its own: rooms 1 and 2 are warm if the hall's fire is kept. Room 3 never is.
- *For them:* the best thing you can give. *Harder:* five others watched you choose, from a bunk. **Demo: one dormer.**
### 3. Guest rooms ⇄ 4 · $/P · the wing · Guildhouse · 300 g, 4 days, heated
- Three rooms let to travellers. Not for the 25 g a night: **for knowing who you hire.** *You see* strangers at breakfast and on the stair.
- *For them:* a passer-by who stays three nights can be hired knowing who they are (your passing-adventurers wish).
  *Harder:* your wounded lie in a bunk among the sleepers, and the strangers get the stove; a guest may steal, or talk one of them into leaving.
### 4. Sickroom ⇄ 3 · P · the wing · Guildhouse · 350 g, 4 days, heated · keeper: one
- Four cots. A keeper takes a day off every wound (a Healer two; never under one day). *You see* the watcher on the stool, the lamp all night.
- *For them:* the hurt one remembers who sat there. *Harder:* your healer stays home; one log: the hall's fire or the sickroom's.
### 5. Washhouse · CUT: a bad day that fades a day sooner is a number nobody sees.
### 6. Training yard · P · right yard · Inn · 200 g, 3 days · keepers: a teacher and a pupil
- §5. *You see* the pair in the ring all day, and a post hung with one wooden token for each lesson taught.
- *For them:* a habit passed on for life. *Harder:* your best person at home for three days.
### 7. Old hands' house ⇄ 8 · P · left yard · Great House · 500 g, 6 days, heated
- Up to three can **stop going out**: no contracts ever again, half wage, off the eight. They may still teach, sit up, or keep watch.
- *You see* them on the porch at dusk. *For them:* the only end that is neither death nor dismissal.
- *Harder:* you give up your best so that they live, and some won't (a Brave one refuses until badly hurt, or asked twice).
  Only after **15 contracts**: without that line you'd retire anyone to get free keepers.
### 8. Cart shed and stable ⇄ 7 · P · left yard · Great House · 450 g, 4 days, 4 g a day
- One cart. Send it with one party: if they fail, **the one whose name is chalked on its tailboard** comes home wounded (5 days) instead of dead.
- *You see* the cart gone, then back. *For them:* you picked the name. *Harder:* which party; whose name; it holds one.
### 9. Terrace · CUT. 25 g an evening against teaching someone to live: nobody would pick it, so it was never a choice.
### 10. Brewhouse · $ · with the land grant · 100 g · all in `12_FARM_AND_BREWING.md`; it takes no new ground
### 11. Study ⇄ 12 · ? · tower's foot · Guildhouse · 450 g, 5 days, 2 g a day · keeper: one
- §6. *You see* one narrow window lit late; inside, a wall of scraps and red cord with a gap in the middle.
- *For them:* it changes the one who sits there. *Harder:* four nights running and they're worn out.
### 12. Strongroom ⇄ 11 · $/P · tower's foot · Guildhouse · 300 g, 4 days
- Every person has a box; a share of their pay goes in (`gold_earned` is already counted). No thief reaches it. *You see* eight small iron doors.
- *For them:* when they die you open it: what they were saving for, one line, and the coins. To their people, to a friend, or to the tax.
  *Harder:* that last one, on the 29th day.
### 13. Lookout ⇄ 14 · ? · tower's top · Great House · 350 g, 3 days · keeper: one
- The evening before a return the lantern is lit and the watcher counts: *"Three on the road."* **How many, never who.**
- *You see* the lantern. *For them:* those at home hear it too, and wait. *Harder:* you know, and there's a night to get through.
### 14. Raven loft ⇄ 13 · ? · tower's top · Great House · 300 g, 2 g a day
- Each party takes one bird. The day before they're due it may bring a few words in their way. Once, you may call them home: no pay,
  −1 reputation, no danger. *You see* birds on the ledge. *For them:* someone can say stop. *Harder:* four words to decide on.
### 15. Cellar and dig · ? · below · Guildhouse · 500 g, 3 days · keepers: one or two
- The chain comes off. Each stage (about 4 people-days) uncovers more of the pillar, down there and in the hall. Feeds the study; leads to 17.
- *For them:* the ones who dig hear it hum. *Harder:* a fall is a wound; the Crown mustn't learn (narrative-design.md:442).
### 16. Long table · P · the hall, in place of two stage tables · Inn · 60 g, 1 day
- Once in five days you can call a supper (15 g, a pint each). Everyone home sits. **A place is laid for each one who's out.** If someone
  has died, theirs is laid once more. *Harder:* six paying seats gone for good.
### 17. The Deep Way (Raphael's tunnel) · ? · out of the cellar, after the dig · Great House · 600 g, ~15 people-days · keeper: one
- **One dungeon, two doors.** The ruins on the ridge are the front door: public, long emptied, everyone thinks they end at the second floor.
  They don't. The dig's last stage shows stones running their way; your tunnel (80 m) comes out *under* them. **That** is the secret.
- **It runs about 3 m from the cemetery's wall** (town sketch coordinates). The diggers will know whose side of the earth they're on.
- *Opens:* **deep contracts**, chalked on a slate at the gate. Down in the morning, up that night or not at all, then three days' rest. Each one
  finished opens the next floor. **Danger 8 to 10:** at 5 or 6 a veteran would hardly notice (§10, 1).
- *Why send anyone:* not for gold. What's down there is had nowhere else: questions, a Prior thing to carry, and the only way on to whatever
  the seal is (beat 13; the Cleansed Dungeon's reward is still open, gdd.md:403).
- *You see* them go down through the hall's floor, past everyone; the bell rope; at the reveal, the trapdoor instead of the door.
- *For them:* some ask to go, some never will. The deepest they've been goes on their sheet. **You stop at the gate.**
- *Harder:* **a door opens both ways.** Someone keeps the gate each night, or something comes up (a barrel smashed, a sleeper wounded, worse each
  floor). No lantern, bird or cart down there. The Crown mustn't learn. Each floor, the pillar's hum thins. It can be bricked shut, and never
  dug again: with a party still below, if you choose.

**Never upgrades:** the Wall of the Fallen, the cemetery, the fire. Those are the game's floor, not its shop.
**If more must go:** 13, 14, 8, in that order (§10, 3 and 4). **The smallest set that still says it all:** 1, 2, 4, 6, 7, 11, 17.

## 4. Rooms
- **Giving one.** E on a door, then a name. They move in that night. Nobody asks for one; some will notice they weren't asked.
- **What's in it.** One thing from their class on the first night, one from their quirk within the week, then one for each strong memory
  (plan 13's `memories`), five at most: the glove of somebody dead, a stone from a ruin, a pupil's first bent arrow. About 30 small props.
- **What it does.** Wounded, they heal a day sooner there. Worn out comes after four quests, not three. The rest is being able to look in.
- **The window.** Lit when they're home, dark when they're out. From the road at night you can count who's back.
- **When they die.** Nothing is cleared; the window stays dark. Whenever you like, or never: **leave it shut** (the place is spent, this run; E
  gives the name); **give it to someone** (the things go in the chest; the newcomer keeps one out if they shared anything); or **give the
  things to a friend** (they take one; the rest goes to the cemetery).
- **The others** take it through plan 13's rules, with one concern added: *passed over*. Before upstairs is opened, everyone sleeps on the fireside benches.

## 5. Training, and what a level is
*2026-12-27: levels are to be shown as ranks, Clay, Bone, Ironwood, Steel, Silver, Orichalcum, at the same 0, 3, 8, 15, 25 and 40 contracts (GDD,
"Ranks"; BMAD Story 4.6, not built). The lesson below is unchanged: a new rank is when it falls due.*

**A level isn't a number, it's a lesson owed.** When someone's contracts cross 3, 8, 15, 25 or 40, `check_adventurer_level_up` marks
`lesson_due` (called from solo successes too, which it isn't today). The death chance keeps falling on its own, as now. The lesson is spent:

| Way | Price | What comes of it |
|---|---|---|
| **The road** | nothing | they teach themselves, from what happened. It may be a bad habit (leaves early; won't wait for others) |
| **The yard** | 3 days for both | **taught by a name.** One small habit of the teacher's, and **once, it saves them**: the first time they'd have died, they come home badly hurt, and the report says what they did and who taught it. Then it's spent |
| **The dojo** (map; story bible §5) | the master's terms | the first lesson only, before their first contract; some wash out. For strangers, by a stranger. The yard is between two of yours |

- **Who can teach:** someone two levels above who shares the class or has been out with them; or an old hand. Once per pupil.
- **It may not take:** one in six, oftener between clashing suits, never between two who came through a failure together.
  **It may hurt:** one in ten comes out WOUNDED a day or two; twice that for a Reckless one.
- **What you see:** the pair in the ring; that night they sit together; from then on the pupil does the thing. Garrick stands on the dais
  with his weight on the left foot. A month on, so does Mira. He has been dead two weeks.
- **On the roster sheet:** *"Taught by Garrick, days 31 to 34."* When a teacher dies, their token on the post is turned to the wood.
- No attribute point: that would be 2 or 3 % on every mission, which §0 forbids. Cards don't move here either: Epic 17 keeps the Arcana.

## 6. Research
**A question, a person, some nights.** The study holds one question at a time. Questions come from things brought home (the six artefacts
are six), from the dig, from a map's blank, from a book, from something a dying person said.

1. **Sit with it.** A keeper, at night. Every two or three nights, one **finding**: a true small observation in that person's own voice,
   pinned to the wall with their name. *(Swords)* "It's warmer on the north side. That's all I'll say." *(Cups)* "I talked to it. I felt stupid. It went quiet."
2. **Three findings make two readings.** You choose one. *"It's counting."* / *"It's listening."* **The game never says which was right.**
3. **Each reading opens one door in the world and shuts the other for this run:** a place on the map with a contract, a recipe (a remedy,
   mead), a stage of the pillar, something Den Fa will only say to someone who believes that. Never a percentage.
- **Who sits matters.** Two people find different things in the same stone. Four nights running and they're worn out; some start to like it.
- **Pace:** about eight nights a question, so four or five of some twelve in a run. Den Fa notices which.
- **If the finder dies,** their scraps stay up: the next reader works from a dead friend's handwriting. **Across runs** the Codex keeps every
  finding and who made it, never an answer.

## 6b. The noble who pays for part of the dig (Raphael's idea; a random event, about two runs in three)
**Who.** Someone of a landed house, whose interest is the pillar. The run rolls which (the thief's hidden guilty / innocent works this way already):

| | Wants | Pays in | What goes wrong |
|---|---|---|---|
| **the Collector** | the things | gold, promptly | takes the one your people bled for |
| **the Mourner** | to hear what's down there: someone of theirs went | gold, and waits in the hall | tell them the truth, or that you found nothing |
| **the Promoter** | to be seen with it | gold, and guests every week | a full till, and too many eyes |

**Two visits.** *The look* (from Known, 25): they come in, stand at the bar, put a hand on the pillar, and leave a card. Nothing is asked. *The offer*
(once the chain is off and one stage is dug): each morning 4 in 100, over 25 mornings.

**The offer is a portion, and you name it.** Gold alone would be a poor gift: the dig's real price is your people's days. So they send **diggers**.

| You let them pay | They give | They take |
|---|---|---|
| **a third** | 170 g, two diggers | first look: they see each find before you do |
| **half** | 250 g, four diggers: half the days | every second find is theirs, so half the study's questions |
| **all but the door** | everything, no day of yours | their overseer holds the cellar key. You ask for it |
| **nothing** | — | they put the money into the **ruins on the ridge**, and dig down from floor 2 toward you (17) |

- **Their diggers die too.** A fall takes one; the overseer sends another. **Is that name cut on your wall?** Nobody makes you.
- **The secret gets a price.** Each visit, guest and overseer adds to what the Crown has heard (beat 13: *"best keep this quiet"*). Hidden, felt later.
- **Around them:** your people stop talking when they come in. Den Fa changes seat. Hessa: *"A house like that paid for my father's dig. On time, too."*
- **Out of it:** pay back half as much again, or show them something false once. The Mourner forgives that; the Collector never does.
- **If it never happens,** nothing is missing: you dig with your own people, slower, and it's yours.

**Challenged:** *a windfall is dull* when gold piles up, so it buys days. *A random event must not be a key*, so nothing waits on it. *Refusing must cost
too*, so they dig from above. It can't be a plain disturbance: those stop at reputation 50 (`disturbance_reputation_below`), and this comes later.

## 6c. How feelings work, and what the game needs because of it
**I was wrong to call a storyteller wrong here.** RimWorld's presses, gives breathing room, presses again, and weighs whether someone died lately [1]. That's
a rhythm, not a hail of disasters. What holds of the objection is narrower: **a disaster only makes you care if these six are in place.**

| What's known | So, in the game |
|---|---|
| **No care, no feeling.** A feeling is a fast judgement: does this touch what I care about, who did it, can I cope? Same event, different people, different feelings (appraisal theories [2]) | Nothing terrible to someone you haven't lived with a few days. Plan 13's "trait = what they care about" is already this |
| **Pain bonds when it's shared.** Groups who hurt together trusted each other more [3]; a re-test found that sharing was the necessary part, through empathy [4] | Two or more are in it, and **you are there**: in the hall, not in a morning report |
| **One face.** Compassion already drops between one person and two [5] | Every event has one person at its centre. The other seven are how they take it |
| **Memory keeps the worst moment and the end**, hardly the length (174 results; weaker for a whole day) [6] | One moment, then **a morning after**. Short is fine, no ending isn't |
| **We see stories in very little.** Players draw more meaning from an event than the rules hold; shared history "induces meaning" [7] | State facts, never tell the tale. Few people (eight), each with a past you can see |
| **Being hit by what you could neither foresee nor change teaches you to stop caring** (learned helplessness; general knowledge, not re-read) | A sign at least a day before. A choice during. Never a death from dice alone |

Players' attachment to characters runs from pride in their skill to deep worry for them (213 players, seven kinds [8]): **skill and weakness must both show.**
**What isn't known:** nobody I found tested "hardship makes you love a game character". This is carried over from people to pixels; a playtest has to say.

<sub>[1] rimworldwiki.com/wiki/AI_Storytellers · [2] Moors, Ellsworth, Scherer, Frijda 2013, *Emotion Review* 5(2) (abstract only) · [3] Bastian, Jetten, Ferris 2014, *Psychological
Science* · [4] *J. Pacific Rim Psychology* 2020, "Pain and sharing" · [5] Västfjäll, Slovic, Mayorga, Peters 2014, PLOS ONE (summary only) · [6] Alaybek et al. 2022, meta-analysis (summary only) ·
[7] Tynan Sylvester in Rock Paper Shotgun, 2016 · [8] Bopp et al. 2019, CHI PLAY (abstract only)</sub>

## 6d. The event generator (the GDD has none; PRD FR-44 only has disturbances)
**One picker, each morning after the reports,** where `_advance_disturbances` and `_advance_bard` run now. It asks one thing: *what happens here today, and to whom?*

- **Strain**, hidden, 0 to 100. Up: a death 25, a wound 6, a failed contract 5, purse under three days' costs 10, no beer or no wood 4. Down: a calm day 4, a good
  return 5, a supper 8. (All drafts.)
- **It presses** until strain passes 60 or something big happens, **then breathes** until it's under 25, four days at least. After a death: **three days with
  nothing bad,** only small kindnesses. The empty seat (plan 13) has the room to itself.
- **Limits:** one visitor a day (K-20), one small thing a day, one big thing in six days. Passers-by have their own place and don't count.
- **Out of ten:** four small human things, three joys or arrivals, two troubles, one disaster.
- **Whom it picks,** the line that matters most: their concern fits (×3); something unfinished with somebody (×2); you haven't spoken in five days (×2); was at the
  centre in the last ten days (×0.2). Two others react, no more.
- **One row of data each** (`data/events/events.json`): needs, weight and what in the house changes it, whom it picks, sign, moment, two or three choices,
  trace, cooldown, once a run or not. The outcome is rolled **when the sign shows**, so reloading doesn't help.

| Event (DRAFT) | The sign before | You choose | What stays |
|---|---|---|---|
| **Chimney fire** | smoke smells wrong, two evenings | water and everyone, or one room first: whose | a black bay; who ran in, who ran out |
| **Fever** | a cough; a plate not finished | who sits up; shut the wing; pay for the healer | who sat there |
| **Storm night** | nobody on the road by noon | open to strangers or bar the door; who goes to meet the late party | one night with all of them in one room |
| **Road cut** | the river's up | send someone, or wait | home two days late, closer, or not speaking |
| **An old debt** | a stranger asks for one of yours by another name | pay, lie, or let them talk | the name they had before |
| **The other guild's offer** | one of yours, twice, at the same table as their man | match it, say nothing, let go | you know their price |
| **The mother** | a letter | the truth, a kinder thing, "we never had them" | what she leaves at the wall |
| **The brawl** | two who used to sit together don't | step in, let them, send both on one contract | a chair that stays broken |
| **Hungry winter** | fewer patrons; children at the back door | feed, put to work, close | one of yours gave their own plate |
| **From below** (17) | the bell rope has moved | who goes down | a wound; a nailed gate |
| **Two of them** (joy) | always the same two seats | close the hall for an evening, or not | a pair. Then one goes out on a contract |
| **A good day** (joy) | none | nothing | somebody laughs who hadn't since Thorne |

**Arrivals** use the same table: the noble (§6b), the dojo master, the passing adventurers, the Wanderers (10.6), FR-44's merchant, envoy and mage, Hessa's first
evening. **Kept as they are:** the four disturbances (reputation 50 stays for the thief and the drunk) and the Bard become rows that call today's code;
the King's messenger keeps his day. **Modules change the rows:** the sickroom softens the fever, the strongroom stops the thief, the tunnel makes "from below"
possible, the walk is where the storm night is talked over. **And rows ask for modules:** they are the *trouble* of §2b.

## 6e. Narrative: how the random becomes a story
1. **The spine** (about 25 beats, hidden score). Never rolled, never blocked; on a beat's day the generator keeps quiet.
2. **The thread.** Each adventurer has one, three steps out of their card's secret: *a habit you notice → something from before turns up → they choose.* A step has
   no date. **It waits until an event picks that person, then rides on it.** So a fever isn't a fever, it's the night Elira says who taught her.
3. **The event.** What happens, as fact.

- **It comes back.** Every big event returns at least once, five days on or later, in somebody's mouth or as a mark in the house.
- **The house book.** After a big event the Ledger prints the facts (the day, who was there, what you chose) **and leaves one blank line. You may write in it.**
  At the run's end it can be saved as a page. This is the nearest thing to the r/RimWorld post: the game keeps the facts, the story is the player's.
- **No heroics by script.** Who ran in is their trait, their concern and who was inside. Sometimes nobody does.

**Six days, facts only.** *Day 14* the smoke smells wrong. Mira says so; you're busy. *Day 15* again. *Day 16, night:* fire in room 2. Garrick is asleep in it. You send the
water to the stair. Mira goes in; Elira doesn't. *Day 17* Garrick's hands are bandaged; he can't hold the cup. Mira sits across from him and says nothing about it.
*Day 19* Hessa: *"That flue wants a proper throat. I said so to nobody, so that's on me."* A drawing. *Day 24* Garrick has moved his stool to Mira's table. In the book,
under day 16, a blank line.

**Challenged**
- **It stands on plan 13.** Events happening to cards in a list attach nobody. Steps 1 and 2 of that plan first.
- **Writing:** twelve events × four suits' reactions is about 5,000 words. Start with three: **storm night** (needs only the hall and the people), **fever, brawl.**
- **Two meters will fight.** Strain is hidden and only paces; it must never be shown, nor change a mission's chance.
- **Too kind?** Three quiet days after every death could be learnt and used. Nothing is *safe* in them: people can still be sent out and die.
- **Reading the player's pain is a trick.** If they notice the game goes easy, it's spoiled: so the quiet days bring small things, not presents.

## 7. Across runs (Legacy)
**The heart is the same in every run; what you built round it stays behind.** This keeps all four lines of §1's first clash:

- **The constant (:470).** Same hall, bar, hearth, door and pillar, in the next settlement, on the next pillar of the network.
- **Expanded (:439) and revealed (story bible).** Places start empty and the pillar low again: each generation builds its own.
- **Upgrades persist, the old guild becomes a rival (:790).** Your old house still stands, on the new map, with the works you gave it. The
  rival is strong where you built: a yard means their people come home more often; a raven loft, that they hear of work first; your tunnel is
  theirs now, and so is the noble's half of it. Two or three of the people you left may still sleep in the rooms you gave them.
- **The heir carries one thing** out of one room (their teacher's token, a cup, a key). It hangs in the new hall. No bonus. The first new
  work of that kind is raised a day sooner, because somebody there has done it before. (Demo: one run, so none of this.)

## 8. Where it attaches, and what it needs
The hall (inside, 20 × 24 m) and the tavern (outside, 8 × 8 m and a wing) don't match in size, but **they agree in direction**: since
2026-12-03 the front door is in the hall's **east** wall (x 15, z 1.2; it was in the south one), so inside east is outside east, and inside
north is outside north. Outside it is a small yard: grass and the town's cobbles (`scenes/game/HallYard.tscn`).

**Open: where the wing grows.** The sheet and the table below were drawn when inside east was outside north. North of the tavern is still
open ground, but the hall's north wall is a full one with the dais in front of it. The bay's spot off the east wall (z −13…−6) is still
free, 5 m north of the door's yard; it is now the tavern's front, left of the door as you face it.

**The sheet** (`<art>/generated/tavern_layout_2026-12-02.png`, drawn by script: the ground and the hall to scale from the game's and the town
sketch's coordinates, the depths only sketched) has the ground outside, the hall inside, the second floor, the three
steps, and a cut from the cellar to the ruins. Drawing it moved four things:

| Place | Ground (x, z) | Why it moved |
|---|---|---|
| ruins' track | starts (−19.5, 5.5), then (−19.8, −8) | the wing stands on today's start |
| the wing (3 ⇄ 4) | x −28.5…−22.5, z 1…7 | one bay now that rooms are upstairs: 11 m clear of the cemetery |
| right yard (6) | x −17.5…−9.5, z −4…5 | clear of the moved track |
| left yard (7 ⇄ 8) | x −20…−12, z 14.5…21 | the road bends into the old spot |
| tower (11 ⇄ 12, 13 ⇄ 14) | x −33.2…−29.2, z 3…7 | unmoved |
| upstairs (1, 2) | over the hall; dormers on the south slope, which the camera sees | unmoved |
| brewhouse 10 | x −29.3…−23.1, z 15…19 | unmoved |
| inside: the bay | off the east wall, x 15…21, z −13…−6 | behind the bar, in view; **open since the door moved (above)** |
| inside: upstairs | a walk and rooms along the west wall, x −5…−1, z −13.3…4.5, floor 4.15 m; second flight from the landing (−4.4, 2.0, −17.5) | it fades, so it hides nothing (§2c); **replaces panel F of the first sheet** |
| inside: cellar hatch (15, 17) | (−2, −13.5), in front of the dais | already there, chained |

| Work | Reads from the town camera as | 3D pieces (A7 in the catalogue; a town building is ~8k triangles) | Budget |
|---|---|---|---|
| 1, 2 | the two dormers, lit or not; a third for 2 | the second flight, walk, railing, four posts, 8 bunks, partitions, box bed, chest, ~30 props at ~150; a lying pose (there's no sleeping clip) | 12k in, drawn only while it's faded in |
| 3 ⇄ 4 | a short low wing right of the front gable, three windows; a stove pipe if it's the sickroom | one bay shell; inside: one cutaway bay, cot (B8) or bed, stove | 7k + 8k in |
| 6 | the front ground right of the road: nothing hides it | ring fence, post, dummy, butt, lean-to | 6k |
| 7 ⇄ 8 | the front ground left of the road: nearest the camera, **keep it under 4 m** | cottage, porch / shed, cart; the pony is a later rig | 8k / 7k |
| 11–14 | over the ridge: a 13 m tower at the back corner shows its top 9 m | foot, middle, two tops (a lantern platform / a loft); inside: a study alcove in the north wall | 9k + 4k in |
| 15, 16, 17 | not seen outside; spoil heaps by the ruins' track while 17 is dug | cellar room, dig, hatch (B16, F1); a long table; tunnel mouth, shoring, gate, bell (F2, F6) | 9k, 1k, 4k in |

All of it: ~40k outside (the tavern alone is 88k today), ~30k inside, loaded only if built; measure the inside bays against the hall's draw
budget. One-piece Spellcast models suit the open ones (yard, shed: E15 showed it); wing and tower join A1, so Kit (`qtavern.py`).

**Code, when it comes:** one child of GameManager, `works`, saved through `get_save_data()`; data in `data/tavern/works.json`; on by the
`tavern_upgrades` flag. Keepers need one more `AdventurerStatus` value (KEEPING), so `get_ready_adventurers()` stays the only check. Its
`count()` is what Epics 10 and 20 already expect. Dormers and wing windows need a material each (one shared glass today).

## 9. Build order (each leaves a working game)
0. **Measure money** over Day 1–30 (a log, no more).
1. ~~**The fade, on grey boxes**: the second flight, the walk, the railing, E to lean.~~ Built 2026-12-03 (§2c).
   Then **Hessa at the bar** (seat, one pour, the door) **and one room, one key**: the walk's first two bays and one door, which you give to a name.
   Lit when they're home, dark when they're out, their one thing in it from the first night, left dark after a death.
   *If that isn't felt, look again at §4 before building the rest.* It suits the demo.
2. **Works and the beam:** the Inn step, upstairs (1) with the feet on the stair, 16, the raising, the names.
2b. **The picker with three events** (storm night, fever, brawl), after plan 13's steps 1 and 2. The four disturbances and the Bard move in unchanged.
3. **The yard and the lesson** (6, §5). Fills the empty level-up.
4. **Rooms upstairs (2) and the wing (3 ⇄ 4):** things in them, the sickroom. Needs plan 13's steps 1 and 2.
5. **The study and the cellar** (11, 15, §6), then **the noble** (§6b).
6. **The Great House** (7; 8, 13, 14 only if §10 is answered), then 12.
7. **The Deep Way** (17), once the ruins on the ridge take contracts at all (E30 and dispatch are still open).
8. **Legacy**, with Epics 21 and 22.

## 10. Where this plan is weakest (challenged 2026-12-02)
1. **Veterans hardly die.** From the game's own formulas (a quick model: average recruit, alone, no traits): with 30 contracts someone wins 95 % at
   danger 5 and dies on 1 contract in 100; with 10 contracts, 17 in 100. So the late game goes slack, and **"deeper, difficult" has to mean danger
   8 to 10** (30 contracts: 71 % down to 55 %, 7 to 12 deaths in 100). It's the best argument *for* the tunnel.
2. **The Great House's gate can be gamed.** About 4 recruits in 10 reach 8 contracts if danger rises with them, 5 in 10 if you only send them
   to pick herbs. It rewarded timid play; hence "two at danger 3 or more" in §2, which needs one more counter per person.
3. **Lookout and raven work against the Reveal.** They hand out the evening before what the Reveal is for. And outcomes are rolled on the night of
   return (`_resolve_solo_mission`), so a count the evening before means rolling early and saving it. I recommended them at first; now I'd wait.
4. **Too many savers.** Sickroom, lesson, cart, raven and old hands each soften death, and veterans are already safe. All five, and the Wall of
   the Fallen stays empty. Keep 4, 6 and 7; hold 8 and 14.
5. **Eight people may be too few.** Sickroom 1, yard 2, study 1, gate 1: five of eight at home. Either that's the dilemma or it's a stuck evening.
   Ten days played on paper will tell, before any code.
6. **Upstairs is out of sight from below.** The fade makes it so on purpose. What carries it: feet on the stair, the dormers, and the railing, which
   gives a reason to go up every evening.
7. **Attachment can't be bought.** A room is a *place* for it; plan 13 makes the person. Rooms before plan 13 are furniture.

## 11. Decisions for Raphael
0. **Upgrades come only from drawings,** and drawings from trouble and talk (§2b): no shop list. Recommended: yes.
1. **Rooms need people in them** (§2, rule 2). Recommended: yes, after the ten days on paper. *Everything else rests on this one.*
2. **The heart stays, the rest is each generation's, the old house becomes the rival's** (§7). Recommended: yes.
3. **Beds:** 5 people until upstairs is opened, then 8. Recommended, full game only. **Rooms upstairs, so one wing bay, not two:** recommended, it's cheaper.
4. **The pillar** starts low and the cellar raises it. Recommended, full game only.
5. **The old hands' house:** may an adventurer stop and live? Recommended: yes. It's the only happy end a person can have here.
6. **The tunnel: one dungeon, two doors,** public above and secret below (17). Recommended: yes; it also settles how E30 ties to the dig.
7. **A lesson saves a life, once** (§5), in place of a stat. Recommended: yes, and then no cart (8).
8. **The noble pays in diggers, and owns a share of what's found** (§6b). Recommended: yes.
9. **Events may hurt and kill, with a sign before and a choice during; after a death, three quiet days** (§6d). Recommended: yes.
10. **The house book:** one blank line the player may write (§6e). Recommended: yes, small and late.
11. **Demo:** step 1 only. Recommended, after plan 13's steps 1 to 3. **Lookout and raven:** wait until the Reveal has been playtested.

## 12. Pictures (concepts, 2026-12-02, nothing locked)
Layout: `tavern_layout_2026-12-02.png` (its panel F is out of date) and `tavern_inside_2026-12-02.png` (§2c). Pictures:
`<art>/generated/tavern_modules_2026-12-02.jpg`; each in `<art>/generated/concept/A7_*_rough/`. **All six have dark ink outlines the
prompt forbade** (the last two in stronger words still): right for shape and idea, wrong for finish.
- **Whole house** (right): a tall old heart, each addition by other hands; tower, wing, yard where §8 puts them. *Wrong:* torn cart canvas and
  missing shingles (run down, not rough-hewn); two wing windows, not three; steel swords.
- **2 Rooms** (best): reads at once; the middle room, left as it was, is the whole idea. *Wrong:* the boots are in the dead one's room; the back wall steps.
- **4 Sickroom** (right): the shawl on the watcher's stool, the shelf of small things. *Wrong:* flat daylight, two doors; it should be night.
- **6 Yard** (right): tokens, post, ring; ready to model. *Wrong:* coat hangers.
- **7 Old hands** (right): two chairs, a game half played, boots in a row. *Wrong:* over 4 m, so too tall for that spot (§8).
- **15 / 17 Cellar** (half): gate, bell, slate and watcher's stool work. *Wrong:* **the tunnel climbs**; the pillar stands loose instead of going up
  through the ceiling. Redo. **11 Study:** not made (the service hung twice); its job is still pending.
- **The whole house cut open, in the portraits' pixel style** (2026-12-05, n8n `K6_tavern_cutaway`, four tries). **Picked by Raphael:**
  *"I LOVE IT! It's perfect ! [...] It's exactly the concept"* (`<art>/picked/K6_tavern_cutaway.png`; the copy below is a smaller JPEG).
  Cellar and tunnel mouth, hall, rooms above, kitchen, brewhouse, sickroom wing, tower. *Right:* the pillar comes down through the cellar;
  gate, bell, watcher and barrow at the tunnel; every addition by other hands. *Wrong:* no study shown; the kitchen a step below the hall;
  a modern cook's hat. A picture of the idea, not a plan. His ideas on it are rows T6, T7, T8, H7 and H8 of `15_IDEAS.md`.

![the tavern cut open, 2026-12-05](14_tavern/14_tavern_cutaway_concept.jpg)

## 13. From this plan to the epics
Raphael, 2026-12-02: one file lists every idea he has had: **`15_IDEAS.md`**, written by another session on his go. Only this plan's
part is here. Searched the same day: `epics.md` has no epic that makes an upgrade, yet **counts them** in the fame score and the hidden threshold
(`upgrades_purchased`, epics.md:2512, 3949, 4056; gdd.md:106), and gdd.md:198 says no upgrade grid in v1 (§1). The correct-course has to settle both.

| This plan's | Epic (proposed) |
|---|---|
| Works, rooms, lessons, questions, the carpenter, upstairs, the tunnel, the noble (§2 to §6b, §7) | **new 27** The house grows |
| How feelings work (§6c) | **new 28** The people in the hall, with plan 13 |
| The event generator (§6d) | 14, amended: today it has only the disturbances |
| Threads; the house book (§6e) | 10 and 17; 18 |

**Order:** 13 and 14 into git (both untracked, his go) → sort each idea demo, full game or parked → one correct-course (GDD, narrative, `epics.md`) → sprint
planning last, since it builds the tracker out of `epics.md`. **Stories for the demo part only:** 13's steps 1 to 3, step 1 here, the storm night. The tracker
(2026-11-30) already has 17 stories ready and 11 in review.
