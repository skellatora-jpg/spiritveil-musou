// VOICE PROFILES — one per speaking character, tuned to personality and role.
// gender f/m/n · pitch/rate/volume are base delivery (1.0 = neutral) · prefer: ordered substrings of system voice names
// (Microsoft "Natural"/Google/Apple voices) · accents: preferred locales · timbre: notes for studio casting/TTS pipeline.
export const VOICES = {
  _default: { name: 'Narrator', gender: 'n', pitch: 1.0, rate: 0.98, volume: 1, prefer: ['Natural', 'Google UK English', 'Daniel', 'Serena'], accents: ['gb', 'us'], timbre: 'warm storyteller' },
  narrator: { name: 'Veilglass Chronicle', gender: 'f', pitch: 0.92, rate: 0.92, volume: 1, prefer: ['Sonia', 'Libby', 'Serena', 'Google UK English Female', 'Kate'], accents: ['gb'], timbre: 'measured, archival, faintly melancholy' },
  kaede: { name: 'Kaede Vale', gender: 'f', pitch: 1.02, rate: 1.0, volume: 1, prefer: ['Aria', 'Jenny', 'Libby', 'Samantha', 'Google US English'], accents: ['us', 'gb'], timbre: 'controlled, dry wit, steel under calm' },
  rovan: { name: 'Rovan Direfang', gender: 'm', pitch: 0.62, rate: 0.86, volume: 1, prefer: ['Guy', 'Ryan', 'Thomas', 'Daniel', 'Google UK English Male'], accents: ['gb', 'ie'], timbre: 'deep, gravel, few words, highland weight' },
  gwynir: { name: 'Gwynir Sablehorn', gender: 'f', pitch: 1.12, rate: 0.95, volume: 0.95, prefer: ['Sonia', 'Hazel', 'Moira', 'Serena', 'Google UK English Female'], accents: ['ie', 'gb'], timbre: 'cool, precise, scholarly; frost in the vowels' },
  rhyza: { name: 'Rhyza Emberveil', gender: 'f', pitch: 1.05, rate: 1.12, volume: 1, prefer: ['Natasha', 'Libby', 'Karen', 'Tessa', 'Jenny'], accents: ['au', 'za', 'gb'], timbre: 'quick, sardonic, smoky; laughs at danger' },
  brom: { name: 'Brom Gravenchant', gender: 'm', pitch: 0.7, rate: 0.95, volume: 1, prefer: ['Thomas', 'Guy', 'George', 'Arthur', 'Google UK English Male'], accents: ['gb'], timbre: 'gruff engineer, pedantic, grumbling warmth' },
  tess: { name: 'Tess Rooke', gender: 'f', pitch: 0.9, rate: 1.05, volume: 1, prefer: ['Karen', 'Natasha', 'Libby', 'Jenny'], accents: ['au', 'gb'], timbre: 'clipped command voice, mercenary practicality' },
  pip: { name: 'Pip Puddlefoot', gender: 'm', pitch: 1.55, rate: 1.22, volume: 0.95, prefer: ['Ana', 'Guy', 'Alex', 'Google US English'], accents: ['us'], timbre: 'squeaky, eager, fast-talking goblin lawyer' },
  edda: { name: 'Edda Nacre', gender: 'f', pitch: 0.82, rate: 0.9, volume: 0.9, prefer: ['Moira', 'Fiona', 'Hazel', 'Serena'], accents: ['ie', 'gb'], timbre: 'low, mournful hum, dangerous calm' },
  milt: { name: 'Brother Milt', gender: 'm', pitch: 0.72, rate: 0.8, volume: 0.9, prefer: ['Guy', 'Davis', 'Daniel', 'Fred'], accents: ['us', 'gb'], timbre: 'slow, gentle giant, kitchen-warm' },
  maura: { name: 'Maura Mournreed', gender: 'f', pitch: 0.78, rate: 0.82, volume: 0.95, prefer: ['Moira', 'Fiona', 'Karen', 'Serena'], accents: ['ie', 'gb'], timbre: 'old swamp witch, rattling cackle, knowing' },
  elias: { name: 'Elias Mercer', gender: 'm', pitch: 0.95, rate: 1.0, volume: 1, prefer: ['Andrew', 'Christopher', 'Davis', 'Alex', 'Google US English'], accents: ['us'], timbre: 'Seattle paramedic: calm triage voice that cracks under guilt' },
  zephyrion: { name: 'Zephyrion', gender: 'm', pitch: 1.08, rate: 1.1, volume: 0.95, prefer: ['Ryan', 'Oliver', 'Daniel', 'Google UK English Male'], accents: ['gb'], timbre: 'airy, amused, theatrical trickster' },
  nymra: { name: 'Queen Nymra Vesper', gender: 'f', pitch: 0.8, rate: 0.84, volume: 0.95, prefer: ['Serena', 'Sonia', 'Moira', 'Victoria'], accents: ['gb'], timbre: 'silken, predatory, savoring every word' },
  orphion: { name: 'Orphion IX', gender: 'm', pitch: 0.85, rate: 0.92, volume: 1, prefer: ['George', 'Arthur', 'Thomas', 'Daniel'], accents: ['gb'], timbre: 'pompous royal theatre, wet consonants, secretly kind' },
  aureon: { name: 'Aureon', gender: 'n', pitch: 0.7, rate: 0.76, volume: 1, prefer: ['Sonia', 'Serena', 'Daniel', 'Google UK English Male'], accents: ['gb'], timbre: 'vast, serene, unblinking; layered choir in post' },
  vilebloom: { name: 'Vilebloom', gender: 'f', pitch: 0.65, rate: 0.8, volume: 1, prefer: ['Moira', 'Fiona', 'Karen'], accents: ['ie'], timbre: 'once-gentle healer, now rot-sweet and wounded' },
  valerius: { name: 'Captain Valerius', gender: 'm', pitch: 0.8, rate: 1.05, volume: 1, prefer: ['George', 'Thomas', 'Guy'], accents: ['gb'], timbre: 'zealous officer, shrill when losing' },
  vornen: { name: 'Vornen Direfang', gender: 'm', pitch: 0.7, rate: 1.0, volume: 1, prefer: ['Ryan', 'Guy', 'Thomas'], accents: ['gb'], timbre: 'smooth, greedy, Rovan\'s voice gone rotten' },
  seraph: { name: 'Seraphim Knight', gender: 'n', pitch: 0.9, rate: 0.85, volume: 1, prefer: ['Sonia', 'Daniel'], accents: ['gb'], timbre: 'choral monotone' },
  archive: { name: 'The Archive', gender: 'n', pitch: 0.5, rate: 0.78, volume: 1, prefer: ['Daniel', 'Google UK English Male'], accents: ['gb'], timbre: 'machine liturgy' },
  machine: { name: 'Soul-Engine', gender: 'n', pitch: 0.4, rate: 0.9, volume: 1, prefer: ['Fred', 'Daniel'], accents: ['us'], timbre: 'grinding brass PA' },
  gerrick: { name: 'Gerrick', gender: 'm', pitch: 0.8, rate: 0.95, volume: 1, prefer: ['George', 'Fred', 'Daniel'], accents: ['gb'], timbre: 'old miner, dust in the lungs' },
  halen: { name: 'Halen', gender: 'm', pitch: 0.95, rate: 1.05, volume: 1, prefer: ['Ryan', 'Guy'], accents: ['gb'], timbre: 'young militia captain' },
  beast: { name: 'Beast', gender: 'n', pitch: 0.3, rate: 0.7, volume: 1, prefer: [], accents: [], timbre: 'growl' },
  radio: { name: 'Earthfall Radio', gender: 'f', pitch: 1.0, rate: 1.0, volume: 0.85, prefer: ['Jenny', 'Aria', 'Google US English', 'Samantha'], accents: ['us'], timbre: 'static-crushed Earth broadcast' },
};
// Aliases used by mission scripts (speaker names)
VOICES.Gerrick = VOICES.gerrick; VOICES.Halen = VOICES.halen;

