# Eternal Guild — The Homage Cast

**Status: DRAFT, started 2026-11-29.** Every name, look and line below is a proposal for Raphael to
rewrite. Nothing here is built.

This is the "separate narrative doc" that PRD decision 038 asked for (2026-06-17: homages and
references delivered as story content through quests and the Bard). The list of sources is the
"References and Inspirations" appendix of the BMAD `narrative-design.md`
(`F:\bmad - shiningsun desktop\_bmad-output\planning-artifacts\narrative-design.md`, line 1041).

Raphael, 2026-11-29: *"I'd like to insert characters that look like or are inspired by the manga
elements listed above."* So this doc is mostly characters: one original character per series, each
with one detail that winks at the source.

---

## 1. The rules (read before adding anyone)

1. **Inspired by, never a copy.** Each character takes an *archetype* (the role, the feeling) from
   its source and adds **one wink**: a single detail a fan recognises. Everything else (name, face,
   outfit, colours, weapon, voice) is our own.
2. **The cosplay test.** If someone could wear our character's outfit to a convention as the
   original character, it's too close. A fan should smile; a stranger should see an original
   character.
3. **No names, no quotes, no logos.** No character or place names from the source, no catchphrases
   or famous lines (paraphrase the idea in our words), no emblems or marks copied.
4. **AI prompts never name the source.** n8n concept-sheet prompts describe the look in our own
   words and never name the series or the character. Image models copy known designs when given
   the name, and the prompt log (`catalog.csv`) stays clean for Steam's AI disclosure.
5. **The game's tone wins.** A homage that breaks the mood (too silly, too dark, a wink nobody gets)
   gets cut. Made in Abyss and Berserk especially: take the weight, not the gore.

---

## 2. Where they can appear

| Vehicle | Where it lives | State today | Good for |
|---|---|---|---|
| **The Legendary Wanderer** | Story 10.6 (backlog): the Bard's rumour, then the Wanderer at the door, a temporary hire with a questline, logged in `codex.dat` | not built | the big homages: a full character with a questline |
| **Rare applicants** | the daily hire pool (Epic 4; names in `data/characters/names.json`, traits in `traits.json`) | the pool is built; no "rare named applicant" yet | a character who joins your roster |
| **Disturbance visitors** | `data/disturbances/disturbances.json` (Story 14.4: `thief`, `rowdy_drunk`, `grieving_family`, `rival_guild_rep`) | built, DRAFT words | comic or tense one-day visits |
| **Patrons** | `data/characters/townsfolk.json` + `data/dialogue/patron_lines.json` (`origin_flavor`) | built | a regular with a few lines |
| **The Bard's songs and hooks** | `data/narrative/bard.json` (`rumours`, `hooks`; Story 9.4) | built, DRAFT | announcing a Wanderer; quest hooks |
| **Rumours** | `data/dialogue/rumours.json` (Story 8.5) | built | one-line foreshadowing |
| **Lore graves** | `data/legacy/lore_graves.json` (Story 19.2, ready-for-dev) | not built | an epitaph that winks |
| **Prior artifacts** | `data/economy/artifacts.json` (Epic 12) | built | a found object with a story |
| **Kingdom Chronicle** | Story 10.5 (backlog) | not built | headlines |
| **The dungeon beneath the tavern** | narrative-design §Side quests; the chained cellar trapdoor on the guild dais (built 2026-11-29, 309fedb) | the trapdoor is a prop | the Hellsing and dungeon-builder homages |

---

## 3. The cast

Each entry: the **archetype** we take, the **look** (ours), the **wink** (the only borrowed
detail), where they appear **in the game** with a sample line or two, and what we **never** use.

### 3.1 Hellsing → Aldous Crane, the Lodger Below

- **Archetype:** the monster the guild keeps chained to fight worse monsters. Power with a cost;
  courteous and terrifying.
- **Look:** very tall and gaunt, pale, black hair to the shoulders, a long charcoal frock coat with
  a high collar, grey gloves.
- **Wink:** small round spectacles tinted amber, never taken off.
- **In the game:** he rents the cellar behind the chained trapdoor and only comes up after dark. He
  is the dungeon-beneath-the-tavern questline's ally: he deals with what climbs up, and his price
  is never gold.
  - *"Leave the chain on, Guildmaster. It reassures the guests."*
  - *"I don't eat what I hunt. Mostly."*
- **Never:** a red coat, a wide-brimmed hat, guns, a name that plays on Dracula.

