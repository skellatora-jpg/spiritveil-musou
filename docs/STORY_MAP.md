# Story map

The campaign follows the three Spiritveil novels. The books have a few drafts of some chapters that disagree with
each other, so the game picks one version and sticks to it. This file says which.

## Continuity choices

- Kaede and Rovan meet at Bellfort (Vol. I ch. 1). Later "first meetings" in the books are treated as re-introductions.
- Vornen is Rovan's cousin (Vol. I ch. 3, Vol. II ch. 4), not his brother or father.
- Kaede is Earth-born, hidden in the March by her mother Aina Vale, resistance courier 704 (Vol. I ch. 16). The
  mother's name "Miri" in Vol. II ch. 7 is not used. Miri is the girl in Oakhaven (Vol. III ch. 3).
- Vilebloom survives Bellfort (she and Elias tear each other apart in the engine room, Vol. I ch. 14) and dies at the
  peace summit (Vol. II ch. 17).
- Rhyza does not die holding the door (Vol. I ch. 17 draft). She carries Nymra's egg to the end.
- Elias is Saint Elian until he breaks rank over Miri (Vol. III ch. 3-4), then fights with the party.
- Rovan's sword is Hollow-Biter everywhere.

## Missions

| # | id | Title | Source |
|---|----|-------|--------|
| 1 | m1 | White Splinter | I.1 |
| 2 | v1bell | The Bell That Remembers | I.2 |
| 3 | m2 | Direfang at the Milestone | I.3 |
| 4 | v1witness | Winter Witness | I.4 |
| 5 | m3 | The Road Tax of Saints | I.5 |
| 6 | v1teeth | A Contract with Teeth | I.6 |
| 7 | v1arches | Seven Arches and One Lie | I.7 |
| 8 | v1lantern | Maura of the Third Lantern | I.8-9 |
| 9 | m4 | The Web Court | I.10-11 |
| 10 | v1ember | Emberveil Unmasked | I.12 |
| 11 | m5 | Bellfort Under Bloom | I.13 |
| 12 | v1roots | The Saint in the Roots | I.14-16 |
| 13 | v1road | The Road Remains | I.17-18 |
| 14 | v2compact | The Free Roads Compact | II.1 |
| 15 | m6 | Gravenchant Underload | II.2-3 |
| 16 | m7 | The Fanghold Vote | II.4, II.6 |
| 17 | v2terms | Mothknife Terms of Survival | II.5 |
| 18 | m8 | Crown Reef Rising | II.7-8 |
| 19 | v2tide | The Mirror Tide Contract | II.9 |
| 20 | m9 | Zephyrion Sells a Tomorrow | II.10 |
| 21 | v2doors | A War of Open Doors | II.12-13 |
| 22 | v2summit | Vilebloom in the Citadel | II.14-17 |
| 23 | m10 | The Earthfall Lens | II.11, II.18 |
| 24 | v3forget | Cities That Forget | III.1, III.10 |
| 25 | v3barricade | The Quiet Barricade | III.2 |
| 26 | v3eggs | The Debt of Eight Eggs | III.3-4 |
| 27 | v3rekindle | Gravenchant Rekindled | III.5 |
| 28 | v3pack | The Pack Without a King | III.6 |
| 29 | v3names | Glasswinter Names | III.7-8 |
| 30 | m11 | Sunspire Siege | III.9, III.11 |
| 31 | v3purge | The Last Purgation | III.12 |
| 32 | v3ascent | The Last Open Sky | III.16 |
| 33 | m12 | Aureon Unblinking | III.13-15, epilogue III.17-18 |

The order lives in `tools/campaign_more.py` (`ORDER`). The game numbers missions and chains unlocks from it.

## Cutscenes

`tools/make_story.py` writes `godot/data/story.json`. Every mission has `<id>_in` and `<id>_out`. The prologue is
glued to the front of `m1_in`. Mid-battle scenes (`v1roots_mother`, `v3barricade_gully`) are started from a mission
script with `{"scene": name}`. Commands are documented at the top of `godot/scripts/ui/cutscene.gd`.
Characters act with the retargeted animation clips in `assets/anim/` (see `tools/retarget_ual.py` for the list).

Chapter notes from the books are in the working notes, not the repo. The quotes in the game are paraphrased or
re-written so they read as dialogue.