// Mood modifiers multiply the profile's delivery
export const MOODS = {
  calm: { pitch: 1, rate: 1, volume: 1 }, battle: { pitch: 1.04, rate: 1.08, volume: 1 }, shout: { pitch: 1.1, rate: 1.12, volume: 1 },
  angry: { pitch: 0.94, rate: 1.12, volume: 1 }, tense: { pitch: 1.02, rate: 1.06, volume: 0.95 }, worried: { pitch: 1.06, rate: 1.08, volume: 0.9 },
  sad: { pitch: 0.92, rate: 0.85, volume: 0.85 }, tender: { pitch: 1.02, rate: 0.88, volume: 0.8 }, whisper: { pitch: 1.0, rate: 0.85, volume: 0.55 },
  smug: { pitch: 0.98, rate: 0.95, volume: 1 }, relieved: { pitch: 1.05, rate: 0.95, volume: 0.95 }, cold: { pitch: 0.9, rate: 0.9, volume: 0.95 },
  joy: { pitch: 1.12, rate: 1.08, volume: 1 }, grim: { pitch: 0.88, rate: 0.9, volume: 0.95 }, awe: { pitch: 1.0, rate: 0.85, volume: 0.9 },
};

// Pre-recorded clip overrides: { lineId: 'assets/voice/<file>.mp3' }. Fill via tools/export_voice_lines.mjs pipeline.
export const CLIPS = {};

// Stable id for a line (speaker + text hash) so generated audio files can be matched back
export function lineId(speaker, text) { let h = 2166136261; const s = speaker + '|' + text; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return `${String(speaker).toLowerCase()}_${(h >>> 0).toString(36)}`; }
