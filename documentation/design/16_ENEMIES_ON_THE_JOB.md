# Eternal Guild — Enemies on the job

**Status: built 2026-12-02 as Story 6.11, in review.** Idea Q11 of `15_IDEAS.md`. Every line, weight and number is Claude's DRAFT and can be
changed. **The copy to edit is now `data/missions/enemies.json`**, the game reads it at launch; §3 below is what was shipped first.
The rules are in `scripts/game/enemy_rules.gd`.

Raphael, 2026-12-02: *"Herbs => Random DireWolf or Animal can attack while you gather healing herbs."* Then: *"it can be from an animal doesn't
have to be a wolf. We can figure something out a file json that has random type of ... enemies that could do something."*

**Why:** today a failed job says "Roll: 88 vs 83% chance" and "returned injured". The player learns a number. With this they learn what
happened to a person, which is the point of plan 13 (attachment).

---

## 1. The rule

1. **One roll, as now.** The World Map's scroll shows a chance and the morning rolls it. Nothing is added to it, so the number the player saw
   stays true.
2. **The job failed:** one enemy is drawn from the file, among those of that job. It says what happened, and it **does** one of four things. Its
   line takes the place of the class's line on the morning report (the two would contradict each other).
3. **The job went well:** one time in four an enemy came anyway and was dealt with. One line, nothing else, unless it leaves a **prize** (a pelt).
   Not when a Reckless person came back hurt anyway: the line would lie.
4. **No enemy for that job** (or no file): exactly today's result.

Solo jobs only at first. A party's failure stays as it is.

## 2. The four things an enemy can do

| `does` | What happens on a failure | Today's game has it? |
|---|---|---|
| `fight` | Today's result: may die (`calculate_death_chance`), else wounded 2 to 5 days | yes, always this |
| `hurt` | Wounded 2 to 5 days, never dies | the wound, yes |
| `sick` | Not wounded; needs 2 days' rest | rest, yes |
| `rob` | Unhurt, comes home with nothing, rests 1 day | no |

A failure never pays, whatever the enemy does. A fifth thing can be added later by name; an unknown name is treated as `fight`, with one warning.

## 3. The file (draft)

`data/missions/enemies.json`. An enemy belongs to jobs by their id. `weight` is how often it comes compared with the others of that job.
`{name}` is the adventurer. A line is only used for what really happened.

```json
{
  "seen_when_it_goes_well": 0.25,
  "sick_days": 2,
  "enemies": [
    { "id": "boar", "name": "Wild boar", "jobs": { "herb_collection": 3 }, "does": "hurt", "prize": [1, 2],
      "lines": {
        "failed": "A boar came out of the ferns. {name} never saw it.",
        "well": "A boar charged. {name} stepped aside, once, and it did not come back." } },

    { "id": "magpies", "name": "Magpies", "jobs": { "herb_collection": 2 }, "does": "rob",
      "lines": {
        "failed": "{name} filled the basket. The magpies emptied it.",
        "well": "The magpies took one spoon from {name} and left the herbs." } },

    { "id": "adder", "name": "Adder", "jobs": { "herb_collection": 2 }, "does": "sick",
      "lines": {
        "failed": "An adder, under the third leaf. {name} walked home with one boot off.",
        "well": "{name} saw the adder first." } },

    { "id": "dire_wolf", "name": "Dire wolf", "jobs": { "herb_collection": 2, "urgent_message": 1 }, "does": "fight", "prize": [1, 3],
      "lines": {
        "failed": "A dire wolf had the same path. {name} ran out of places to climb.",
        "died": "A dire wolf had the same path.",
        "well": "A dire wolf followed {name} until dusk, then thought better of it." } },

    { "id": "bear", "name": "Bear", "jobs": { "herb_collection": 1 }, "does": "fight", "prize": [2, 4],
      "lines": {
        "failed": "The glade was a bear's. It explained this to {name}.",
        "died": "The glade was a bear's.",
        "well": "{name} and a bear picked opposite ends of the same glade." } },

    { "id": "village_dogs", "name": "Village dogs", "jobs": { "urgent_message": 1 }, "does": "rob",
      "lines": {
        "failed": "Dogs. {name} is fine. The letter is not.",
        "well": "{name} paid the dogs in bread." } },

    { "id": "highwayman", "name": "Highwayman", "jobs": { "urgent_message": 3 }, "does": "fight",
      "lines": {
        "failed": "Someone on the road wanted the letter more than {name} did.",
        "died": "Someone on the road wanted the letter.",
        "well": "A man on the road asked for the letter. {name} asked for his name. He left." } },

    { "id": "slime", "name": "Slime", "jobs": { "slime_extermination": 1 }, "does": "fight",
      "lines": {
        "failed": "There were more of them under the water.",
        "died": "There were more of them under the water.",
        "well": "{name} is still washing." } },

    { "id": "goblins", "name": "Goblins", "jobs": { "goblin_patrol": 1 }, "does": "fight",
      "lines": {
        "failed": "They had posted a lookout. {name} had not.",
        "died": "They had posted a lookout.",
        "well": "One goblin got away. It will tell the others about {name}." } }
  ]
}
```

## 4. What it does to the odds

On top of 6.10's draft order, demo profile, a beginner (simulated, 200,000 applicants). The success chances don't move.

| Job | Success | Dies, 6.10 alone | Dies, with this file | What a failure is, with this file |
|---|---|---|---|---|
| Herbs | 83% | 12% | **4%** | hurt 30%, robbed 20%, sick 20%, a fight 30% |
| Slimes | 75% | 17% | 17% | a fight |
| Message | 62% | 26% | **21%** | a fight 80%, robbed 20% |
| Goblins | 51% | 39% | 39% | a fight |
| Average | 68% | 23.7% | **20.2%** | |

Measured after the build, 2,000 results a job through the real resolver: deaths 3.3 / 16.6 / 21.8 / 40.9%, average 20.6%.

So fewer people die in the demo (24.5% a job before, 20.2% with both). K-8 wanted deaths likelier in the demo: if that feels too soft in Phase F,
the weights are the knob, one number each.

## 5. How it was built (Story 6.11)

- `data/missions/enemies.json`, loaded like `disturbances.json` (a missing or broken file: no enemies, one warning).
- A small pure file `scripts/game/enemy_rules.gd`: check the file, draw one for a job (weights, a roll passed in), pick the line.
- `GameManager._resolve_solo_mission` and `complete_mission`: the draw after the success roll; `does` decides the consequence. `fight` calls
  today's `handle_party_failure_consequences` untouched.
- The report gains `enemy` and `enemy_line`; `morning_briefing.gd` shows the line under the roll, where the class's line was. The guild log's line too.
- Plan 13's memories (Story 28.2) can keep it: `{kind: "enemy", with: "bear"}`. Then the hall can remember the bear. Not needed to build this.
- Tests, and a look at the Reveal with a long line.

Not in it: enemies on the map, pictures of them, fights you watch, the player's own gathering.

## 6. Open

1. Is the list right? Which animals stay, go, or come in?
2. The tone of the lines (they're drafts: dry and short, as the Reveal is).
3. Do Tier 2 and 3 jobs get enemies in the full game? The file allows it; nothing is written for them.
