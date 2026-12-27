from pathlib import Path
from PIL import Image,ImageDraw
import struct,io,json
root=Path(__file__).resolve().parents[1]
cuts=json.loads((root/'tools/cuts.json').read_text())
approved=json.loads((root/'tools/approved.json').read_text())
for name in json.loads((root/'tools/tama.json').read_text()):
    cuts[name]=dict(start=0,end=120)
assert len(cuts)==83
out=Image.new('RGB',(1200,21*122),'#353247')
draw=ImageDraw.Draw(out)
def frames(p):
    with p.open('rb') as f:
        for i in range(int.from_bytes(f.read(4),'little')):
            x,y,n=struct.unpack('<HHI',f.read(8))
            data=f.read(n)
            patch=Image.open(io.BytesIO(data))
            patch.load()
            assert x+patch.width<=640 and y+patch.height<=470
            yield (x,y,data),patch
        assert not f.read()
idle=next(frames(root/'clips/RestPose.frames'))[0]
total=0
for i,name in enumerate(sorted(cuts)):
    count=approved.get(name,cuts[name]['end']-cuts[name]['start'])
    indexes=[5,count//2,count-6]
    for j,(info,patch) in enumerate(frames(root/'clips'/(name+'.frames'))):
        total+=1
        if j==0 and name!='Show' or j==count-1 and name not in ('Hide','GoodBye'):
            assert info==idle,(name,j)
        if j in indexes:
            im=Image.new('RGBA',(640,470))
            im.paste(patch,info[:2])
            im=im.crop((146,94,494,442)).resize((98,98))
            x=i%4*300+indexes.index(j)*99
            y=i//4*122
            out.paste(im,(x,y),im)
            draw.text((i%4*300,y+99),name)
    assert j+1==count
print('Decoded',total,'frames and verified every neutral boundary')
(root/'.work').mkdir(exist_ok=True)
out.save(root/'.work/joins.png')
