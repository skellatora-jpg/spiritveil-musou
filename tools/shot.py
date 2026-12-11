import asyncio, sys, json
from playwright.async_api import async_playwright
async def main():
    url = sys.argv[1]; out = sys.argv[2]; wait = float(sys.argv[3]) if len(sys.argv)>3 else 4
    js = sys.argv[4] if len(sys.argv)>4 else None
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required'])
        pg = await b.new_page(viewport={'width':1280,'height':720})
        logs=[]
        pg.on('console', lambda m: logs.append(f'[{m.type}] {m.text}'))
        pg.on('pageerror', lambda e: logs.append(f'[pageerror] {e}'))
        await pg.goto(url)
        await pg.wait_for_timeout(int(wait*1000))
        if js:
            for step in js.split(';;'):
                if step.startswith('WAIT'): await pg.wait_for_timeout(int(float(step[4:])*1000))
                else:
                    r = await pg.evaluate(step)
                    if r is not None: logs.append('[eval] '+str(r)[:800])
        await pg.screenshot(path=out)
        for l in logs[-40:]: print(l)
        await b.close()
asyncio.run(main())
