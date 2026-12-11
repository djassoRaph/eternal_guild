# Placeholder audio: source and licence

Every `placeholder_*.wav` in this folder is **generated in code by this project** (Story 24.1, 2026-12-09):
`tools/audio/gen_placeholder_audio.py` builds each one from its recipe and its own fixed seed (Python 3.11 + numpy).
Nothing here was downloaded, recorded or sampled. They are project-owned, like the code that makes them.

- Rebuild: `python tools/audio/gen_placeholder_audio.py` (from the repo root); `--check` compares a rebuild with these files.
- The list (key, file, recipe, seed) is the generator's `TABLE`; `data/sound_manifest.json` names the file each key plays.
- They are placeholders. Real audio replaces one by dropping the new file in and editing its key's `path` in
  `data/sound_manifest.json` (and its `source`, `licence`, `placeholder: false`), never by editing the generator.
