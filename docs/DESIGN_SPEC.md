# SPIRITVEIL: MUSOU OF THE OPEN SKY
## Master Design & Technical Spec — v1.0

Source: *Spiritveil* Vol. I "Petals at the Broken Gate", Vol. II "Crown of the Mirror Tide", Vol. III "The Last Open Sky" by Stephen M Marsh (54 chapters, ~514k words).

---

## 1. Novel analysis

### 1.1 Core theme to carry into play
The world of **Nareth** is divided by the **Spiritveil**, the membrane between the living and the dead. The **Radiant Synod** of **Haven**, steered by the angel **Aureon, the Unblinking Saint**, "heals" people by harvesting their memories into the **Luminous Archive**. That process ends in the **Great Stillness**, a peace that takes away the right to refuse it. The heroes fight for the *right to be noisy*: memory, grief, choice, mess.

**Design pillar from the theme: friction is power.** Haven enemies try to *Still* you (slows, silence, debuffs that erase combo meter). Your resources grow from noise: combos, KOs, choices, debts.

### 1.2 Factions
| Faction | Role in game | Visual palette |
|---|---|---|
| **Free Roads Compact** (heroes, refugees, Mothknife Company) | Player / allies | Blossom pink, ember orange, frost blue |
| **Radiant Synod / Haven** (Sun-knights, Purgation Infantry, Seraphim Knights, Vigilant Deacons, Archive Wardens) | Main enemy | White, gold, sun-glass |
| **Verdant Rot** (Vilebloom, bloom-wights, bloomspawn, thorn-vines) | Third-party enemy (attacks both sides) | Bruised purple, toxic green |
| **Web-Court of the Mire** (Queen Nymra) | Dangerous ally / trial boss | Violet, silver silk |
| **Slime Sea / Crown-reef** (Orphion IX) | Ally nation in Vol II–III | Indigo, teal, violet gel |
| **Direfen Highlands / Fanghold** (Rovan's clans, Vornen's faction) | Split: loyalists and traitors | Slate, black iron, spectral blue |
| **Karthan City-Leagues** (Brom) | Ally | Iron, brass, forge orange |
| **The Unmoored** (Zephyrion) | Wildcard boss / unlock | Iridescent white |

### 1.3 Characters, appearances and power sets
| Character | Appearance (from text and ledger art) | Power / weapon | Gameplay archetype |
|---|---|---|---|
| **Kaede Vale, the Bloomblade** | Dark hair in a severe braid, pink blossom ribbons in her hair, on her wrists and on the hilt, grey ward-guard cloak, dark leathers | Haven sabre etched with petals; **Petal Oath**, a vow that "cuts bindings" | Fast sabre combos; petal-storm Musou; **Oath Cut** removes enemy buffs and Stillness |
| **Rovan Direfang** | Very tall, black iron armour etched with wolf patterns, scarred, dark wolf-like eyes | Greatsword **Hollow-Biter**; **Dire Pact** wolf-shadows | Slow, heavy greatsword with huge arcs; summons shadow-wolves |
| **Gwynir Sablehorn, the Winter Witness** | Pale, frost-tipped **antler crown**, white fur-trimmed blue coat, elf-like ears, frost-marked longbow; carries **Mossbit** (rune-eared rabbit) | **Truth-ice** freezes and preserves memory | Ranged bow and frost spear hybrid; freezes crowds; Mossbit steals loot (bonus drops) |
| **Rhyza Emberveil** | Wild red hair, amber eyes, wide witch hat, long borrowed coat with molten sigils | **Ember Debt**: she must name what she will burn | Fire caster; spends HP for a power surge (risk and reward) |
| **Brom Gravenchant** | Dwarf, thick black braided beard (copper wire), forge leathers, hammer | Engineer, treaty judge | Hammer quakes; deploys forge-turrets |
| **Tess Rooke** | Short-shorn red hair, patchwork reinforced leather | Mothknife captain, short sword and crossbow | Hybrid melee and volley |
| **Pip Puddlefoot** | Small goblin scout, oversized ears, bag of buttons | Button-luck | Agile trickster; button throws raise drop luck (unlock) |
| **Edda Nacre** | Salamander demolitionist | Breach charges | Bombs, zone control (unlock) |
| **Brother Milt** | Big monk with a soup pot | Stew, protection | Tank and healer (unlock) |
| **Maura Mournreed of the Third Lantern** | Old swamp witch in moss-coloured wool with a violet third lantern; **Choirboy** the marsh crocodile | Debt-ledger witch | Lantern hexes; summons Choirboy (unlock) |
| **Elias Mercer / Saint Elian of the Measured Hand** | Earth-born Seattle paramedic reborn as a Saint: short-cropped hair, white silks, sun-glass breastplate, silver spear and staff | Measured Hand: triage miracles | Boss in Vol I, then defects in Vol II and becomes playable: spear and heals |
| **Zephyrion** | White hair, iridescent coat, crooked smile | Unmoored: sells tomorrows | Wildcard boss (V2), then a collector unlock: time and wind |
| **Queen Nymra Vesper** | Eight eyes, silver hair, dark violet and gold silks, silk-lens orb | **Eightfold Sight** | Trial boss, then a "dangerous alliance" unlock with a debt mechanic |
| **Orphion IX, the Slime King** | Theatrical crowned slime of many bodies | Mirror Tide | Ally officer, then a joke-strong unlock |

