"""Render the real public pages offline. All API and captcha responses are fixtures."""
import json, os, pathlib
from urllib.parse import urlparse
from playwright.sync_api import sync_playwright

if not __debug__:
    raise SystemExit('Assertions required')
dist = pathlib.Path(__file__).resolve().parents[1] / 'dist'
code = '11111111-1111-4111-8111-111111111111'
config = dict(name='Café de la Plaza', privacy_url='https://example.test/privacy',
              captcha_site_key='fixture', advance_days=30, duration_minutes=90, consent_version='v1')
def notice(purpose):
    return dict(code=code,purpose=purpose,restaurant=config['name'],url=config['privacy_url'],
                version='v1',text='He leído la política de privacidad de este restaurante y acepto el uso indicado.')
headers = {'Access-Control-Allow-Origin': '*','Access-Control-Allow-Headers': 'content-type, apikey',
           'Access-Control-Allow-Methods': 'POST, OPTIONS'}

def check(browser, engine, width):
    page = browser.new_page(viewport={'width':width,'height':850}, has_touch=True,
                            locale='es-CL', timezone_id='America/Santiago', service_workers='block')
    page.set_default_timeout(6000)
    calls, errors = [], []
    public = False
    page.on('pageerror', lambda e: errors.append(e.name))
    def respond(route):
        req = route.request
        url = urlparse(req.url)
        if url.hostname == 'turnia.test':
            path = (dist / url.path.lstrip('/')).resolve()
            if path.is_relative_to(dist) and path.is_file():
                return route.fulfill(path=path)
        if url.hostname == 'challenges.cloudflare.com':
            return route.fulfill(content_type='text/javascript', body="""
                window.turnstile={render(id,p){p.callback('fixture');return p},
                                  reset(p){p.callback('fixture')},remove(){}};""")
        if url.hostname and url.hostname.endswith('.supabase.co'):
            if req.method == 'OPTIONS':
                return route.fulfill(headers=headers,body='')
            assert req.method == 'POST'
            body = req.post_data_json
            key = url.path.split('/')[-1]
            calls.append((key,body))
            items = [dict(id=str(i),name=n,available=bool(i),price=9900,description='Especial de la casa')
                     for i,n in enumerate(['Ravioles','Risotto'])]
            if key == 'turnia_public_menu':
                data = dict(name=config['name'], categories=[dict(id='c1',name='Platos de fondo',items=items)])
            elif key == 'turnia_marketing_config':
                data = dict(config,notice=notice('marketing')) if public else None
            elif key == 'turnia_booking_link_for_menu':
                data = code if public else None
            elif key == 'turnia-booking-guest':
                data = {'config':dict(config,notice=notice('booking')),'slots':dict(slots=[body.get('date','')+'T19:00']*2),
                        'request':dict(received=True,confirmed=False)}[body['action']]
            else:
                raise AssertionError(key)
            return route.fulfill(headers=headers,content_type='application/json',body=json.dumps(data))
        return route.abort()
    page.route('**/*',respond)
    def layout(view):
        size = page.evaluate('document.documentElement.scrollWidth')
        assert size <= width, (engine,width,view,size)
        assert not errors, (engine,width,errors)
    try:
        page.goto('https://turnia.test/carta.html?c='+code)
        page.locator('.menu-dish').first.wait_for()
        page.tap('#availableOnly')
        assert page.locator('.menu-dish').count()==1
        assert page.is_hidden('#marketingClub') and page.is_hidden('#marketingReopen')
        assert page.is_hidden('#menuBookingAnchor')
        assert sorted(k for k,_ in calls)==['turnia_booking_link_for_menu','turnia_marketing_config','turnia_public_menu']
        layout('internal')
        public = True
        page.reload()
        page.locator('#marketingSkip').wait_for()
        assert not page.is_checked('#marketingConsent')
        layout('club')
        page.check('#marketingConsent')
        page.reload()
        page.locator('#marketingSkip').wait_for()
        assert not page.is_checked('#marketingConsent'), (engine,'restored marketing consent')
        assert not page.is_checked('#availableOnly'), (engine,'restored availability')
        page.tap('#marketingSkip')
        page.tap('#availableOnly')
        assert page.locator('.menu-dish').count()==1
        layout('menu')
        page.tap('#menuClear')
        assert page.locator('.menu-dish').count()==2
        assert all(k!='turnia-marketing-signup' for k,_ in calls)
        page.tap('#menuBookingAnchor')
        page.tap('#bookingGuestSearch button[type=submit]')
        page.locator('#bookingReview').wait_for()
        assert '90 min' in page.inner_text('#bookingReview')
        assert page.locator('select[name=start] option').count()==1
        layout('booking')
        assert not page.is_checked('input[name=privacy]')
        page.check('input[name=privacy]')
        page.reload()
        page.tap('#bookingGuestSearch button[type=submit]')
        page.locator('#bookingReview').wait_for()
        assert not page.is_checked('input[name=privacy]')
        page.fill('input[name=name]','Visita QA')
        page.fill('input[name=email]','visit@example.test')
        page.check('input[name=privacy]')
        page.tap('#bookingGuestRequest button[type=submit]')
        page.locator('#bookingGuestResend').wait_for()
        assert 'espera la confirmación' in page.inner_text('#bookingGuestNotice')
        requested = [b for _,b in calls if b.get('action')=='request']
        assert len(requested)==1 and requested[0]['privacy_ack'] and 'consent' not in requested[0]
        assert requested[0]['notice']==notice('booking')
        layout('sent')
        print('PASS',engine,browser.version,width,flush=True)
    finally:
        page.close()

with sync_playwright() as pw:
    for kind in [pw.webkit,pw.firefox,pw.chromium]:
        executable = os.getenv('TURNIA_'+kind.name.upper()+'_PATH') or kind.executable_path
        browser = kind.launch(executable_path=executable,headless=True)
        try:
            for width in [320,360,390,768,1440]:
                check(browser,kind.name,width)
        finally:
            browser.close()
