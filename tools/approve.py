"""Promote explicitly reviewed Muse takes and preserve the original frame packs."""
from pathlib import Path
import json,struct,shutil,sys
root=Path(__file__).resolve().parents[1]
stage=root/'review/staged'
old=root/'review/original'
old.mkdir(exist_ok=True)
manifest=root/'tools/approved.json'
approved=json.loads(manifest.read_text()) if manifest.exists() else {}
cuts=json.loads((root/'tools/cuts.json').read_text())
for name in sys.argv[1:]:
    assert name in cuts
    stats=json.loads((stage/(name+'.json')).read_text())
    src=stage/(name+'.frames')
    dest=root/'clips'/src.name
    assert stats['state']==name and stats['frames']==struct.unpack('<I',src.read_bytes()[:4])[0]
    if not (old/src.name).exists():
        shutil.copy2(dest,old/src.name)
    shutil.copy2(src,dest)
    approved[name]=stats['frames']
manifest.write_text(json.dumps(approved,indent=2,sort_keys=True))
print('Approved',len(approved))
