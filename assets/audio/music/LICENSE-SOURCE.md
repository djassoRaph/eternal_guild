# Music: source and licence

## `bard_tavern_last_song.ogg` — the Bard's song in the hall

- **Source:** generated with **Suno** (AI music), "The Tavern's Last Song", instrumental, created 2026-12-09 21:23 UTC,
  Suno song id `5313959d-7300-452a-9065-c72ab38a2fa7`. Prompt: a lone bard fingerpicking a medieval lute in a quiet
  tavern, slow and wistful, D Dorian, a faint drone, no drums (written in this project, 2026-12-09).
- **Licence: treated as Suno's free plan, non-commercial, until Raphael confirms the plan it was made on** (the WAV
  download was a paid feature for him). Fine for building and testing. **Before a public demo, the Kickstarter
  or any release:** make it again (or a new song) under a paid Suno plan and record that here, or replace it. Check
  Suno's current terms; songs made on the free plan don't gain commercial rights by subscribing later.
- **AI-generated audio:** declare it in Steam's content survey.
- **What was changed here** (the download was an MP3): tags and cover image removed; peaks brought to -1 dBFS; a 5 ms
  fade-in, the natural ending faded over its last 0.3 s, then 3 s of silence (he finishes, rests, plays again); Ogg
  Vorbis q5, 48 kHz stereo; looped by its import (`loop=true`).
- **Where it plays:** `data/narrative/bard.json` › `bard.music_path` (empty: the code-made placeholder phrase,
  `scripts/audio/placeholder_lute.gd`), on the Music bus at `music_volume_db`.
