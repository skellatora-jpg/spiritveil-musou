#!/usr/bin/env python3
"""Generate the game's music from godot/data/music_cues.json. Free by default.

DEFAULT: ACE-Step 1.5, running on your own PC (free, MIT licence, fine to ship in a paid game).
  It needs Python 3.11 and ideally an NVIDIA GPU (under 4 GB of VRAM is enough; CPU works but is slow).

  One-time setup, in a separate folder (not inside this repo):
      git clone https://github.com/ACE-Step/ACE-Step-1.5.git
      cd ACE-Step-1.5
      uv sync                       # install uv first: https://docs.astral.sh/uv/
  Each session, start its local server and leave it running:
      uv run acestep-api            # listens on http://localhost:8001 (downloads the model the first time)
  Then, from this repo:
      python tools/make_music.py              # makes every cue that doesn't exist yet
      python tools/make_music.py m1_battle     # (re)make one cue
      python tools/make_music.py --takes 3 m1_boss   # make 3 versions to pick from (m1_boss_take1.mp3 ...)
      python tools/make_music.py --list        # what's made and what's missing

OPTIONAL: --elevenlabs uses the paid ElevenLabs Music API instead (needs ELEVENLABS_API_KEY).

Adaptive layers (free, optional): cues with "split": true are run through Demucs (pip install demucs)
so the game can fade the drums in as fights heat up. Without Demucs the full mix is used.

Output goes to godot/assets/music/. Godot imports .mp3 directly.
"""
import json, os, subprocess, sys, shutil, time, urllib.request, urllib.error, urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CUES = os.path.join(ROOT, 'godot', 'data', 'music_cues.json')
OUT = os.path.join(ROOT, 'godot', 'assets', 'music')
ACE = os.environ.get('ACESTEP_URL', 'http://localhost:8001')


def _post(url, body, headers=None, timeout=60):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method='POST',
                                 headers={'Content-Type': 'application/json', **(headers or {})})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def ace_step(prompt: str, seconds: int, bpm=None, key=None) -> bytes:
    """Ask the local ACE-Step 1.5 server for one instrumental track."""
    try:
        urllib.request.urlopen(ACE + '/health', timeout=5)
    except Exception:
        sys.exit(f'No ACE-Step server at {ACE}. In your ACE-Step-1.5 folder run:  uv run acestep-api')
    body = {
        'prompt': prompt,
        'lyrics': '[Instrumental]',      # no vocals
        'audio_duration': max(10, min(600, seconds)),
        'audio_format': 'mp3',
        'batch_size': 1,
        'thinking': True,                # let the planner LM lay out the arrangement first
    }
    if bpm: body['bpm'] = int(bpm)
    if key: body['key_scale'] = key
    resp = json.loads(_post(ACE + '/release_task', body))
    task = resp['data']['task_id']
    print(f'  queued as {task}', end='', flush=True)
    while True:
        time.sleep(3)
        q = json.loads(_post(ACE + '/query_result', {'task_id_list': [task]}))
        item = q['data'][0]
        if item['status'] == 1:
            break
        if item['status'] == 2:
            sys.exit(f'\nACE-Step failed on this cue: {item.get("result")}')
        print('.', end='', flush=True)
    print()
    result = item['result']
    if isinstance(result, str):
        result = json.loads(result)
    if isinstance(result, list):
        result = result[0]
    f = result['file']
    url = f if f.startswith('http') else ACE + (f if f.startswith('/') else '/v1/audio?path=' + urllib.parse.quote(f))
    with urllib.request.urlopen(url, timeout=300) as r:
        return r.read()


def elevenlabs(prompt: str, seconds: int) -> bytes:
    key = os.environ.get('ELEVENLABS_API_KEY')
    if not key:
        sys.exit('Set ELEVENLABS_API_KEY to use --elevenlabs.')
    body = {'prompt': prompt, 'music_length_ms': int(seconds * 1000), 'model_id': 'music_v2', 'force_instrumental': True}
    try:
        return _post('https://api.elevenlabs.io/v1/music?output_format=mp3_44100_192', body, {'xi-api-key': key}, timeout=600)
    except urllib.error.HTTPError as e:
        sys.exit(f'ElevenLabs said {e.code}: {e.read().decode(errors="replace")[:400]}')


def split_drums(mp3: str, name: str) -> None:
    """Make <name>.mp3 (no drums) and <name>_hi.mp3 (drums only) with Demucs, if it's installed."""
    if shutil.which('demucs') is None:
        print('  (demucs not installed, so no intensity layer: pip install demucs)')
        return
    tmp = os.path.join(OUT, '_demucs')
    subprocess.run(['demucs', '--two-stems', 'drums', '--mp3', '-o', tmp, mp3], check=True)
    stem_dir = os.path.join(tmp, 'htdemucs', os.path.splitext(os.path.basename(mp3))[0])
    shutil.move(os.path.join(stem_dir, 'no_drums.mp3'), os.path.join(OUT, f'{name}.mp3'))
    shutil.move(os.path.join(stem_dir, 'drums.mp3'), os.path.join(OUT, f'{name}_hi.mp3'))
    shutil.rmtree(tmp, ignore_errors=True)
    print(f'  split into {name}.mp3 and {name}_hi.mp3')


def main() -> None:
    data = json.load(open(CUES, encoding='utf-8'))
    style = data.get('style', '')
    os.makedirs(OUT, exist_ok=True)
    argv = sys.argv[1:]
    takes = 1
    if '--takes' in argv:
        takes = int(argv[argv.index('--takes') + 1])
        del argv[argv.index('--takes'):argv.index('--takes') + 2]
    names = [a for a in argv if not a.startswith('--')]
    gen = elevenlabs if '--elevenlabs' in argv else None
    for cue in data['cues']:
        name = cue['name']
        path = os.path.join(OUT, name + '.mp3')
        if '--list' in argv:
            print(f"{'made   ' if os.path.exists(path) else 'missing'}  {name}  ({cue['seconds']}s)")
            continue
        if names and name not in names:
            continue
        if os.path.exists(path) and not names:
            continue
        prompt = f"{cue['prompt']} {style}"
        for k in range(takes):
            print(f'composing {name} ({cue["seconds"]}s){f" take {k + 1}" if takes > 1 else ""}...')
            audio = gen(prompt, cue['seconds']) if gen else ace_step(prompt, cue['seconds'], cue.get('bpm'), cue.get('key'))
            if takes > 1:
                tp = os.path.join(OUT, f'{name}_take{k + 1}.mp3')
                open(tp, 'wb').write(audio)
                print(f'  saved {os.path.relpath(tp, ROOT)}')
                continue
            raw = os.path.join(OUT, name + '_full.mp3') if cue.get('split') else path
            open(raw, 'wb').write(audio)
            print(f'  saved {os.path.relpath(raw, ROOT)} ({len(audio) // 1024} KB)')
            if cue.get('split'):
                split_drums(raw, name)
                if not os.path.exists(path):
                    shutil.copy(raw, path)
        if takes > 1:
            print(f'  listen to the takes, then rename the one you like to {name}.mp3')


if __name__ == '__main__':
    main()