### 3.2 Berserk → Varr Ironhand (Legendary Wanderer)

- **Archetype:** a mercenary who survived what should have killed him and keeps walking. Endurance
  at a brutal cost.
- **Look:** broad and heavily scarred, cropped dark hair, a dented breastplate under patched
  travelling gear, a plain, pointed longsword (not a cleaver or a slab: the iron arm is his only wink).
- **Wink:** a crude iron left hand, bolted on.
- **In the game:** the Bard sings of a man with an iron hand who cleared {place} alone. He is a
  strong temporary hire. His questline: something follows him, and the hall's candles gutter while
  he stays.
  - *"I'll sleep by the door. If I shout in the night, don't wake me. Just bar it."*
- **Never:** a door-sized slab of a sword, black full plate with a beast helm, a brand on the neck, a
  cannon arm, an eyepatch.

### 3.3 KonoSuba → two comic regulars

**Wenna Once-a-Day (patron)**
- **Archetype:** the mage who knows exactly one spell, and it's enormous.
- **Look:** small, wild dark hair, a crooked pointed hat and an oversized dusty cloak.
- **Wink:** she casts her one spell once a day (outside: the windows rattle), then collapses and
  has to be carried home.
  - *"I could learn other spells. I choose not to."*
- **Never:** an eyepatch, a red dress, a chant.

**The Lady of the Springs (disturbance, a `rowdy_drunk` variant)**
- **Archetype:** the useless goddess.
- **Look:** a woman in pale blue robes, damp hems, a crown of reeds.
- **Wink:** she insists she's a goddess, drinks on credit and sobs when asked to pay. Now and then
  she heals someone by accident.
  - *"Do you know who I* am*? Put it on my tab. My divine tab."*
- **Never:** blue hair with a hair ring, her name, her party.

### 3.4 Record of Lodoss War → Saelith and Sir Brannick (Legendary Wanderers, a pair)

- **Archetype:** the classic heroes' pair, the high-elf archer and the young knight, walking the
  long war together.
- **Look:** Saelith, a high elf with long ears, a thin silver circlet, travel-worn green and gold,
  a longbow. Brannick, plain old-fashioned plate, a round shield, more earnest than skilled.
- **Wink:** the elf-and-knight pair, and her circlet.
- **In the game:** a two-slot temporary hire. Their questline is an old war one side keeps
  restarting.
  - *"He snores. I've told him for nine years."*
- **Note:** Den Fa is already this series' deepest nod. The King's secret advisor who keeps the
  powers in balance from the shadows is the "grey witch" idea, in our own design.
- **Never:** the original pair's names or outfits.

### 3.5 Grimgar of Fantasy and Ash → those who woke here (applicants, a lore grave)

- **Archetype:** ordinary people who woke up with nothing and learn to fight because they have to;
  the first loss.
- **Look:** plain recruits in mismatched hand-me-down gear.
- **Wink:** they remember nothing before arriving in town, and the first one they lose is their
  healer.
- **In the game:**
  - A rare applicant trait, *Woke Here*: "Remembers nothing before the day they walked into town."
    It echoes the intro's Forgetting.
  - A lore grave in the cemetery (Story 19.2): *"OUR HEALER. HE KEPT US ALIVE THE FIRST WEEK."*
- **Never:** names, the volunteer corps.

### 3.6 DanMachi → Pip "the Rabbit" Harrow (rare applicant)

- **Archetype:** the rookie with a crush on a legend, who grows absurdly fast.
- **Look:** a slight teenage boy, short white hair, a cheap leather vest, a hand-me-down dagger too
  big for him.
- **Wink:** the white hair and the patrons' nickname for him, "the Rabbit". His trait: he gains
  experience faster than anyone.
  - *"Is she here? The sword-saint? I mean... no reason."*
- **Never:** red eyes, the tiny goddess with the ribbon, the tower.

### 3.7 Mushoku Tensei → Ruan of the Hollow People (Legendary Wanderer)

- **Archetype:** a warrior of a people everyone fears, gentle with children. A second chance.
- **Look:** very tall and lean, long black hair, grey-pale skin, a long plain spear.
- **Wink:** a single gem set in his brow. Ours is **teal**, so he is Prior-touched, which ties him
  into our lore.
- **In the game:** patrons leave their tables when he comes in. His questline: clear his people's
  name.
  - *"The children aren't afraid. Only their parents."*
