#!/usr/bin/env python3
"""Voice every spoken line in the game with Kokoro (a free neural voice model that runs on a normal PC).

Collects lines from story.json, the mission scripts, boss barks and musou shouts, and writes one clip per line to
godot/assets/voice/<key>.mp3, where key = md5("<speaker>|<text>")[:16]. The game looks clips up the same way
(scripts/battle/voice.gd) and falls back to the computer's own text-to-speech for anything not rendered.
Only missing clips are made, so it is safe to run again after editing dialogue.

Needs: pip install kokoro-onnx soundfile, ffmpeg, and the two model files from
https://github.com/thewh1teagle/kokoro-onnx/releases (kokoro-v1.0.onnx, voices-v1.0.bin) in --model-dir.
"""
import json, os, sys, hashlib, subprocess, argparse, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, 'godot', 'data')
OUT = os.path.join(ROOT, 'godot', 'assets', 'voice')

CAST = {  # speaker -> (voice, speed)
    'narrator': ('bf_emma', 0.95), 'kaede': ('af_heart', 1.0), 'rhyza': ('af_bella', 1.0), 'rovan': ('am_fenrir', 0.96),
    'gwynir': ('bf_isabella', 0.97), 'tess': ('af_kore', 1.02), 'brom': ('bm_george', 0.98), 'elias': ('am_michael', 0.98),
    'saint elian': ('am_michael', 0.94), 'maura': ('bf_alice', 0.93), 'pip': ('am_puck', 1.1), 'orphion': ('bm_fable', 1.0),
    'nymra': ('af_nicole', 0.9), 'milt': ('bm_lewis', 0.98), 'zephyrion': ('am_echo', 0.97), 'edda': ('af_river', 1.0),
    'mossbit': ('af_nova', 1.15), 'valerius': ('bm_daniel', 1.0), 'commander vane': ('am_adam', 0.95),
    'aureon': ('am_onyx', 0.88), 'vilebloom': ('af_aoede', 0.9), 'aina vale': ('af_sarah', 0.95), 'gerrick': ('am_eric', 1.03),
    'halen': ('bm_daniel', 1.0), 'prefect halen': ('bm_daniel', 1.0), 'elara': ('af_jessica', 1.0), 'child': ('af_nova', 1.12),
    'gully': ('am_santa', 0.98), 'horgar': ('bm_lewis', 1.0), 'kaelen': ('am_liam', 1.0), 'vornen': ('am_adam', 1.0),
    'paragon': ('am_onyx', 0.95), 'seraph': ('af_aoede', 0.95),
}
# Voices mixed from two stock ones, and what is done to the sound afterwards. Rovan is a big, tired highland
# commander: two deep voices blended, taken down in pitch, with weight in the chest and a little grit on top.
BLEND = {'rovan': [('am_onyx', 0.6), ('am_fenrir', 0.4)]}
FX = {'rovan': 'asetrate=24000*0.93,aresample=24000,atempo=1.0753,highpass=f=55,bass=g=5:f=115:w=0.7,equalizer=f=2600:t=q:w=1.2:g=2.5,'
               'volume=1.9,asoftclip=type=tanh:threshold=0.75,acompressor=threshold=-20dB:ratio=3:attack=8:release=120'}
# Sentences are spoken one at a time at slightly different speeds, so a long line rises and falls instead of droning.
VARY = {'rovan': 0.92}
FEMALE = {'sister verna', 'woman on the boat', 'captain varra', 'sanctifier', 'pilgrim', 'greyfell elder'}
POOL_F = ['af_sarah', 'af_jessica', 'bf_lily', 'af_alloy']
POOL_M = ['am_eric', 'am_liam', 'am_adam', 'bm_lewis', 'bm_daniel', 'am_santa']
MOOD = {'calm': 0.98, 'worried': 1.03, 'angry': 1.05, 'tense': 1.04, 'shout': 1.08, 'battle': 1.04}

chars = json.load(open(os.path.join(D, 'characters.json')))['CHARACTERS']

def norm(speaker):
    c = chars.get(speaker)
    if c:
        return str(c.get('voice', speaker)).lower()
    return speaker.lower()

def key(speaker, text):
    return hashlib.md5((norm(speaker) + '|' + text).encode('utf-8')).hexdigest()[:16]