### 1.4 Bosses (every antagonist gets a boss encounter)
| Boss | Mission | Phases and signature attacks |
|---|---|---|
| **Revenant Hound Alpha** | M1 White Splinter | Pounce chains; tutorial boss |
| **Vornen's Grave-iron Raider Chief** (early) | M2 | Iron-chain sweeps |
| **Captain Valerius** (Vigilant Deacon) | M3, rematch M11 | Mace shockwaves; calls Purgation squads |
| **Saint Elian, the Measured Hand** | M3 (retreats at 50%) | Seal fields (Stillness zones), spear lunges, Earth-tool rifle volleys |
| **Seraphim Knight** pair | M4 | Twin dives, light lances |
| **Queen Nymra (Trial of the Web Court)** | M4 | Web traps, eight-eye future-sight counters, spiderling waves |
| **Vilebloom, the Thorned Saint** | M5 | P1 thorn lines; P2 root eruptions and bloom-wight summons; P3 pollen storm and enrage |
| **Forge Engine Warden** | M6 | Steam vents and brass conduits |
| **Vornen Direfang** | M7 | Stolen Dire Pact: corrupted wolves; duel with Rovan |
| **Archive Anchor** (crystal) | M8, M10 | Memory-harvest beams; must be shattered while shielded allies hold |
| **Zephyrion** | M9 | Teleports, "sold tomorrows" afterimages that replay your attacks |
| **Aureon, the Unblinking Saint** | M12 | P1 wings of light; P2 Stillness (time slow, colour drain); P3 *Choir Below*, where the dead fight beside you |

### 1.5 Campaign adaptation (12 missions plus epilogue)
| # | Mission | Novel source | Featured / playable | Core objective | Boss |
|---|---|---|---|---|---|
| 1 | White Splinter | V1 ch1–2 | Kaede | Ring the Bell; evacuate lower Sere | Revenant Alpha |
| 2 | Direfang at the Milestone | V1 ch3–4 | Rovan, Kaede | Retake the grave-iron caravan | Raider Chief |
| 3 | The Road Tax of Saints | V1 ch5–6 | Kaede, Rovan, Gwynir | Escort refugees on the Pilgrim Road | Valerius, then Saint Elian |
| 4 | The Web Court | V1 ch8–11 | Kaede, Gwynir, Rhyza (+Maura ally) | Survive the Seraphim ambush; pass Nymra's trial | Seraphim pair, Nymra |
| 5 | Bellfort Under Bloom | V1 ch13–18 | Full Vol I party | Hold Sere between Haven and the Rot | Vilebloom |
| 6 | Gravenchant Underload | V2 ch2–3 | Brom, Kaede, Rhyza | Sabotage the soul-engine | Engine Warden |
| 7 | The Fanghold Vote | V2 ch4–6 | Rovan, Gwynir, Tess | Win the clan vote by force of witness | Vornen |
| 8 | Crown Reef Rising | V2 ch7–9 | Kaede, Rovan, Elias (defects) | Protect Orphion's reef | Archive Anchor |
| 9 | Zephyrion Sells a Tomorrow | V2 ch10 | Any 3 | Escape the caldera | Zephyrion |
| 10 | The Earthfall Lens | V2 ch11–18 | Alliance | Break the Lens anchor | Archive Anchor Prime |
| 11 | Sunspire Siege | V3 ch1–11 | Alliance (all) | Siege Haven | Valerius and Sun-knight Paragons |
| 12 | Aureon Unblinking | V3 ch12–17 | Kaede + 2 | Reach the Choir Below | Aureon (3 phases) |
| E | The Road Remains | V3 ch18 | — | Epilogue cutscene; Veil Run unlocked in full | — |

---

## 2. Engine and stack choice

