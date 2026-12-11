# Spiritveil — Handoff for the Godot 4 rebuild

Attach this whole zip in the new chat (with network access on) and say: **"Continue the Spiritveil Godot rebuild from docs/HANDOFF.md."**

## Decisions already made
- **Engine:** Godot 4 (Forward+ renderer). Target: Windows and web exports.
- **Look:** Dynasty Warriors / modern anime action-RPG. Use real textured, rigged characters (Meshy), with no primitive "Roblox" figures anywhere in the final game.
- **Meshy budget:** main heroes first. 333 of 383 credits are spent and 50 remain.
- **Network needed in the new chat:** github.com, godotengine.org, download.blender.org, assets.meshy.ai.

## What exists in this zip
The browser prototype (`index.html`, `src/`, `css/`) proves the gameplay systems. Port the logic; don't port its graphics.
- `docs/DESIGN_SPEC.md`: full design (novel analysis, factions, roster, bosses, 12-mission campaign, systems).
- `data/*.js` (pure data; port to Godot `.tres`/JSON):
  - characters, movesets (DW normal strings + C1–C6), enemies/officers, bosses (multi-phase pattern data), voices (14+ voice profiles + mood modifiers)
  - biomes, and mission 1 fully scripted (trigger → action vocabulary documented at the top of `data/missions.js`)
- `src/game/*`: combat (hit arcs, guard, launch/juggle, hitstop, projectiles, telegraphed zones), crowd AI with attack tokens, officers, bases and keepers, frontline marching, boss pattern runner, objective script runner, HUD/minimap logic. **Port this logic to GDScript.**
- `assets/art/`: the novel's ledger illustrations, used for portraits, story frames, covers and the map.
- Verified working in a headless browser: Mission 1 plays start to finish (bell, escort, base capture, boss).

## Meshy assets (download with `download_model`, format glb)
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

## Godot build plan (next chat)
1. Download Godot 4.x (Linux headless and the export templates) and Blender 4.x (for GLB cleanup, weapon props, retargeting clips into one AnimationLibrary per character).
2. Pull every GLB above into `res://assets/characters/<id>/`, then merge the clips into an `AnimationLibrary` (Blender script or Godot import script).
3. Rendering, the Dynasty Warriors look:
   - Forward+ renderer, directional light with cascaded shadows, SDFGI/SSAO, glow/bloom, volumetric fog, ACES tonemap
   - Toon-ramp or rim shader option for the anime look
   - Terrain3D or heightmap with splat textures, and MultiMesh grass/props
4. Crowds: `MultiMeshInstance3D` with vertex-animation textures (VAT) baked from the footman clips, giving 300–600 soldiers at 60 fps. Real skinned meshes are reserved for heroes, officers and bosses.
5. Port the systems from `src/game` (combat, AI tokens, bases, boss runner, mission scripts), the HUD (Control nodes + minimap SubViewport), save/load (ConfigFile/JSON), and the collector and roguelite (M3).
6. Cutscenes and voice (M4): AnimationPlayer and Camera3D sequences, and anime story frames using the novel art. Voice uses Godot's built-in `DisplayServer.tts_speak` with per-character voice and pitch/rate from `data/voices.js`, plus an optional ElevenLabs/Piper batch pipeline.
7. Remaining Meshy roster (needs a top-up of about 48 credits per character): Pip, Edda, Milt, Maura, Tess, Zephyrion, Nymra, Valerius, Vornen and troop variants. Bosses Vilebloom, Aureon and Archive Anchor are better as bespoke Meshy meshy-7.1 hero assets.
