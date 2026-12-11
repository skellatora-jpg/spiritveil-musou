import json, sys, os, urllib.request
UA={'User-Agent':'spiritveil-build/1.0'}
def get(u): return json.load(urllib.request.urlopen(urllib.request.Request(u,headers=UA)))
def dl(u, p):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    if not os.path.exists(p): open(p,'wb').write(urllib.request.urlopen(urllib.request.Request(u,headers=UA)).read())
    return os.path.getsize(p)
kind, out, res = sys.argv[1], sys.argv[2], sys.argv[3]
for name in sys.argv[4:]:
    f = get('https://api.polyhaven.com/files/' + name); tot = 0
    if kind == 'tex':
        for key, fn in (('Diffuse', 'albedo'), ('nor_gl', 'normal'), ('arm', 'arm')):
            e = f[key][res]['jpg']; tot += dl(e['url'], f'{out}/{name}/{fn}.jpg')
    else:
        g = f['gltf'][res]['gltf']; tot += dl(g['url'], f'{out}/{name}/{name}.gltf')
        for rel, inc in g.get('include', {}).items(): tot += dl(inc['url'], f'{out}/{name}/{rel}')
    print(name, tot // 1024, 'KB')
