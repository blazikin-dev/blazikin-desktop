"""Compose timestamped transparent Blazium window captures without retiming them."""
from pathlib import Path
import os,sys,subprocess,time,csv,json
import numpy as np
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
os.chdir(root)
cap=Path(os.environ["TEMP"])/"BlazikinCapture43"
data=cap/'live.csv'
log=Path('.work/cycle-labeled.log')
def font(size,face='seguisb'):
 return ImageFont.truetype('C:/Windows/Fonts/'+face+'.ttf',size)
title=font(31,'segoeuib');body=font(21); small=font(18,'consolab'); mono=font(22,'consolab')
ivory='#fff4e6';orange='#ffad64';cool='#a8b6cc'
y,x=np.mgrid[:720,:1280]
r=np.exp(-((x-640)**2/370**2+(y-355)**2/320**2))
a=np.exp(-((x-650)**2/320**2+(y-500)**2/200**2))
bg=Image.fromarray(np.uint8(np.stack([15+29*r+20*a,21+26*r+6*a,36+35*r+5*a],axis=-1)))
d=ImageDraw.Draw(bg)
for i in range(32,1280,32):
 for j in range(112,595,32):
  if abs(i-640)>340:d.ellipse((i,j,i+2,j+2),fill='#2e394e')
# Fox mark
d.polygon([(52,34),(66,42),(76,42),(90,34),(88,56),(71,68),(54,56)],fill=orange)
d.polygon([(53,50),(64,54),(71,62),(78,54),(89,50),(87,58),(71,69),(55,58)],fill=ivory)
d.polygon([(67,60),(75,60),(71,65)],fill='#261d24')
d.text((105,48),'Blazikin',font=title,anchor='lm',fill=ivory)
d.line((252,39,252,62),fill='#53607a',width=2)
d.text((274,50),'Desktop Assistant',font=body,fill=cool,anchor='lm')
d.text((1226,51),'NORMAL SPEED   /   24 FPS',font=small,fill=cool,anchor='rm')
d.line((54,92,1225,92),fill='#344057')
def page(n):
 im=bg.copy();d=ImageDraw.Draw(im)
 text=next(s for end,s in [(8,'Introduction'),(18,'Office tasks'),(21,'Special effects'),(29,'Idle motions'),(33,'Gestures'),(41,'Glances'),(43,'Farewell')] if n<=end)
 d.text((54,625),f'{n:02d} / 43',font=mono,fill=orange,anchor='lm')
 d.text((174,623),text,font=body,fill=ivory,anchor='lm')
 for i in range(43):
  l=54+round(i*1176/43)
  d.rounded_rectangle((l,658,l+22,664),radius=3,fill=orange if i<n else '#3c495f')
 return im
def render(p,idx,sec):
 im=p.copy()
 if idx:
  layer=Image.open(cap/f'{idx}.png')
  layer=layer.resize((768,564),Image.Resampling.LANCZOS)
  im.paste(layer,(256,68),layer)
 ImageDraw.Draw(im).text((1225,625),f'{sec//60:02d}:{sec%60:02d}',font=mono,fill=cool,anchor='rm')
 return im
if 'sample' in sys.argv:
 render(page(3),300,12).save('.work/showcase-sample.png')
 sys.exit()
resume=int(sys.argv[1]) if len(sys.argv)>1 else 0
video=cap/('tail.mp4' if resume else 'demo.mp4')
proc=subprocess.Popen(['ffmpeg','-nostdin','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','1280x720','-r','24','-i','-','-an','-c:v','libx264','-threads','3','-preset','veryfast','-crf','16','-pix_fmt','yuv420p','-g','48',str(video)],stdin=subprocess.PIPE)
seen=[];chapters=[];rows_done=0;frame=0;idx=0;panel=page(1)
def emit(until):
 global frame
 while frame/24 < until:
  if frame>=resume: proc.stdin.write(render(panel,idx,frame//24).tobytes())
  frame+=1
try:
 while True:
  done='Complete' in log.read_text()
  rows=list(csv.DictReader(data.read_text().splitlines()))
  end=len(rows) if done else len(rows)-1
  for row in rows[rows_done:end]:
   ts=int(row['us'])/1e6
   emit(ts-1/48)
   state=row['state']
   if state not in seen and state!='Hidden':
    seen.append(state);panel=page(len(seen));chapters.append((frame,state))
    print(len(seen),state,frame,flush=True)
   idx=int(row['index']);rows_done+=1
  if done:
   emit(ts+1/24)
   break
  time.sleep(1)
finally:
 proc.stdin.close()
 assert proc.wait()==0
assert len(seen)==43,seen
meta=cap/'chapters.txt'
with meta.open('w') as f:
 print(';FFMETADATA1\ntitle=Blazikin Desktop Assistant | 43 animations',file=f)
 for (start,name),(stop,_) in zip(chapters,chapters[1:]+[(frame,'')]):
  print(f'[CHAPTER]\nTIMEBASE=1/24\nSTART={start}\nEND={stop}\ntitle={name}',file=f)
if resume:
 concat=cap/'join.txt'
 concat.write_text("file 'demo.mp4'\nfile 'tail.mp4'\n")
 video=cap/'joined.mp4'
 subprocess.run(['ffmpeg','-y','-loglevel','error','-f','concat','-i',str(concat),'-c','copy',str(video)],check=True)
subprocess.run(['ffmpeg','-y','-loglevel','error','-i',str(video),'-i',str(meta),'-map_metadata','1','-map_chapters','1','-c','copy','-movflags','+faststart','output/Blazikin-Showcase.mp4'],check=True)
print(frame,'frames written',flush=True)