**Choice: a custom, dependency-free WebGL2 engine in modern ES modules, running in any browser (desktop and mobile).**

Why:
- **No install, plays immediately** on desktop and phone, and can be published and shared as a link.
- **Crowd scale.** The renderer is built on **instanced drawing only**. Every body part of every unit across the battlefield goes into per-mesh instance buffers, so 300–500 animated soldiers cost a few dozen draw calls.
- **Anime look.** A cel shader (3-band toon ramp, rim light, hit-flash, emissive) plus inverted-hull outlines gives the anime silhouette without imported models.
- **Full control and moddability.** All gameplay is driven by plain data modules in `/data`.
- **Upgrade path.** The renderer interface (`renderer.draw(mesh, matrix, color, emissive)`) is narrow. Swapping in GLTF models (for example from Meshy or Blender) means adding a mesh loader; gameplay is untouched.

Alternatives considered: Unity, Unreal and Godot give better tooling but need you to install an editor and build per platform, and they can't be authored and tested end to end from here. Three.js would have been fine, but it isn't reachable from this build environment, and the custom engine avoids the dependency entirely.

---

## 3. Directory layout
```
spiritveil-musou/
├── index.html                 boot page, canvas + UI layers
├── css/ui.css                 anime HUD, menus, story frames
├── docs/DESIGN_SPEC.md        this document
├── assets/art/                novel ledger illustrations (portraits, covers, map)
├── data/                      DATA DEFINITIONS (no logic)
│   ├── characters.js          roster: stats, rigs/appearance, movesets, voice profile ids
│   ├── enemies.js             soldier/officer/creature archetypes
│   ├── bosses.js              boss rigs, phases, attack patterns
│   ├── missions.js            campaign missions: map, bases, waves, objectives, events
│   ├── cutscenes.js           scripted story sequences
│   ├── voices.js              voice profiles + mood modifiers
│   ├── items.js               cards, relics, gear, rarities
│   ├── loot.js                drop/roll tables
│   └── roguelite.js           run modifiers, node types, events, meta upgrades
├── src/
│   ├── main.js                boot + top-level state machine
│   ├── engine/                RENDERING / PLATFORM (no game rules)
│   │   ├── math.js  gl.js  shaders.js  meshes.js  rig.js
│   │   ├── particles.js  input.js  audio.js
│   ├── game/                  GAME LOGIC
│   │   ├── battle.js          battle world, update loop, spawning
│   │   ├── unit.js            unit model, physics, animation state
│   │   ├── combat.js          movesets, hit detection, damage, stagger
│   │   ├── ai.js              soldier/officer/ally AI, attack tokens
│   │   ├── boss.js            boss pattern runner
│   │   ├── world.js           terrain, bases, props, colliders
│   │   ├── objectives.js      objective + scripted event runner
│   │   └── hud.js             HUD, minimap, banners, damage numbers
│   ├── meta/                  PERSISTENCE / COLLECTOR / ROGUELITE
│   │   ├── rng.js  save.js  collection.js  loot.js  run.js
│   ├── story/                 CUTSCENES / VOICE
│   │   ├── cutscene.js  voice.js
│   └── ui/                    MENUS
│       └── menus.js
└── tools/
    └── export_voice_lines.mjs pipeline: dumps every line to a CSV/JSON for batch TTS
```

---

## 4. Systems

### 4.1 Combat (Dynasty Warriors model)
- **Normal string (Light):** 4–6 hits per character, defined per hit: `{dmg, range, arc, t0, t1, dur, knock, launch, lunge, fx}`.
- **Charge attacks (Heavy):** pressing Heavy after normal hit *n* fires **Cn**. For example, C1 is a launcher, C3 a radial blow and C4 a crowd sweep, as in classic DW.
- **Musou (special):** the gauge fills from hits and taking damage. Each character has a screen-clearing cinematic with invulnerability.
- **Veil Art:** a character skill on cooldown (Petal Oath Cut, Wolf Shadows, Truth-ice, Ember Debt, and so on).
- **Dodge** with i-frames, **Guard** against frontal hits (guard-break when stamina is empty), **stagger, launch, juggle** and **hitstop**.
- **KO counter, combo counter**, damage numbers and screen shake.
- **Tag-switch** between up to 3 party characters. The incoming character enters with an attack; benched characters regenerate.

### 4.2 Crowds and squads
- Units have a faction, squad and archetype. A **spatial hash** handles separation and queries.
- **Attack tokens:** only N soldiers may actively strike the player at once (DW crowd feel), and the rest circle.
- **Officers** lead squads. Defeating an officer routs nearby troops (morale).
- **Bases** have a keeper, a capture radius and an owner. They spawn their owner's troops. Capturing flips spawns and morale.
- **Allied troops and officers** fight enemy troops on their own.
- **Third parties** (Verdant Rot) are hostile to both sides.

