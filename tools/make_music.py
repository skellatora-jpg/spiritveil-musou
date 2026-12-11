#!/usr/bin/env python3
"""Generate the game's music from godot/data/music_cues.json with the ElevenLabs Music API.

Why ElevenLabs Music: it's trained on licensed music and cleared for commercial use on paid
plans, so the tracks can ship in a game you sell. Check their Music Terms for your tier.

Setup:
  1. Get an API key from elevenlabs.io (Settings > API Keys), on a paid plan.
  2. export ELEVENLABS_API_KEY=...    (Windows PowerShell: $env:ELEVENLABS_API_KEY="...")
  3. python tools/make_music.py              # makes every cue that doesn't exist yet
     python tools/make_music.py m1_battle     # (re)make one cue
     python tools/make_music.py --list        # show cues and what's already made

Adaptive layers (free, optional):
  Cues with "split": true are run through Demucs (pip install demucs) after download. The game
  then plays the track without drums at low intensity and fades the drum stem (<name>_hi) in as
  the fight heats up. Both come from the same file, so they stay perfectly in sync.
  Without Demucs the full mix is used and the music still crossfades by state.

Output goes to godot/assets/music/. Godot imports .mp3 directly.
"""
import json, os, subprocess, sys, shutil, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CUES = os.path.join(ROOT, 'godot', 'data', 'music_cues.json')
OUT = os.path.join(ROOT, 'godot', 'assets', 'music')
API = 'https://api.elevenlabs.io/v1/music'


def compose(prompt: str, seconds: int) -> bytes:
    key = os.environ.get('ELEVENLABS_API_KEY')
    if not key:
        sys.exit('Set ELEVENLABS_API_KEY first (see the top of this file).')
    body = json.dumps({
        'prompt': prompt,
        'music_length_ms': int(seconds * 1000),
        'model_id': os.environ.get('ELEVENLABS_MUSIC_MODEL', 'music_v2'),
        'force_instrumental': True,
    }).encode()
    req = urllib.request.Request(API + '?output_format=mp3_44100_192', data=body, method='POST',
                                 headers={'xi-api-key': key, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors='replace')[:500]
        sys.exit(f'ElevenLabs said {e.code}: {detail}\n'
                 'If a field name was rejected, check https://elevenlabs.io/docs/api-reference/music/compose '
                 'and adjust compose() above.')


def split_drums(mp3: str, name: str) -> None:
    """Make <name>.mp3 (no drums) and <name>_hi.mp3 (drums only) with Demucs, if it's installed."""
    if shutil.which('demucs') is None:
        print('  (demucs not installed, skipping the intensity layer: pip install demucs)')
        return
    tmp = os.path.join(OUT, '_demucs')
    subprocess.run(['demucs', '--two-stems', 'drums', '--mp3', '-o', tmp, mp3], check=True)
    stem_dir = os.path.join(tmp, 'htdemucs', os.path.splitext(os.path.basename(mp3))[0])
    shutil.move(os.path.join(stem_dir, 'no_drums.mp3'), os.path.join(OUT, f'{name}.mp3'))
    shutil.move(os.path.join(stem_dir, 'drums.mp3'), os.path.join(OUT, f'{name}_hi.mp3'))
    shutil.rmtree(tmp, ignore_errors=True)
    print(f'  split into {name}.mp3 + {name}_hi.mp3')


def main() -> None:
    data = json.load(open(CUES, encoding='utf-8'))
    style = data.get('style', '')
    os.makedirs(OUT, exist_ok=True)
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    for cue in data['cues']:
        name = cue['name']
        path = os.path.join(OUT, name + '.mp3')
        if '--list' in sys.argv:
            print(f"{'made   ' if os.path.exists(path) else 'missing'}  {name}  ({cue['seconds']}s)")
            continue
        if args and name not in args:
            continue
        if os.path.exists(path) and not args:
            continue
        print(f'composing {name} ({cue["seconds"]}s)...')
        audio = compose(f"{cue['prompt']} {style}", cue['seconds'])
        raw = os.path.join(OUT, name + '_full.mp3') if cue.get('split') else path
        open(raw, 'wb').write(audio)
        print(f'  saved {os.path.relpath(raw, ROOT)} ({len(audio) // 1024} KB)')
        if cue.get('split'):
            split_drums(raw, name)
            if not os.path.exists(path):
                shutil.copy(raw, path)


if __name__ == '__main__':
    main()
