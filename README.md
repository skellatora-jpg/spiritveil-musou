# Spiritveil: Musou of the Open Sky

A Dynasty Warriors-style 3D action RPG with a roguelite collector layer, adapted from the *Spiritveil* novels (Vol. I-III) by Stephen M Marsh.

- `docs/DESIGN_SPEC.md`: master design and technical spec
- `docs/HANDOFF.md`: current status, Meshy asset task IDs, and the Godot 4 rebuild plan
- `index.html` + `src/` + `data/`: browser gameplay prototype (combat, crowds, bases, bosses, mission scripting). Serve the folder (`python -m http.server`) and open `index.html?test=m1`.

The production build is in `godot/` (Godot 4.7). Open `godot/project.godot` and press F5. Mission 1 plays start to finish. See `docs/HANDOFF.md` for status, controls and next steps.