### 4.3 Missions and events
A mission is data: biome, bases, gates/walls, spawn waves, allied/enemy officers, **objectives** (`defeat`, `capture`, `escort`, `survive`, `protect`, `reach`), **triggers** (`time`, `killCount`, `baseCaptured`, `officerDefeated`, `hpBelow`, `objectiveDone`) and **actions** (`dialogue`, `spawn`, `openGate`, `objective`, `boss`, `cutscene`, `victory`, `defeat`, `weather`).

### 4.4 Collector and roguelite
- **Collection Ledger:** characters, cards (Relics, Gear, Memories), enemies and bosses witnessed, with completion percentages.
- **Rarities:** Common, Uncommon, Rare, Epic and Legendary, with weighted rolls, **pity counters** and duplicates that become **Memory Shards**.
- **Drop tables:** per enemy archetype, boss and node, with luck modifiers (Pip, Mossbit).
- **Veil Lantern:** a summon using in-game shards only, with a published rate table and hard pity.
- **Veil Run** (roguelite mode): seeded, with a branching 3-act node map. Node types are Skirmish, Officer Hunt (elite), Relic Shrine, Mournglass Elk (risk/reward), Seven-Arch Exchange (shop), Milt's Stew (rest), Ember Debt (curse for reward) and Boss.
  - After each battle you **pick 1 of 3** boons.
  - **Run modifiers** (Veilstorms) stack heat for more rewards.
  - **Meta progression:** the Witness Ledger tree of permanent upgrades and character unlocks.
- **Integration:** relics and gear earned anywhere equip in both campaign and runs. Campaign clears unlock run content, and runs unlock collector characters.

### 4.5 Cutscenes, anime frames and voice
- **Cutscene script** is a list of commands: `title`, `bg`, `frame` (manga panel with novel art + Ken Burns), `show`/`hide` (portrait left/right with mood), `say` (speaker, text, mood), `shake`, `flash`, `wait`, `sfx`, `music`, `choice`.
- **Story frames:** layered DOM over the 3D canvas with screentone, speed lines, letterbox and a typewriter dialogue box. In-battle **portrait barks** appear as a side popup.
- **Voice system:** each character has a **voice profile** (`gender`, `age`, `pitch`, `rate`, `volume`, `accent preference list`, `timbre tags`) plus **mood modifiers** (calm, angry, sad, whisper, shout, smug, tender, battle). Delivery parameters are computed per line.
  - **Tier 1 (works now):** the browser Web Speech API. A profile-scored voice is picked from what the device offers.
  - **Tier 2 (pipeline):** if `assets/voice/<lineId>.mp3` exists in `data/voices.js#clips`, it plays instead. `tools/export_voice_lines.mjs` exports every line with profile and mood for batch generation in ElevenLabs, Azure, Piper or similar.

### 4.6 Save/Load
`localStorage` with a versioned schema (`saveVersion`) and migrations. It holds 3 slots plus autosave and supports **Export/Import JSON**. The save stores campaign progress, character levels/XP, equipment, inventory, collection, meta currency, Veil Run unlocks/records, an in-progress run (resumable) and settings.

---

## 5. External tools and pipeline steps (optional, for you)
| Step | Tool | Needed? |
|---|---|---|
| Play | Any modern browser (Chrome, Edge, Safari 16+, Firefox) | **Required** |
| Serve locally (if not using the published link) | `npx serve` or `python -m http.server` in the folder (ES modules can't load from `file://`) | Required for local play |
| Studio-quality voices | ElevenLabs, Azure TTS or Piper (free, local): run `node tools/export_voice_lines.mjs`, generate clips, drop them in `assets/voice/` | Optional |
| Hero 3D models | Meshy, Blender or VRoid → GLTF; add a loader in `engine/meshes.js` | Optional |
| Music | Procedural WebAudio score included; drop OGG/MP3 tracks into `assets/music/` and map them in `data/missions.js` | Optional |

## 6. Milestones
1. **Core combat and crowd/squad architecture:** engine, rigs, combat, AI, bases, HUD, test battle.
2. **Campaign and mission roster:** 12 missions, party select, switching, objectives/events, bosses, progression, save/load.
3. **Collector and roguelite RNG:** items, loot, Lantern, Veil Run, meta tree, Ledger.
4. **Cutscenes, anime frames and voice:** scripts for every mission, frame renderer, voice profiles and pipeline.
