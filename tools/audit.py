from pathlib import Path
from PIL import Image,ImageDraw
import io,struct,json,zipfile,subprocess,numpy as np
root=Path(__file__).resolve().parents[1]
out=root/'review'
for path in (Path.home()/'Downloads').glob('Greenscreen_Part?of4.zip'):
 with zipfile.ZipFile(path) as z:
  for n in z.namelist():
   if n.endswith('Blazikin_Wave.mp4'):
    master=root/'.work'/'Blazikin_Wave.mp4'
    master.write_bytes(z.read(n))
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',str(master),'-frames:v','1',str(out/'references'/'Blazikin_Neutral.png')],check=True)
def frames(path):
 with path.open('rb') as f:
  for i in range(int.from_bytes(f.read(4),'little')):
   x,y,n=struct.unpack('<HHI',f.read(8));im=Image.new('RGBA',(640,470));im.paste(Image.open(io.BytesIO(f.read(n))),(x,y));yield im
stats={}
for i,p in enumerate(sorted((root/'clips').glob('*.frames'))):
 if i%8==0:
  sheet=Image.new('RGB',(1350,8*124),'#3b3d48');draw=ImageDraw.Draw(sheet)
 y=i%8*124
 seq=list(frames(p));n=len(seq);draw.text((3,y+50),p.stem,'white')
 indexes=[2,5,round(.14*n),round(.24*n),round(.36*n),round(.48*n),round(.60*n),round(.73*n),round(.85*n),n-6,n-3]
 for k,j in enumerate(indexes):
  im=seq[j].crop((110,55,530,475)).resize((110,110));sheet.paste(im,(130+k*110,y),im);draw.text((130+k*110,y+108),str(j))
 a=np.array([np.array(im.resize((160,118)).convert('RGBa'),dtype='int16') for im in seq])
 dif=np.abs(np.diff(a,axis=0)).mean(axis=(1,2,3))
 stats[p.stem]=dict(frames=n,peak=int(dif.argmax())+1,delta=round(float(dif.max()),2),head=round(float(dif[:5].max()),2),tail=round(float(dif[-5:].max()),2),blank=[j for j,f in enumerate(seq) if not f.getbbox()])
 if i%8==7 or i==42:sheet.save(out/f'check{i//8}.jpg',quality=94)
(out/'metrics.json').write_text(json.dumps(stats,indent=2))
