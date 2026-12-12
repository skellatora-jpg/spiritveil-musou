# Spiritveil: Godot 4 rebuild, handoff

Next session: open this repo and say **"Continue the Spiritveil Godot rebuild from docs/HANDOFF.md."**
The work lives on the `godot-rebuild` branch until it's merged.

## Where it's at (11 Dec 2026, second session)

Mission 1, *White Splinter*, plays start to finish in Godot 4.7 with real assets, from a title
screen and hero select. The test pilot wins it in under 3 minutes (about 250 KOs) with no script
errors, and all six heroes are playable.

New this session:
- **Crowds:** troops are drawn from baked vertex animation (`tools/bake_vat.py`, `scripts/battle/crowd.gd`), one draw call for all of them. Cap went from 170 to 450 and base garrisons are 2.5x bigger. Officers, heroes and bosses keep full skinned models.
- **Meshy weapons:** greatsword (Rovan), bow (Gwynir), spear (Elias), hammer (Brom) in `assets/weapons/`, cleaned up with `tools/prep_weapon.py` and given a two-tone metal and handle material. Rhyza's orb stays a built glow effect. Kaede keeps the scanned CC0 sabre.
- **Revenant Alpha** is a real textured, rigged Meshy wolf (`assets/characters/alpha/`) with walk, pounce, howl and death. Its run clip wouldn't download (Meshy kept erroring), so the walk stands in.
- **Every boss pattern is ported:** stillness and pollen fields (Kaede's Oath Cut breaks them), webs, pulls, sweeping beams, shockwave rings (dodge through them), ward shields with breakable anchor crystals, and echo clones.
- **Grass:** patchy meadow with a tall seed-grass layer, no grid rows.
- **Title screen, hero select and settings** (graphics, music volume, shake, damage numbers, spoken lines), saved to `user://settings.cfg`. Story mode locks Mission 1 to Kaede, Free Battle lets you pick anyone.
- **Performance:** wall and prop collision now uses a spatial grid. Unit physics went from about 70% of the frame to about 7%.
- **Music is free now:** ACE-Step 1.5 on your own PC (see Music).

- **Engine:** Godot 4.7 stable, Forward+. The project is in `godot/`. The browser prototype is still at the repo root as reference.
- **Characters:** all six Meshy heroes and the Haven footman are in, rigged, with every clip merged into one GLB each (`godot/assets/characters/<id>/<id>.glb`).
- **Look:** PBR splat terrain, cascaded shadows, SSAO, volumetric fog, glow, ACES. Anime outline and rim light on heroes, officers and bosses. GPU grass field that follows the camera. CC0 Poly Haven props, textures and the castle gate.
- **Gameplay ported:** DW normal strings and C1 to C6 charges, dodge, guard and guard break, launch and juggle, hitstop, crits, projectiles, telegraphed zones, Musou, Veil Arts, crowd AI with attack tokens, officers, base captains and capture, front-line marching, the boss pattern runner, the mission script runner, pickups, HUD, minimap and results screen.
- **Writing rule:** all player-facing text has to read like a person wrote it. No em dashes or en dashes. `tools/export_data.mjs` strips them and holds a rewrite table for lines that sounded machine-made. Add to that table rather than editing the JSON by hand.

## Running it

Open `godot/project.godot` in Godot 4.7 and press F5. You land on the title screen. In battle the
first click captures the mouse and Esc frees it. On the results screen, Enter plays again and Esc goes back to the title.

Controls: WASD to move, mouse or arrow keys to look, left click (J) attacks, right click (K) charges,
Space dodges, Shift guards, L for Musou, E for the Veil Art, Tab recentres the camera. Gamepad works too.

Command line test hooks (after `--`):

| Flag | What it does |
|---|---|
| `--mission=m1 --hero=rovan` | pick mission and hero |
| `--autoplay` | a test pilot plays the mission (kept alive so it reaches the end) |
| `--quit-after=400` | quit after N seconds and print a progress report every 10 s |
| `--photo=hero\|crowd\|wide\|boss --out=/tmp/x.jpg` | frame a shot, render, save, quit |
| `--boss-test=archiveAnchor` | drop that boss next to the pilot and log which patterns it uses |
| `--profile` | print how long each part of the frame takes, every 10 s |
| `--menu-shot=/tmp/x.jpg --menu-page=select` | screenshot the title or hero select |
| `--quality=low\|high\|ultra` | ultra turns on SDFGI and SSIL |
| `--debug-scatter` | print how many props were placed |

Any of the battle flags skips the menus. Headless logic test: `godot --headless --path godot -- --autoplay --quit-after=400`

## File map (godot/)

| Path | What |
|---|---|
| `scripts/autoload/game_data.gd` | loads `data/*.json`, input map, settings |
| `scripts/autoload/music_director.gd` | adaptive music: per-mission cues, crossfades, intensity layer |
| `scripts/world/world.gd` | terrain, splat, sky/fog/light, walls and gates, bases, setpieces, prop scatter, grass field |
| `scripts/battle/battle.gd` | the battlefield: spawning, player control, camera, bases, deaths, win/lose, test pilot |
| `scripts/battle/combat.gd` | moves, hit tests, damage, reactions, projectiles, zones |
| `scripts/battle/ai.gd` | soldiers, archers, officers, allied heroes, civilians |
| `scripts/battle/boss.gd` | boss phases and patterns |
| `scripts/battle/specials.gd` | Musou and Veil Arts |
| `scripts/battle/mission_script.gd` | trigger and action runner for `data/missions.json` |
| `scripts/battle/char_model.gd` | GLB wrapper: height, root motion strip, clip mapping, outline, tint, weapon socket |
| `scripts/battle/weapons.gd`, `fx.gd`, `sfx.gd`, `voice.gd` | props, effects, placeholder sounds, OS text-to-speech |
| `scripts/battle/crowd.gd`, `crowd_model.gd` | baked-animation crowd renderer and the per-soldier animation state |
| `scripts/battle/prop_model.gd` | non-character units (anchor crystals) |
| `scripts/ui/hud.gd` | HUD, minimap, dialogue, banners, results |
| `scripts/ui/title.gd` | title, hero select, settings |
| `shaders/` | terrain splat, grass field, outline, crowd (VAT), weapon two-tone |
| `assets/crowd/footman/` | baked footman animation textures (rebuild with `python tools/bake_vat.py godot/assets/characters/footman/footman.glb godot/assets/crowd/footman`) |
| `data/*.json` | exported from the prototype's `data/*.js` by `node tools/export_data.mjs` |
| `data/music_cues.json` | music prompts per mission and state |

## Assets and licences

- Characters: Meshy (user's account). Merged with `tools/merge_glb.py`.
- Environment: Poly Haven, CC0. Pulled with `python tools/polyhaven.py model|tex <outdir> 1k <names...>`.
  Skip the big conifer scans (`fir_tree_01`, `pine_tree_01`, `jacaranda_tree`): they're hundreds of MB.
- Portraits and story art: from the novels, in `godot/assets/art`.

## Music

The music system is built; the tracks still need generating, on your PC. The tool is **ACE-Step 1.5**:
free, open source (MIT licence, fine to use in a game you sell), and it runs locally on a GPU with
under 4 GB of VRAM. It also works on CPU, just slowly.

1. Install Python 3.11 and `uv` (https://docs.astral.sh/uv/).
2. Somewhere outside this repo: `git clone https://github.com/ACE-Step/ACE-Step-1.5.git`, then `cd ACE-Step-1.5` and `uv sync`.
3. Start its server and leave it running: `uv run acestep-api` (the first run downloads the model).
4. From this repo: `python tools/make_music.py`. Use `--takes 3 m1_boss` to get several versions of one cue to choose from.
5. Optional, also free: `pip install demucs` first. Battle and boss cues then get split into a
   no-drums track plus a drum layer that fades in as the fight gets heavier.

Prompts, tempos and keys live in `godot/data/music_cues.json`, one set per mission plus shared
menu, story, victory and defeat cues. Each new mission needs `explore`, `battle` and `boss` entries.
The script was tested against a stand-in server built from ACE-Step's API docs, not the real one yet,
so if the first real run complains, the fix will be in `ace_step()` in the script.
`--elevenlabs` is still there as a paid option if that ever changes.

## Next steps, in order

1. **Generate the music** on your PC (above), then listen in game and tweak prompts.
2. ~~Party switching~~ Dropped on purpose. Friends fight as AI commanders instead (session 5).
3. **Missions 2 to 12:** only m1 is scripted. The design spec has the campaign outline. Each needs map data, a script, music cues and a boss model.
4. **Boss models** for Vilebloom, Aureon and the Archive Anchor (meshy-7.1 hero assets), once there are Meshy credits again. The other bosses use a spectral footman stand-in. Revenant hounds also still use the footman rig.
5. **More crowd types:** only the footman is baked. Bake archers with a bow and unarmed refugees as separate crowds (`bake_vat.py --weapon none`) so they stop carrying swords.
6. **Game shell, part two:** camp, save and load, the collector and roguelite layer (design spec M3).
7. Real SFX: drop files in `godot/assets/sfx/<name>.ogg` and they replace the synthesised ones automatically.
8. Voice: the OS text-to-speech works now. For real voices, Kokoro or Piper (both free) batch generated into `assets/voice/`.
9. Elias needs a painted portrait; the select screen shows his initials for now.

On Unreal: it's an option for specific things like high-end cinematics later, but moving the whole
game would throw away the working Godot build. Godot stays the main engine unless that changes.

## Prototype notes still worth knowing

The browser prototype (`index.html`, `src/`, `data/`) is the reference for anything not ported yet.
Two bugs from it were fixed in the port: delayed mission events never ran (so the victory never
triggered), and escort refugees were attacked across the whole map at once. Enemies now only go
for refugees when the player is close enough to defend them.

### Meshy task IDs (re-download with `download_model`, format glb)
Skeleton: Mixamo-compatible (Meshy default). Run and walk clips come with each rig (`download_model` with `animation: running|walking`).

| Character | Model task | Rigged task |
|---|---|---|
| Kaede Vale | 01a262ef-1f78-75a6-adf0-56a00f181b48 | 01a262f0-a5a2-7517-a3af-b172e589c9ae |
| Rovan Direfang | 01a262ef-5afe-70e2-ad61-265179ea08ef | 01a262f0-c4c3-7702-a1c5-e570affb5e57 |
| Gwynir Sablehorn | 01a262ef-6234-7205-85d9-f5be17747ea5 | 01a262f0-e3bd-754a-a8e7-ae29e46d7ef4 |
| Rhyza Emberveil | 01a262ef-6ab6-7527-8c97-90546512b111 | 01a262f0-e710-74d0-99ff-0f7bd420a67d |
| Elias Mercer | 01a262ef-7210-74dc-a221-46d23e2f2b4c | 01a262f0-eac5-718c-9a43-9fee3789119b |
| Brom Gravenchant | 01a262ef-8f70-7156-b66e-cf86d9344218 | 01a262f0-efea-705c-8b59-bbc852ee9eec |
| Haven Footman (crowd troop) | 01a262ef-78e8-72e4-a51d-9835c6f18b25 | 01a262f0-ed4a-77e3-bfcd-3ebae49c0d6a |

Animation clips (task ids; each is one action):
- **Kaede:** idle 01a262f1-2381-7357-a3c7-0412ed91a4c5 · triple combo 01a262f1-2547-7303-bc4e-460da8479812 · blade spin 01a262f1-27a5-71df-88ad-7ab1ea43178d · musou (Sword Judgment) 01a262f1-2a17-74ea-99ed-c774e93248df · roll dodge 01a262f1-2bc2-7719-89e4-a30f0199a665 · hit 01a262f1-2d42-7267-a876-426097bd67d7
- **Rovan:** idle 01a262f1-5689-7384-af42-1017fb41c3e5 · combo 01a262f1-58d2-74da-a532-e2700e657dec · reaping swing 01a262f1-5a6c-70c2-88d3-e6b7c3acba45 · ground slam 01a262f1-5bf4-72b4-9c3e-a9e80d22515c · dodge 01a262f1-5db7-777f-9454-e30baa294159 · hit 01a262f1-5f66-724f-bf41-06c7e3b9d14d
- **Gwynir:** idle 01a262f1-cceb-77e2-842f-a4869db65579 · bow side shot 01a262f1-cecc-7186-bdb4-e1ce7bd4d803 · charged cast 01a262f1-d088-73cb-871f-740ab2242973 · cast 01a262f1-d238-74b5-9f17-2456a86d50a8 · dodge 01a262f1-d3ee-77a6-bf03-0567aad21734 · hit 01a262f1-d5d1-7476-a7bf-7acc0e1cdb01
- **Rhyza:** idle 01a262f1-d76d-71e8-8264-d55dc86580b4 · cast 01a262f1-d96a-72c0-b291-9b112a198b59 · charged cast 01a262f1-db48-749c-8cd3-c80499c68fd1 · ground slam 01a262f1-dcdc-7077-a473-6a814e423fe9 · dodge 01a262f1-de57-77e6-8fca-f697060bfa2f · hit 01a262f1-e02d-76b7-af52-56fa0e3f771c
- **Elias:** idle 01a262f1-e1f2-72cf-bd38-15f09def8928 · double combo 01a262f1-e3e7-7271-8a06-c3dc734ed6bc · spin 01a262f1-e578-7465-8520-97a79a082b9d · cast 01a262f1-e700-75d4-930d-33930d4ceff2 · dodge 01a262f1-e89c-7294-99f0-4053f5ff2a6e · hit 01a262f1-ea3f-7156-b849-292198e7e81a
- **Brom:** idle 01a262f1-ebc9-73d6-9571-1654a01200b5 · hammer swing 01a262f1-ee02-73ec-bf39-a61261f494d2 · combo 01a262f1-ef86-728b-ab8d-5fdc91a41b21 · ground slam 01a262f1-f108-7550-9796-4815f19b72f2 · dodge 01a262f1-f2a3-733e-ac35-107c632cffb2 · hit 01a262f1-f467-7591-84bf-62fb2a1032e0
- **Haven Footman:** idle 01a262f1-f5f7-7453-8ea9-bcaae57058c3 · attack 01a262f1-f7c6-7407-8cd7-b726078a624f · hit 01a262f1-f975-7453-8d87-5cf5a84e3035 · knockdown 01a262f1-fafb-76ec-8940-e9e64b53b4b9 · dead 01a262f1-fc53-7160-b191-aaa3553b0360

Weapons aren't part of the character meshes, by design; they attach to the right-hand bone.

| Prop / creature | Meshy task(s) |
|---|---|
| Greatsword | 01a2639d-edf2-7789-a425-9c696693ebdc |
| Bow | 01a2639d-f978-7723-8446-53af14142e7f |
| Spear | 01a2639e-0425-74fa-925c-95a4b213c34a |
| War hammer | 01a2639e-0dbe-71e2-8b14-e7a7125000f3 |
| Revenant Alpha wolf | model 01a2639e-1830-7335-bd27-2cd1b48af6e7 · textured 01a263a4-a8e2-7018-a08c-cae7de0eec8d · rigged (quadruped) 01a263a7-873e-751b-b50c-d3bc0e5d969a · pounce 01a263a7-cf08-72d0-a005-2f40d532db40 · howl 01a263a7-d15a-71d3-9c8f-3a5bd9dae2cf · death 01a263a7-d408-7314-a001-6e49b9da538f |

Meshy credits left: 1.


## Session 3: full campaign and Windows installer

- Missions 2 to 12 are written in `tools/make_campaign.py`, which outputs `godot/data/campaign.json`. GameData adds them after m1. Edit the Python and re-run it. Don't hand-edit the JSON.
- Every mission wins under `--autoplay`. Run with `--fixed-fps 60` and it plays several times faster than real time, e.g. `godot --headless --fixed-fps 60 --path godot -- --autoplay --mission=m5 --quit-after=700`.
- The title screen has Campaign (unlocks in order) and Free Battle (any mission you've unlocked or cleared). Progress is saved to `user://save.cfg`. Settings has "Unlock all missions" for testing.
- If a mission lists a required hero, story mode locks you to them. Free Battle lets you pick anyone.
- When a boss dies, any objective aimed at `boss:<id>` completes on its own. An objective target can also be a list such as `['base:a', 'base:b']`.
- Autopilot now goes after ward-bearers and crystals, and defends a hold point instead of standing still on it.
- The new music cues (common_explore/battle/boss plus a few special tracks) are in `music_cues.json`. Generate them with `tools/make_music.py` (ACE-Step) on a PC that has a GPU.
- Windows build steps: in `godot/`, run `godot --headless --export-release "Windows" ../build/windows/Spiritveil.exe`. Then in `installer/`, run `makensis -DVERSION=x -DSRC=../build/windows spiritveil.nsi`. The build is over GitHub's 100 MB file limit, so `build/` stays out of git. This session can't create GitHub Releases. To publish them, the owner has to set up a release workflow themselves.
- Still to do: party switching, more crowd types (archers, refugees), boss models for the rest, an Elias portrait, and the roguelite collector layer.

## Session 4: the story pass (12 Dec 2026)

- **33 missions.** 21 new ones from the novels sit between the old 12. Order, numbering and unlocks come from `ORDER`
  in `tools/campaign_more.py`; the loader in `game_data.gd` applies it, so mission 1 (still in `missions.json`) joins in.
  The campaign page groups missions by volume. See `docs/STORY_MAP.md` for which chapters each covers and the
  continuity choices made where the drafts disagree.
- **Cutscenes.** `tools/make_story.py` writes `data/story.json`. `<id>_in` and `<id>_out` are found by name. The
  prologue is glued onto `m1_in`. Mid-battle scenes run from a mission action `{"scene": name}`.
- **Acting.** `assets/anim/<char>.json/.bin` hold 55 clips retargeted from the CC0 Universal Animation Library
  (`tools/retarget_ual.py`). Use `{"anim": [tag, clip]}` and `{"walk": [tag, x, z, style]}` in scenes.
- **New mission knobs.** Officer and boss spawns take `name` and `title` to reuse a stat block under another name.
  Bases take `keeperHp` (multiplier on the base captain's health) for places you have to defend.
- **Tests.** Every mission wins on autoplay: `godot --headless --fixed-fps 60 --path . -- --autoplay --mission=<id>
  --hero=<required hero> --quit-after=900`. `/tmp/runm.sh` in the working box did this in a loop.
- **Photo modes.** `--photo=portrait` frames the hero's face (used for the Elias portrait).

Still to do: Meshy models for the bosses that borrow hero rigs (the user is doing these), real music tracks from
ACE-Step (`tools/make_music.py` on the user's PC, then drop the mp3s into `assets/music`), and a visual pass on the
cutscenes on a real GPU.

## Session 5: commanders, the three-button moveset, hero effects (12 Dec 2026)

- **No hero swapping.** The Q swap is gone. `_spawn_commanders()` in `battle.gd` puts two friends on the field with a
  squad each, picked from `COMPANIONS` for the chosen hero and gated by `JOINS` (the mission number each one joins the
  story at). The first goes for the objective, the second stays with you. They go down for 12 seconds instead of dying.
  Missions marked `solo` skip this. A mission script calling `ally('allyX')` for someone already present just re-posts them.
- **Enemy commanders.** Two named officers (`COMMANDER_NAMES`) sit on the enemy bases furthest from the start, each
  with a squad and a back-banner. They carry no `officer_id`, so they never trip mission signals; beating one fires
  `commanderDefeated` and staggers their troops.
- **Controls.** Tap left click: lights (`moves.normal`). Hold left click: the finisher for that step (`moves.charge`,
  indexed by how many lights came first). Right click: heavies (`moves.heavy`, three hits, built in
  `GameData._build_heavy` from the hero's lights). Lights play the recorded combo pieces in order so they link;
  finishers use the special and musou pieces; heavies use retargeted library clips per hero (`HEAVY_CLIPS`).
- **Hero effects.** `FX.themed_swing` and `FX.themed_hit` throw shaped particles by the hero's `element`
  (petals, flames and embers, ice shards, claw marks, forge sparks, gold motes and so on). Shapes are drawn in code.
- **Also.** Esc now pauses properly and shows the controls. Enter after a story win goes to the next chapter.
  Allied troops wear rose so they can't be mistaken for Haven. KO counter and toasts no longer run off the screen.

## Session 6: the soundtrack (12 Dec 2026)

- 22 tracks made with Suno (v6) are in `godot/assets/music/<theme>_<cue>.mp3`, levelled to -16 LUFS with
  `tools/master_music.py`-style ffmpeg passes. `data/soundtrack.json` names them.
- Missions carry a `music` theme (`MUSIC` table at the end of `tools/campaign_more.py`). A missing cue falls back to
  `common_*`; `ALIAS` in `music_director.gd` lets cues share a recording.
- Scenes start on the story track and hand over to the field theme when the camera drops to the ground. Music ducks
  under dialogue. The field theme resumes where it left off, and only returns after nine seconds of calm.
- The final outro switches to the main theme and rolls credits (`credits` cutscene command).
- Title screen: drifting art slideshow, "Now playing" line, Music Room page.
- The old ACE-Step cue list (`data/music_cues.json`, `tools/make_music.py`) is no longer what the game uses.

## Session 7: weapon move sets, set pieces, painted panels, recorded voices (12 Dec 2026)

- **Light strings per weapon.** `LIGHT_CLIPS` in `battle.gd` gives each hero their own light combo: Kaede keeps the
  recorded sabre combo, Rovan chops with the greatsword, Gwynir draws and looses, Rhyza throws from the hand, Brom
  leads with the hammer, Elias works the spear. Entries are `c:<library clip>` or `s:<source>:<slice>`. The extra
  library clips (`chop`, `shoot`, `sword_dash`, `shield_dash`) come from `tools/retarget_ual.py`.
- **Set pieces.** `scripts/battle/setpieces.gd` holds mission mechanics, driven from mission script actions:
  `gauge` (a bar on the HUD that fills or drains, with an optional ring on the ground to stand in), `gaugeRate`,
  `gaugeAdd`, `gaugeOff`, `noise`, `choirboy`, `layToRest`, `stunFaction`, and `stilled` on a troop spawn.
  Signals: `gauge:<id>:full`, `gauge:<id>:empty`, `woken:<tag>:<n>`, `censer:eaten`. Objective progress: `woken:<tag>:<n>`.
  - v1bell: hold the tower ring to ring the bell. It lays the revenants to rest and staggers Haven.
  - v1roots: engine pressure climbs until the vents are taken, then again while Vilebloom is up. The vent ring bleeds it.
  - v1lantern: Valerius is warded by his censer (`censer=True` on the boss). Choirboy follows the player and eats it.
  - v3forget: 18 stilled citizens. Combat noise beside them or a captured bell-tower wakes them, then they walk to the boats.
- **Painted panels.** 18 story panels (`godot/assets/art/p_*.jpg`) made with Suno's image model and placed by `bg`
  commands in `tools/make_story.py`. Elias has a painted portrait.
- **Voices.** `tools/make_voice.py` reads every spoken line out of the data files and records it with Kokoro
  (local, free) into `godot/assets/voice/<hash>.mp3`. The cast table is at the top of the script. `Voice.speak`
  plays the recording if there is one and falls back to the system voice. Re-run the script after changing dialogue;
  it only records what is missing. Narration is voiced too, and scene text waits for the line to finish.
- **Face portraits.** `godot/assets/art/face_<id>.jpg` are small painted head-and-shoulders portraits. `GameData`
  sets `characters[id].face` to one if it exists, otherwise to the old `portrait`. The HUD, battle barks and
  dialogue boxes read `face`; the menus still use the full `portrait` art.

## Session 8: menu restyle and fixes (12 Dec 2026)

- **Look.** `scripts/ui/ui_kit.gd` (`UIKit`) holds the menu style: Cinzel for headings and buttons, Cinzel Decorative
  for the logo, Alegreya Sans for reading text (all OFL, in `assets/fonts`), a gold, rose and plum palette, a Theme
  (pointed plaque buttons, diamond sliders and toggles) and helpers for headers, section rules, framed panels and cards.
  The art in `assets/ui` is drawn by `tools/make_ui.py` (needs cairocffi); re-run it to change frames or icons.
- **Title screen.** Slanted band with gold edges, crest, logo, and the menu stepping down the band's edge with diamond
  icons. The lit entry gets a rose bar and a one-line description along the bottom. Petals drift over every page. The
  slideshow now uses the 16:9 painted panels and stays bright on the title; inner pages dim it.
- **Other pages.** Campaign, hero select, Camp, Veilstorm Run, Settings and Music Room are built with `_page()` in
  `title.gd` and the UIKit frames. The pause menu, result screen, battle banners, bark box and dialogue box use the
  same fonts and frames. Alegreya Sans is the project default font (`gui/theme/custom_font`).
- **Fixes.** Camera lifts clear of banks and cliffs. Escorted civilians can't be hurt once they reach their goal
  (`Battle.civ_safe`). Choirboy has a rounded model. Commander back-banners are crested pennants.
  New photo modes: `--photo=croc`, `--photo=stilled`. `--menu-page=settings` added for menu shots.

## Session 9: models from Meshy's site (12 Dec 2026)

The user generates models with Meshy's own agent (the connector can't spend agent credits) and uploads the GLBs.

- **Rigged humanoids** (`tools/adopt_rig.py <new.glb> godot/assets/characters/footman/footman.glb godot/assets/characters/<id>/<id>.glb`):
  converts the centimetre armature to metres, renames Running/Walking to run_loop/walk_loop, copies attack, dead, hit,
  idle and knockdown from the footman (same Mixamo bone names), shrinks textures to 1024. Then
  `tools/retarget_ual.py` for the library clips.
  - Troops: also bake crowds with `tools/bake_vat.py` (plain and `--weapon bow`) and add the faction to `OWN_BODY`
    in `battle.gd`. Done for haven (`havenfoot`), veil (`revenant`), rot (`bloomwight`). The baker now merges split
    vertices; a crowd mesh must stay under 16,300 vertices.
  - Named allies (maura, pip, tess, nymra): `spawn_officer` uses `assets/characters/<charRef>/<charRef>.glb` if it
    exists. They keep officer moves.
  - Bosses: `BOSS_MODELS` maps nymra, zephyrion and aureon to their own models.
- **Rigged quadruped** (Choirboy): `adopt_rig.py <in> - <out>` to tidy only; `PropModel.rigged()` plays its own
  walk and run.
- **Unrigged sculpts** (Vilebloom, Orphion): `tools/shrink_glb.py` cuts millions of triangles down and shrinks
  textures. `PropModel.statue()` animates Vilebloom in a vertex shader (limbs sway, strike forward on attacks);
  `PropModel.jelly()` does squash, stretch and hopping for the Slime King.
- Meshy materials arrive fully metallic and go black in our lighting: `PropModel._matte()` fixes that on load.
- Photo modes for checking: `--photo=who --who=<name start> [--boss=<id>]`, `--photo=crowd --troop=<id> --faction=<f>`.