lines = {}
def add(speaker, text, mood='calm'):
    if text and text.strip():
        lines[key(speaker, text)] = (norm(speaker), text, mood)

def walk(o):
    if isinstance(o, dict):
        if isinstance(o.get('say'), list) and len(o['say']) >= 2:
            add(o['say'][0], o['say'][1], o['say'][2] if len(o['say']) > 2 else 'battle')
        if isinstance(o.get('narrate'), str):
            add('narrator', o['narrate'], 'calm')
        for v in o.values():
            walk(v)
    elif isinstance(o, list):
        for v in o:
            walk(v)

for f in ('story.json', 'campaign.json', 'missions.json'):
    walk(json.load(open(os.path.join(D, f))))
for cid, c in chars.items():
    m = c.get('musou', {})
    if isinstance(m, dict) and m.get('line'):
        add(cid, m['line'], 'shout')
    add(cid, 'I need a minute!', 'worried')
for bid, b in json.load(open(os.path.join(D, 'bosses.json')))['BOSSES'].items():
    for ph in b.get('phases', []):
        if isinstance(ph, dict) and ph.get('bark'):
            add(b.get('voice') or b.get('name', bid), ph['bark'], 'angry')

ap = argparse.ArgumentParser()
ap.add_argument('--model-dir', default='/home/claude/kokoro')
ap.add_argument('--list', action='store_true')
ap.add_argument('--redo', default='', help='speaker to record again from scratch')
a = ap.parse_args()
if a.redo:
    for k, v in lines.items():
        if v[0] == a.redo and os.path.exists(os.path.join(OUT, k + '.mp3')):
            os.unlink(os.path.join(OUT, k + '.mp3'))
todo = [(k, v) for k, v in lines.items() if not os.path.exists(os.path.join(OUT, k + '.mp3'))]
print(len(lines), 'lines,', len(todo), 'to make', flush=True)
if a.list or not todo:
    sys.exit(0)

from kokoro_onnx import Kokoro
import soundfile as sf
os.makedirs(OUT, exist_ok=True)
tts = Kokoro(os.path.join(a.model_dir, 'kokoro-v1.0.onnx'), os.path.join(a.model_dir, 'voices-v1.0.bin'))
for i, (k, (sp, text, mood)) in enumerate(todo):
    if sp in CAST:
        voice, speed = CAST[sp]
    else:
        pool = POOL_F if sp in FEMALE else POOL_M
        voice, speed = pool[int(hashlib.md5(sp.encode()).hexdigest(), 16) % len(pool)], 1.0
    lang = 'en-gb' if voice[0] == 'b' else 'en-us'
    try:
        if sp in BLEND:
            voice = sum(tts.get_voice_style(v) * w for v, w in BLEND[sp])
        if sp in VARY:
            import numpy as np, re as _re
            parts = [x.strip() for x in _re.split(r'(?<=[.!?])\s+', text) if x.strip()]
            chunks = []
            for n, part in enumerate(parts):
                # questions lift, short barks land hard, the last sentence slows into the full stop
                kf = 1.06 if part.endswith('?') else (1.1 if len(part) < 18 and part.endswith('!') else (0.95 if n == len(parts) - 1 and len(parts) > 1 else 1.0))
                seg, sr = tts.create(part, voice=voice, speed=VARY[sp] * MOOD.get(mood, 1.0) * kf, lang=lang)
                chunks.append(seg)
                if n < len(parts) - 1:
                    chunks.append(np.zeros(int(sr * (0.22 if part.endswith(('!', '?')) else 0.3)), dtype=seg.dtype))
            s = np.concatenate(chunks)
        else:
            s, sr = tts.create(text, voice=voice, speed=speed * MOOD.get(mood, 1.0), lang=lang)
    except Exception as e:
        print('failed', sp, text[:40], e, flush=True)
        continue
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as t:
        sf.write(t.name, s, sr)
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', t.name, '-af', (FX[sp] + ',' if sp in FX else '') + 'loudnorm=I=-17:TP=-1.5,apad=pad_dur=0.15',
                    '-ar', '44100', '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '72k', os.path.join(OUT, k + '.mp3')], check=True)
    os.unlink(t.name)
    if i % 25 == 0:
        print(i, '/', len(todo), sp, flush=True)
print('done', flush=True)
