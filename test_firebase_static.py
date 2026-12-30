"""Smoke check staging; does NOT replace Firebase RTDB emulator security tests."""
from pathlib import Path
import json, subprocess
root=Path(__file__).parent
index=(root/'staging/firebase/index.html').read_text()
app=(root/'staging/firebase/app.js').read_text()
bridge=(root/'staging/firebase/firebase.js').read_text()
conf=(root/'staging/firebase/firebase-config.js').read_text()
rules=json.loads((root/'firebase/database.rules.json').read_text())['rules']
assert 'Realtime' in index and 'firebase.js' in index and 'firebase-config.js' in index
assert 'supabase' not in bridge.lower() and 'signInWithPopup' in bridge and 'GoogleAuthProvider' in bridge
assert 'signInAnonymously' not in bridge and 'signedInGoogle' in bridge
assert 'onAuthStateChanged' in bridge and 'onValue' in bridge and 'signOut' in bridge
assert 'serverTimestamp' in bridge and 'state.fb.update' in bridge
assert 'state.fb.set' in bridge and 'showTeam' in bridge
assert 'createdByName' in app and 'updatedByName' in app and 'cloud-team' in app and 'cloud-logout' in app
assert 'sb_publishable_' not in conf
# Cloud version must fail closed: no persistent browser storage for business transactions.
assert "const cloud=window.BILAS_CLOUD_BRIDGE" in app
assert "if(!cloud){" in app and "return;" in app
assert "let db=blank()" in app and "cloud.commit(db)" in app
assert 'localStorage' not in app and "const seed=" not in app and "const load=" not in app
assert "Data transaksi utama disimpan di Firebase Realtime Database" in app
assert rules['.read'] is False and rules['.write'] is False
assert "google.com" in rules['data']['.read'] and "email_verified" in rules['data']['.read']
assert "root.child('requests')" in rules['staff']['$uid']['.validate'] and "newData.child('email')" in rules['staff']['$uid']['.validate']
assert "auth.token.email" in rules['requests']['$uid']['.validate']
assert rules['data']['orders']['$id']['.validate']
assert "auth.uid" in rules['data']['orders']['$id']['.validate']
assert rules['data']['orders']['$id']['.write'] is False
assert "newData.child('entity').val() !== 'orders'" in rules['activity']['$eventId']['.write']
assert "window.SMART_LAUNDRY_BACKEND_URL" in bridge and "applyOrderChange" in bridge
assert "user.getIdToken()" in bridge and "fetch(endpoint" in bridge
assert "firebase-functions.js" not in bridge
assert "state.callables[name]" in bridge
assert "root.child('staff')" in rules['staff']['$uid']['.write']
assert 'owner' in rules['data']['settings']['.write']
# An employee needs operational data but must not read owner-only expenses
# (hiding the menu alone is not an access-control boundary).
assert "role').val() === 'owner'" in rules['data']['.read']
assert "role').val() === 'owner'" in rules['data']['expenses']['.read']
for kind in ('orders','customers','services','settings'):
    assert "active').val() === true" in rules['data'][kind]['.read']
assert "['data/orders','data/customers','data/services','data/settings']" in bridge
assert "state.fb.get(state.fb.ref(state.db,'data/'+kind))" in bridge
assert 'numChildren()' not in json.dumps(rules)

for file in (root/'staging/firebase/app.js',root/'staging/firebase/firebase.js',root/'staging/firebase/firebase-config.js'):
    subprocess.check_call(['node','--check',str(file)])
print('Static staging checks passed (NOT a Firebase integration/security test).')
