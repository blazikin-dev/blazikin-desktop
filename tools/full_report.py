"""Summarize in-app timing for the full desktop and pet capture."""
from pathlib import Path
import csv,itertools,os,shutil,json,struct,sys
os.chdir(Path(__file__).resolve().parents[1])
data=Path('.work/full83/live.csv')
groups=[list(g) for _,g in itertools.groupby(csv.DictReader(data.read_text().splitlines()),lambda r:r['block'])]
seen=[]
results=[]
for g,h in zip(groups,groups[1:]):
 a=g[0]
 s=a['state']
 kind='Chapter'
 if s not in seen:seen.append(s)
 else:
  assert s in ['Show','RestPose']
  kind='Re-entry' if s=='Show' else 'Idle'
 t=int(a['started'])/1e6
 duration=(int(h[0]['started'])-int(a['started']))/1000
 gap=float(h[0]['prev_gap_ms'])
 holds=[(int(y['us'])-int(x['us']))/1000 for x,y in zip(g,g[1:])]
 with open('clips/'+('Wave' if s=='Adopt' else s)+'.frames','rb') as f: frames=struct.unpack('<I',f.read(4))[0]
 r=[len(seen),s,f'{int(t//60):02d}:{t%60:06.3f}',round(frames/24,4),round(duration/1000,4),round(duration-frames/0.024,1),round(gap,1),len(set(z['frame'] for z in g)),frames,round(max(holds or [0]),1),kind]
 results.append(r)
 if gap>100 or r[9]>100 or r[5]>100:print(r)
if results:print(len(seen),'states',len(results),'segments. Max overrun, update gap, capture gap (ms)',*[max(row[i] for row in results) for i in [5,6,9]])
if len(results)==166:
 assert len(seen)==83 and seen[43]=='Adopt' and 'EggHatch' not in seen
 assert sum(r[1]=='RestPose' for r in results)==82
 assert all(results[i+1][1]==('Show' if r[1] in ('GoodBye','Hide') else 'RestPose') for i,r in enumerate(results) if r[1]!='RestPose')
 with open('output/Blazikin-Full-Timing.csv','w',newline='') as f:
  w=csv.writer(f)
  w.writerow(['Chapter','State','Start','Expected s','Observed s','Overrun ms','Max update gap ms','Distinct frames captured','Source frames','Max capture gap ms','Type'])
  w.writerows(results)
 shutil.copyfile(data,'.work/full-live.csv')
 for idle in [False,True]:
  rows=[x for x in results if (x[1]=='RestPose')==idle]
  print('Idle' if idle else 'Actions with re-entries',sum(x[7] for x in rows),'of',sum(x[8] for x in rows),'frames. Max duration error (ms)',max(abs(x[5]) for x in rows))
