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
assert 'supabase' not in bridge.lower() and 'signInAnonymously' in bridge
assert 'authStateReady' in bridge and 'onValue' in bridge
assert 'serverTimestamp' in bridge and 'state.fb.update' in bridge
assert 'state.fb.set' in bridge and 'showTeam' in bridge
assert 'createdByName' in app and 'updatedByName' in app and 'cloud-team' in app
assert 'sb_publishable_' not in conf
assert rules['.read'] is False and rules['.write'] is False
assert rules['data']['orders']['$id']['.validate']
assert "auth.uid" in rules['data']['orders']['$id']['.validate']
assert "root.child('staff')" in rules['data']['orders']['$id']['.write']
assert "root.child('staff')" in rules['staff']['$uid']['.write']
assert 'owner' in rules['data']['settings']['.write']
for file in (root/'staging/firebase/app.js',root/'staging/firebase/firebase.js',root/'staging/firebase/firebase-config.js'):
    subprocess.check_call(['node','--check',str(file)])
print('Static staging checks passed (NOT a Firebase integration/security test).')
