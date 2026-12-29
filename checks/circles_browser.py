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
    p.evaluate('S.accts[0].bio={nin:"11111111111",bvn:"22222222222",idn:"DEMO"};save();localStorage.bs3=localStorage.ap4')
    p.reload()
    assert p.evaluate("!('nin' in S.accts[0].bio)&& !('bvn' in JSON.parse(localStorage.ap4).accts[0].bio)&& !('idn' in S.accts[0].bio) && !('nin' in JSON.parse(localStorage.bs3).accts[0].bio)")
    p.set_default_timeout(11000)
    if theme=='dark':
        p.evaluate('S.ts=2;S.ax.hc=1;S.ax.rm=1;applyAx();render()')
    d=p.locator('#circleDialog')
    def press(label):
        d.get_by_role('button',name=label,exact=True).click()
    def check(step):
        report(step)
        assert notice in d.inner_text()
        assert d.evaluate("d=>d.scrollWidth<=d.clientWidth && [...d.querySelectorAll('button,input')].every(x=>x.getBoundingClientRect().height>=48 && x.getBoundingClientRect().width>=48)")
        assert not errors,errors
    def state():
        return p.evaluate("circleCall('read').groups[0]")
    p.locator('nav button').last.click()
    p.locator('button.circleBtn').first.click()
    check('circle-create')
    p.keyboard.press('Tab')
    assert d.evaluate('d=>d.contains(document.activeElement) && document.activeElement.matches(":focus-visible")')
    d.locator('[name=name]').fill('Lagos Friends')
    d.locator('[name=budget]').fill('5,000')
    press('Create circle')
    check('circle-balance')
    p.evaluate("S.ts=1;applyAx()")
    check('circle-115')
    p.evaluate("S.ts="+('2' if theme=='dark' else '0')+";applyAx()")
    d.locator('[name=contact]').fill('member@almajiripro.ng')
    press('Add member')
    assert state()['members']['demo-member']==False
    press('Allow spending')
    assert state()['members']['demo-member']==True
    check('circle-members')
    press('Choose a bill')
    personal=p.evaluate('S.rec.length')
    def checkout(timeout):
        p.locator('button[aria-label=Sponsor]').click()
        sel=p.locator('#circlePicker')
        sel.select_option(index=1)
        assert notice in p.locator('#ov').inner_text()
        p.get_by_role('button',name='Custom').click()
        inp=p.locator('input[placeholder^="Amount in ₦"]')
        inp.fill('6000')
        assert p.locator('#pbtn').is_disabled()
        inp.fill('1000')
        if timeout:
            p.get_by_label('Demo: biller never confirms').check()
        print('Checkout',p.locator('#ov').inner_text())
        assert p.locator('#pbtn').is_enabled()
        p.locator('#pbtn').click()
        d.locator('.receipt').first.wait_for()
        assert 'member@' not in d.inner_text()
        assert p.evaluate("!document.querySelector('#circleDialog').innerText.includes(bill().num)")
        assert p.evaluate('S.rec.length')==personal
        assert p.evaluate("circleCheckout('pay').changes.length") == 0
        assert state()['reserved']==1020
        check('circle-held' if timeout else 'circle-sent')
    checkout(False)
    wait_js("circleCall('read').groups[0].spent===1020",timeout=16000)
    assert state()['available']==3980
    check('circle-confirmed')
    press('Choose a bill')
    checkout(True)
    wait_js("circleCall('read').groups[0].payments[0].status==='unconfirmed'",timeout=30000)
    assert state()['available']==2960
    assert p.evaluate("vPy().includes('Circle review')")
    press('Request refund')
    assert state()['reserved']==1020
    wait_js("circleCall('read').groups[0].refunded===1020",timeout=10000)
    assert state()['available']==3980 and len(state()['payments'])==2
    check('circle-refunded')
    press('Done')
    p.context.set_offline(True)
    response=p.reload(wait_until='domcontentloaded')
    assert response.from_service_worker
    p.locator('nav button').last.click()
    p.locator('button.circleBtn').first.click()
    d.get_by_text('Lagos Friends',exact=False).first.click()
    check('circle-offline')
    assert state()['available']==3980 and state()['refunded']==1020
    for lang in ['pcm','ig','ha','yo']:
        p.evaluate("l=>{S.lang=l;openCircles(S.circles[0].id)}",lang)
        assert notice in d.inner_text()
        assert d.evaluate("d=>d.scrollWidth<=d.clientWidth")
        assert p.evaluate("circleCall('read').words.Available!=='Available'")
    p.evaluate("S.lang='en';openCircles(S.circles[0].id)")
    press('Stop spending')
    press('Done')
    p.evaluate("enter(S.accts.find(a=>a.id==='demo-member'))")
    assert not state()['canSpend'] and not state()['owns']
    assert p.evaluate("!!circleCall('budget',{id:S.circles[0].id,budget:9999}).error")
    p.evaluate("openCircles(S.circles[0].id)")
    check('circle-viewer')
    assert not d.get_by_text('Choose a bill').count()
    assert not d.get_by_text('Change budget').count()
    assert not errors,errors
    print('PASS. One confirmed, one returned, ₦3,980 left. Duplicate replay, privacy, permission and offline checks passed.')
    b.close()
    server.shutdown()
