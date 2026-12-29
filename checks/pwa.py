from playwright.sync_api import sync_playwright
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import threading, sys, pathlib
from functools import partial
root = pathlib.Path(sys.argv[1]).resolve()
notice = "We pay the biller directly. We never send money to individuals."
class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args): pass
    def end_headers(self):
        # Apply the private demo's Netlify response headers on localhost.
        for line in (root / '_headers').read_text().splitlines():
            if line.startswith('  '):
                name, value = line.strip().split(': ',1)
                self.send_header(name,value)
        super().end_headers()
with ThreadingHTTPServer(('127.0.0.1',0),partial(Quiet,directory=root)) as server, sync_playwright() as pw:
    threading.Thread(target=server.serve_forever,daemon=True).start()
    theme=sys.argv[2] if len(sys.argv)>2 else 'light'
    b=pw.chromium.launch_persistent_context('',executable_path='/usr/bin/chromium',viewport={'width':360,'height':640},is_mobile=True,has_touch=True,color_scheme=theme)
    p=b.pages[0]
    print(p.evaluate('navigator.userAgent'),root,theme)
    p.set_default_timeout(5500)
    errors=[]
    p.on('pageerror',lambda e:errors.append(str(e)))
    p.route('**/*', lambda r: r.continue_() if r.request.url.startswith('http://127.0.0.1:') else r.abort())
    p.goto(f'http://127.0.0.1:{server.server_port}/')
    def report(step):
        p.wait_for_timeout(350)
        print(step,p.evaluate("document.documentElement.scrollWidth"),'px, notice:',notice in p.locator('body').inner_text(),'errors',errors)
        p.screenshot(path=f"checks/{root.name}-{theme}-{step}.png")
    def wait_js(expression, timeout=12500):
        for _ in range(timeout//250):
            if p.evaluate(expression): return
            p.wait_for_timeout(250)
        raise AssertionError((expression,errors))
    wait_js('navigator.serviceWorker.controller !== null')
    cdp=p.context.new_cdp_session(p)
    cdp.send('Page.enable')
    m=cdp.send('Page.getAppManifest')
    print('manifest errors',m['errors'])
    assert not m['errors']
    print('Installability:', cdp.send('Page.getInstallabilityErrors'))
    print('cache:',p.evaluate("caches.keys().then(async keys=>Promise.all(keys.map(async k=>(await (await caches.open(k)).keys()).map(req=>req.url))))"))
    if p.locator('[aria-label="Dismiss install message"]').is_visible():
        p.locator('[aria-label="Dismiss install message"]').click()
    report('landing')
    print('Manifest:',p.locator('link[rel=manifest]').count(),'SW registrations:',p.evaluate('navigator.serviceWorker.getRegistrations().then(r=>r.length)'))
    p.locator('[onclick="demo()"]').first.click()
    p.locator('#ob.show [onclick="obx()"]').click()
    report('discover')
    assert p.evaluate('''() => draftLevel({cat:"Hospital", lv:"Normal"})==="Emergency" &&
      draftLevel({cat:"Rent",pt:"Eviction notice"})==="Emergency" &&
      draftLevel({cat:"Water",dt:Date.now()+47*36e5})==="Emergency"''')
    assert p.evaluate('feed().every(b=>b.trust>=S.rules.thr)')
    assert not cdp.send('Page.getInstallabilityErrors')['installabilityErrors']
    p.locator('button[aria-label=Sponsor]').click()
    p.locator('#pbtn').wait_for()
    report('checkout')
    assert notice in p.locator('body').inner_text()
    p.get_by_role('button',name='Custom').click()
    p.locator('input[placeholder^="Amount in ₦"]').fill('1000')
    print('Fees:',p.locator('#sum').inner_text())
    assert '₦1,020' in p.locator('#sum').inner_text()
    p.locator('#pbtn').click()
    p.locator('#ok.show').wait_for()
    report('receipt')
    assert notice in p.locator('#ok').inner_text()
    print(p.locator('#ok').inner_text())
    for state in ['sent','proc','conf']:
        wait_js(f"S.rec[0].cs==='{state}'", timeout=9500)
        print(state)
    report('confirmed')
    p.context.set_offline(True)
    response=p.reload(wait_until='domcontentloaded')
    assert response.from_service_worker
    p.locator('button[aria-label=Sponsor]').wait_for()
    report('offline')
    assert p.evaluate("JSON.parse(localStorage.ap4).rec[0].cs")=='conf'
    print('persisted:',p.evaluate("JSON.parse(localStorage.ap4).rec[0].cs"))
    assert not errors, errors
    b.close()
    server.shutdown()
