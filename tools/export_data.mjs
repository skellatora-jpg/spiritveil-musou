// Export the prototype's data/*.js to JSON for the Godot build.
// Also cleans player-facing text: no em dashes, en dashes or fancy separators.
import { writeFileSync } from 'fs';
const root = new URL('../data/', import.meta.url);
const out = new URL('../godot/data/', import.meta.url);
const NAME_KEYS = new Set(['name', 'title']);
// Lines rewritten so they read like a person wrote them.
const REWRITE = {
  'A highland commander who learns that a pack can be chosen without being owned.': 'A highland commander who lost his command and ended up with a pack he actually chose.',
  'The swamp witch keeps the ledger of debts that official histories cannot afford to record.': 'Swamp witch. She keeps a ledger of every debt the history books leave out.',
  'Move: WASD / stick · Attack: J / LMB · Charge: K / RMB · Dodge: Space · Guard: Shift · Musou: L · Art: E': 'WASD to move, mouse to look. Left click attacks, right click charges. Space to dodge, Shift to guard, L for Musou, E for your Art.',
  'Its toll shivers the stones': 'You can feel it in the walls',
  'He triaged a world by its logistics, then chose to let it go.': 'He treated this world like a mass-casualty shift. Somewhere along the way he stopped counting.',
  'Her Eightfold Sight offers consequences, not answers, and its debt is not optional.': 'Her Eightfold Sight shows what happens next. It always sends a bill.',
  'Unmoored, inconvenient, and loyal only to an unscripted tomorrow. He sells futures and keeps the receipts.': 'Nobody hired him and nobody can get rid of him. He sells futures and he always keeps the receipt.',
  'A Haven ward-guard whose Petal Oath cuts the bindings other people call destiny. Disciplined, dry, unbreakable in her word.': 'Haven ward-guard. Her Petal Oath cuts through the stuff people like to call fate. Dry sense of humour, and she never breaks her word.',
  'Mercenary captain whose contracts end up more moral than the nations that hire her. Short hair, shorter patience.': 'Mercenary captain. Her contracts tend to be more honest than whoever is paying. Short hair, shorter fuse.',
  "Refugees only move when you are near (26m). Stay with them and keep them safe!": "Refugees won't move unless you're close by. Stick with them.",
};
function clean(s, key) {
  if (typeof s !== 'string') return s;
  for (const [from, to] of Object.entries(REWRITE)) if (s.includes(from)) s = s.split(from).join(to);
  s = s.replace(/\s*—\s*/g, NAME_KEYS.has(key) ? ': ' : ', ');
  s = s.replace(/–/g, '-').replace(/\s·\s/g, ', ').replace(/…/g, '...');
  s = s.replace(/[“”]/g, '"').replace(/[‘’]/g, "'");
  return s;
}
function walk(v, key) {
  if (Array.isArray(v)) return v.map((x) => walk(x, key));
  if (v && typeof v === 'object') { const o = {}; for (const [k, x] of Object.entries(v)) if (typeof x !== 'function') o[k] = walk(x, k); return o; }
  return clean(v, key);
}
const files = ['characters', 'movesets', 'enemies', 'bosses', 'voices', 'biomes', 'missions'];
for (const f of files) {
  const mod = await import(new URL(f + '.js', root));
  const data = {}; for (const [k, v] of Object.entries(mod)) data[k] = walk(v, k);
  const txt = JSON.stringify(data, null, 1);
  if (/[—–]/.test(txt)) throw new Error('dash left in ' + f);
  writeFileSync(new URL(f + '.json', out), txt);
  console.log(f, Object.keys(data).join(','), txt.length);
}
