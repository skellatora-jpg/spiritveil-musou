# Spiritveil: Godot 4 rebuild, handoff

Next session: open this repo and say **"Continue the Spiritveil Godot rebuild from docs/HANDOFF.md."**
The work lives on the `godot-rebuild` branch until it's merged.

## Where it's at (11 Dec 2026)

Mission 1, *White Splinter*, plays start to finish in Godot 4.7 with real assets. The test
pilot wins it in about 2.5 minutes (120 to 165 KOs, 0 refugees lost) with no script errors.

- **Engine:** Godot 4.7 stable, Forward+. The project is in `godot/`. The browser prototype is still at the repo root as reference.
- **Characters:** all six Meshy heroes and the Haven footman are in, rigged, with every clip merged into one GLB each (`godot/assets/characters/<id>/<id>.glb`).
- **Look:** PBR splat terrain, cascaded shadows, SSAO, volumetric fog, glow, ACES. Anime outline and rim light on heroes, officers and bosses. GPU grass field that follows the camera. CC0 Poly Haven props, textures and the castle gate.
- **Gameplay ported:** DW normal strings and C1 to C6 charges, dodge, guard and guard break, launch and juggle, hitstop, crits, projectiles, telegraphed zones, Musou, Veil Arts, crowd AI with attack tokens, officers, base captains and capture, front-line marching, the boss pattern runner, the mission script runner, pickups, HUD, minimap and results screen.
- **Writing rule:** all player-facing text has to read like a person wrote it. No em dashes or en dashes. `tools/export_data.mjs` strips them and holds a rewrite table for lines that sounded machine-made. Add to that table rather than editing the JSON by hand.

## Running it

Open `godot/project.godot` in Godot 4.7 and press F5. First click captures the mouse, Esc frees it.

Controls: WASD to move, mouse or arrow keys to look, left click (J) attacks, right click (K) charges,
Space dodges, Shift guards, L for Musou, E for the Veil Art, Tab recentres the camera. Gamepad works too.

Command line test hooks (after `--`):

| Flag | What it does |
|---|---|
| `--mission=m1 --hero=rovan` | pick mission and hero |
| `--autoplay` | a test pilot plays the mission (kept alive so it reaches the end) |
| `--quit-after=400` | quit after N seconds and print a progress report every 10 s |
| `--photo=hero\|crowd\|wide --out=/tmp/x.jpg` | frame a shot, render, save, quit |
| `--quality=low\|high\|ultra` | ultra turns on SDFGI and SSIL |
| `--debug-scatter` | print how many props were placed |

Headless logic test: `godot --headless --path godot -- --autoplay --quit-after=400`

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
| `scripts/ui/hud.gd` | HUD, minimap, dialogue, banners, results |
| `shaders/` | terrain splat, grass field, outline |
| `data/*.json` | exported from the prototype's `data/*.js` by `node tools/export_data.mjs` |
| `data/music_cues.json` | music prompts per mission and state |

## Assets and licences

- Characters: Meshy (user's account). Merged with `tools/merge_glb.py`.
- Environment: Poly Haven, CC0. Pulled with `python tools/polyhaven.py model|tex <outdir> 1k <names...>`.
  Skip the big conifer scans (`fir_tree_01`, `pine_tree_01`, `jacaranda_tree`): they're hundreds of MB.
- Portraits and story art: from the novels, in `godot/assets/art`.

## Music

The music system is built; the tracks aren't generated yet. The plan is **ElevenLabs Music**
(trained on licensed music, cleared for commercial use on paid plans; check their Music Terms for your tier).

1. Get an ElevenLabs API key on a paid plan.
2. `export ELEVENLABS_API_KEY=...` then `python tools/make_music.py`
3. Optional and free: `pip install demucs` first. Battle and boss cues then get split into a
   no-drums track plus a drum layer that fades in as the fight gets heavier.

Prompts live in `godot/data/music_cues.json`, one set per mission plus shared menu, story,
victory and defeat cues. Each new mission needs `explore`, `battle` and `boss` entries.
If the API rejects a field, check their compose docs and adjust `compose()` in the script.

## Next steps, in order

1. **Generate the music** (above).
2. **Weapon props from Meshy** (50 credits left). Kaede uses a scanned CC0 sabre. Everyone else has built blade meshes. Needed: greatsword, bow, spear, hammer, orb focus. Then tune the hand offsets in `battle.gd` `_attach_hero_model`.
3. **Boss and beast models.** Revenant Alpha and Revenant Hound are quadrupeds in the novel. Right now the Alpha is a scaled spectral footman and hounds use the footman rig. Make a wolf with Meshy (quadruped rig plus quadruped animations), then Vilebloom, Aureon and the Archive Anchor as meshy-7.1 hero assets.
4. **Crowds:** bake the footman clips to vertex animation textures and draw troops with MultiMesh so the field can hold 300 to 600 soldiers. It's capped at 170 skinned troops for now, and distant troops already skip animation.
5. **Grass polish:** rows are visible up close. Add per-instance jitter on the CPU side or a hex grid, plus a second, sparser tall-grass layer.
6. **Game shell:** title, camp and roster screens, party switching (the prototype has it), save/load, the collector and roguelite layer (design spec M3).
7. **Missions 2 to 12:** only m1 is fully scripted in data. The design spec has the campaign outline.
8. Unported boss patterns (still, beam, pull, shield, echoes, web, ring) currently fall back to a slam.
9. Real SFX: drop files in `godot/assets/sfx/<name>.ogg` and they replace the synthesised ones automatically.
10. Voice: the OS text-to-speech works now. For real voices, ElevenLabs or Piper batch generation into `assets/voice/`.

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

Weapons aren't part of the meshes, by design. Make the sabre, greatsword, bow, spear, hammer and orb as separate props attached to the right-hand bone (`BoneAttachment3D`), from Meshy props (meshy-t2) or Blender.
