"""Check supplied batches against the master, including both corrected takes."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib,json,zipfile,shutil,re
import stage_muse as m
downloads=Path.home()/'Downloads'
master=downloads/'Blazikin_Tama_Master_40.zip'
folder=m.review/'tama'
folder.mkdir(exist_ok=True)
def read(p):
    with zipfile.ZipFile(p) as z:
        assert z.testzip() is None
        for name in z.namelist():
            if re.fullmatch(r'Blazikin_[A-Za-z0-9]+\.mp4',name):
                yield name[9:-4],z.read(name)
parts={}
for key in ['Core','Core2','Connect','Connect2','Modern','Modern2','Final','Retakes']:
    for name,data in read(downloads/f'Blazikin_Tama{key}_v2.zip'):
        parts[name]=hashlib.sha256(data).hexdigest()
assert len(parts)==40 and not set(parts).intersection(m.cuts)
files=[]
for name,data in read(master):
    assert hashlib.sha256(data).hexdigest()==parts[name],name
    path=folder/(name+'.mp4')
    path.write_bytes(data)
    files.append(path)
assert len(set(files))==40
m.cuts.update(parts)
def pack(path):
    m.ingest(path)
    info=json.loads((m.stage/(path.stem+'.json')).read_text())
    assert info['frames']==120 and max(abs(a-b) for a,b in zip(info['start'],info['end']))<=2 and info['resolution']==[1280,720],info
    shutil.copy2(m.stage/(path.stem+'.frames'),m.root/'clips')
with ThreadPoolExecutor(3) as pool:
    list(pool.map(pack,files))
(m.root/'tools/tama.json').write_text(json.dumps(parts,indent=2,sort_keys=True))