- **Also:** a rare applicant line for the "do it right this life" idea: *"I wasted my last life.
  Not this one."*
- **Never:** green hair, a red gem, a trident, the people's name.

### 3.8 Goblin Slayer → the Rat-Catcher (Legendary Wanderer or rare applicant)

- **Archetype:** a joyless specialist who only hunts the lowest monster, and is the best at it. The
  guild as a bureaucracy of death.
- **Look:** a cheap, dented full helm he never removes, scuffed mail, a small buckler on the arm,
  a short sword he throws away and replaces.
- **Wink:** the helm stays on, and he only takes goblin contracts (the goblin warren missions,
  landmark D5).
- **In the game:** he turns up when goblin contracts go unclaimed. Hired, he refuses every other
  mission.
  - *"Goblins?"* / *"Not goblins. No."*
- **Never:** his title, a helm with a single plume or horn, the priestess.

### 3.9 Delicious in Dungeon → Brannoc the Dungeon Cook (patron, then Legendary Wanderer)

- **Archetype:** the dungeon as an ecosystem. Eat what you kill; food is survival and community. A
  perfect fit for a tavern.
- **Look:** stout, a tidy braided beard, an apron over mail, a cleaver at the belt.
- **Wink:** a battered iron cooking pot strapped on as his shield, and his monster recipes.
- **In the game:** first a patron who complains about the menu. As a Wanderer, his questline adds a
  monster stew to the tavern (Epic 15's production).
  - *"You killed it. Now you eat it. That's manners."*
- **Never:** a horned helm, the original party, names.

### 3.10 Made in Abyss → Mother Ost of the Edge (an NPC at the chasm, rumours)

- **Archetype:** the depth that calls you down. Wonder over darkness; coming back costs.
- **Look:** a very old, very tall woman in layered delver's gear, rope and hooks.
- **Wink:** a white whistle on a cord at her neck.
- **In the game:**
  - A family of rumours about the chasm at the world's edge (`rumours.json`).
  - Later, a questgiver at the chasm landmark (planned, art brief).
  - *"Going down is easy. It's coming back up that changes you."*
- **Never:** child delvers, the robot boy, the whistle ranks by name, the curse's name. Keep it to
  wonder and cost.

### 3.11 Frieren → Ithra, Who Has Done This Before (Legendary Wanderer, across runs)

- **Archetype:** an elf who outlived her party and walks the same road again, slowly learning what
  it meant. The loop as the point: our game's own theme.
- **Look:** small and slight, long ears, ash-brown hair in a loose braid, a weathered grey cloak, a
  plain staff with a cracked crystal.
- **Wink:** she collects useless spells and trades them, such as a spell that keeps the ale cold or
  one that stops the sign creaking.
- **In the game:** she is the one Wanderer who **remembers earlier runs**, saved in `codex.dat`
  beside Den Fa's hourglass loop.
  - *"I was here when this was a different tavern. The pillar was shorter."*
  - *"Last time, your predecessor kept bees."*
- **Never:** white twin-tails, a white-and-gold coat, red earrings, her old party.

### 3.12 The Unwanted Undead Adventurer → Lenn, the Masked Applicant (rare applicant)

- **Archetype:** the underside of the guild. A man who died in a dungeon, came back as something
  else, and still wants to be an adventurer.
- **Look:** a hooded cloak, gloves, a cheap carved mask covering the whole face; no skin ever shows.
- **Wink:** the mask he can't take off, and he never eats or drinks, in a tavern.
- **In the game:** a rare applicant with the trait *Doesn't Eat*.
  - *"No ale, thank you. I've... lost the taste."*
- **Never:** a skull mask, his name.

### 3.13 Fairy Tail → the Brawl (a `rival_guild_rep` variant; Epic 26.6's rival guild)

- **Archetype:** the guild as a loud family. Brawls that end in drinks.
- **Look:** a rival guild whose members wear their guild mark painted on the skin (a hand, a
  shoulder). Their leader is a hot-headed young brawler whose fists smoke when he's angry.
- **Wink:** the mark on the skin, and the brawl where the whole hall joins in and then everyone
  drinks together.
  - *"Your guild? Cute. Ours burns down our hall twice a year."*
- **Never:** a scaled scarf, pink hair, their emblem, a flying blue cat. **Our cat stays an ordinary
  cat.**

### 3.14 Maou no Hajimekata → the Builder (never seen)

- **Archetype:** dungeon-building from the overlord's side.
- **In the game:** notes found in dungeons and beneath the tavern (artifacts and Codex entries), a
  builder complaining about adventurers.
  - *"Third time this week someone has disarmed the pressure plate in the east hall. Rebuilding it
    lower."*
  - It ties into Epic 26.12 (the Unseen, the Demon King). **Den Fa is "the Architect"**: whether
    that's a twist is Raphael's call.
- **Never:** anything else from it (the source is adult-rated; we take only the builder's angle).

### 3.15 The Faraway Paladin → Tobin, Raised by the Dead (rare applicant)

*(Added 2026-11-30 at Raphael's request.)*

- **Archetype:** a young man raised by the dead in a ruined city, sent out by them to live the life
  they lost. Gratitude, faith, a good person on purpose. It fits the game's cosy-about-death tone
  (Story Bible §6) and the legacy loop: the dead handing someone on.
- **Look:** a tall, broad young man with a kind, plain face, simple travelling clothes over
  old-fashioned mail too fine for him, a round shield and a plain mace.
- **Wink:** he was brought up by three of the city's dead: a warrior's bones, a priestess, and a
  ghost who taught him his letters. He talks about them the way other people talk about their
  parents.
- **Our own tie-in (⚑ proposal):** the ruin he grew up in is Prior stonework, so he can read a few
  words of the teal runes that nobody living can (Story Bible §1).
- **In the game:** a rare applicant (needs the "named applicant" rule, §5). A trait for him: the
  demon crypt contracts (landmark) frighten him less than anyone, and he says a prayer for whatever
  is down there.
  - *"My father was a skeleton. He was a very good father."*
  - *"They told me to go and live. So here I am. Is there work?"*
- **Never:** names (his, his three guardians', the god's, the dead city's), his guardians' looks
  copied, his named weapon.

---

## 4. Other nods (not characters)

- **Studio Ghibli: Onibi**, the hearth's fire spirit born from a falling star, is already a nod
  (it's on the Strength and Star cards). Keep its face our own design.
- **Discworld** (named in decision 038):
  - On the XIII Death card's Codex page, Death speaks in Mate SC capitals (the font is already in
    the game).
  - A rare artifact: a chest that walks on many small legs and follows whoever found it.
- **Dwarf Fortress:** a lore grave for a dwarf named Urist, the community's in-joke name.
- **Dragon Ball: the yearly tournament** (Story Bible §5, ⚑ IDEA 2026-11-30, Raphael: send your
  best adventurer to the tournament of the year). The tournament itself is ordinary fantasy; the
  one wink is among the entrants: an old man in an obvious false beard who fights exactly like the
  dojo master. Never: the tournament's name, names, energy blasts, spiky hair, an orange gi.

---

## 5. Making them

- **Concept sheets** go through the n8n v2 pipeline as turnaround jobs in `tools/n8n/asset_prompts.json`,
  with prompts in our words (rule 4). **Made 2026-11-29** (not picked yet), 2 variants each, in
  `eternal_guild_art/generated/character/`: `C_W1_varr_ironhand`, `C_W2_ithra`, `C_W3_brannoc`.
  Brannoc's pot-shield reads. The first Varr read as wearing an ordinary gauntlet and the first Ithra
  came out grey-haired, so both were re-rolled the same day (2 more each): Varr now has a bare,
  bandaged right arm against an iron left arm, and Ithra has chestnut hair. Watch Varr's sword: the
  squared cleaver blade plus the iron arm is two winks at the same source; give his model a plain
  pointed sword.
- **Bodies** follow the realistic cast route (Story 25.31), as Epic 26 stories: 26.5 for the
  Wanderer treatment, 26.6 for rival guild members, 26.7 for the disturbance cast.
- **Wanderers need Story 10.6 built first.** Rare applicants need a small "named applicant" rule in
  the hire pool. Disturbance variants and patrons fit today's data files.

---

## 6. Open questions for Raphael

1. **Which first?** A suggestion: Story 10.6 with three Wanderers. Varr Ironhand, Ithra and Brannoc
   fit the game's themes best (cost, the loop, the tavern).
2. **Names and lines:** all placeholders. Rewrite freely.
3. **One wink each:** is that the right strength, or do you want some louder?
4. **Den Fa and the Builder:** a twist, or two different people?
5. **Anything to cut?** Fairy Tail and KonoSuba are the lightest in tone. Do they fit the hall?
