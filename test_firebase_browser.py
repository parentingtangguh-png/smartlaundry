from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).parent/'staging/firebase'
with sync_playwright() as p:
    b=p.chromium.launch(headless=True,executable_path='/usr/bin/chromium',args=['--no-sandbox'])
    page=b.new_page(viewport={'width':400,'height':800})
    errs=[]
    page.on('pageerror',lambda e:errs.append(str(e)))
    page.set_content('<!doctype html><html><head><title>Bilas POS Realtime</title></head><body><div id="app"></div><div id="modal-root"></div><div id="toast-root"></div><div id="cloud-status"></div><div id="firebase-overlay"></div><input id="backup-input" type="file"></body></html>')
    for f in ('firebase-config.js','firebase.js','app.js'):
        page.add_script_tag(content=(root/f).read_text())
    page.wait_for_timeout(100)
    print('CONFIG CHECK:',page.locator('h1').inner_text())
    assert page.get_by_text('Firebase belum dihubungkan').count()==1
    assert not errs,errs
    b.close()
