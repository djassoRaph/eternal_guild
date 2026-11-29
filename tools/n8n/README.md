# Asset image pipeline (n8n + Nano Banana)

This pipeline turns the prompts in `asset_prompts.json` into images: first **key art**, then **object concepts**,
then **front / side / top reference views**. Those images are the inputs for the Blender steps in
`documentation/design/08_ASSET_PROMPT_PACK.md` §6. It does **not** make 3D models.

It follows the same pattern as the sticker pipeline: a manual trigger, Code nodes, `$env` keys, and WSL paths.
Your sticker, Odoo, and Prodigi workflows are untouched and aren't used here.

## v2 (2026-11-28): Gemini and OpenAI, side by side

`eternal_guild_asset_images_v2.json` ("Eternal Guild Asset Images v2", n8n id `EgAssetImgsV2x01`) replaces v1 for new
work. It reads the same `asset_prompts.json` and the same `generated/status.json`, so nothing v1 made is regenerated.
v1 stays in n8n untouched as the fallback.

- **Two providers.** A job's `"models": ["gemini", "openai"]` makes its `variants` with each model, and the gallery
  labels every image with the model that made it. The aliases live in the Load Jobs CONFIG: `gemini` = Nano Banana 2.1
  (`gemini-nano-banana-2.1`), `gemini-pro` = Nano Banana Pro (`gemini-3-pro-image`), `openai` = `gpt-image-2.6-sunburst`.
  A job without a list keeps v1's `gemini-2.5-flash-image` (Google shuts it down on 2027-03-15).
- **Per-job options:** `image_size` (Gemini `1K`/`2K`/`4K`), `quality` (OpenAI `low`/`medium`/`high`, default
  `medium`), `openai_size` (e.g. `1536x1024`), `background: "transparent"` (OpenAI only), and `prompt_extra`
  (`{"gemini": "...", "openai": "..."}`, added to the prompt per provider).
- **No more timeouts.** A "One Image at a Time" loop gives each image its own Code task, so the 300 s limit no longer
  applies. `MAX_IMAGES_PER_RUN` (24) is now only a cost cap, and the gallery shows the estimated spend.
- **A missing key skips that provider.** The other one still runs, and the gallery says what was skipped. Billing and
  bad-key errors stop retrying at once, and identical errors are listed once.
- **OpenAI setup:** in WSL, add `export OPENAI_API_KEY=...` to `~/.bashrc` (next to `GEMINI_API_KEY`), then restart
  n8n. GPT Image models may first need API Organization Verification on platform.openai.com.
- **Picking:** copy (don't move) the image into `picked/` and rename it to `<job id>.png`. **A job with its pick is
  finished**: v2 makes no new images for it from any model (an OpenAI key added later, a changed reference, a moved
  original), so nothing already decided is paid for twice. Set `"repick": true` on the job to make more.
- **Testing without the editor:** with n8n stopped, `n8n execute --id=EgAssetImgsV2x01` runs the whole workflow from
  the command line, with the env lines from `~/.bashrc` exported first.

## One-time setup

1. Pull this branch on your PC, so that `tools/n8n/` exists inside your project folder.
2. In n8n, go to **Workflows → Import from File** and pick `tools/n8n/eternal_guild_asset_images.json`.
3. Open the **Load Jobs** node and check its CONFIG block (these are the only lines you should edit):
   - `PROJECT_DIR`: your repo as a WSL path. The default is `/mnt/f/GAME I AM MAKING/shiningsun`.
   - `ART_DIR`: the art folder, kept **outside** the Godot project. The default is
     `/mnt/f/GAME I AM MAKING/eternal_guild_art`, and it's created on the first run.
4. The workflow needs the same n8n environment as the sticker pipeline: `GEMINI_API_KEY`, `$env` access, and the
   `fs`, `path`, and `https` modules allowed in Code nodes. If the sticker pipeline runs, there's nothing new to set up.

## The loop: run → pick → run again

| Run | What it generates | What you do next |
|---|---|---|
| 1 | K1–K3 key art, 4 variants each (12 images) | Copy the best of each to `picked/K1_tavern_exterior.png`, `picked/K2_tavern_interior.png`, `picked/K3_world_map.png` |
| 2 | Batch-1 object concepts, 3 variants each (21 images), each styled from your picked key art | Copy the best of each to `picked/<id>.png` |
| 3 | Front / side / top views of each picked concept (22 images) | Nothing to copy. These views plus the picked concept go to Claude in Blender (§6.1). **Switched off since 2026-09-24:** the model mostly redrew the concept's angle, so Blender works from the picked concept alone |

- The **Report + Gallery** output shows the gallery path as a Windows path
  (`F:\...\generated\index.html`). Open it in your browser.
- The gallery shows the exact `picked/...` filename to copy each pick to. `.jpg` and `.webp` also work.
- Nothing else unlocks until the matching pick exists. The report lists what's waiting.

## Things to know

- **Re-running is safe.** Images that already exist are skipped (tracked in `generated/status.json`).
  Don't delete `status.json` unless you want to regenerate, and pay for, everything.
- **What triggers regeneration:**
  - Editing a prompt regenerates only that job.
  - Bumping `"rev"` on a job regenerates it without changing the prompt.
  - Re-picking an image regenerates everything built from it. The older images stay in the gallery, below the new ones.
- **Changing `MODEL` regenerates every job**, because the model is part of each job's identity. Only do it on purpose.
- **Cost cap:** at most `MAX_IMAGES_PER_RUN` (15) images per run (it was 30 until 2026-10-03, when a 30-image run hit n8n's 300 s Code-task timeout after 24 images; images saved before a timeout are kept in `status.json` and not re-made), and extra jobs wait for the next run. Check Google's
  current price per image before large runs.
- **A failed image doesn't stop the run.** It's listed in the report and retried on the next run.
  A missing API key, a broken `asset_prompts.json`, or a corrupt `status.json` stops the run with a clear error.
- **Batch 2:** set `"enabled": true` on a job in `asset_prompts.json`.
- **`generated/catalog.csv`** logs every image with its prompt and model. Keep it for Steam's AI-content disclosure.
- **The editor tab wins.** A run started from the n8n editor uses the tab's copy of the workflow, and saves
  it over whatever is stored. If the workflow was changed any other way (CLI import, another tab), reload
  the tab before clicking Execute. This overwrote a fix twice on 2026-09-24.
- **Code nodes set to "Run Once for Each Item"** must return `{ json: … }`, not `[{ json: … }]`. n8n checks
  this only after the whole batch, so the images get saved and then the run still fails.
- **Where n8n runs:** WSL "Ubuntu" at `http://localhost:5678`. `GEMINI_API_KEY` lives only in the running
  server's environment.
- **Prompts:** `asset_prompts.json` mirrors the prompt pack doc. If you change a prompt in one, change it in the other.

## Not included (on purpose, for v1)

- ~~**GPT-image as a second generator.**~~ Done in v2 (above).
- **Image-to-3D.** That's Route 2 in Blender, through the Blender MCP.
- **An automatic "does this match KayKit?" check by Claude.** Your eye is the check for now.
