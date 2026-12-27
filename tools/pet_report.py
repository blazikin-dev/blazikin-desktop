from pathlib import Path
import csv,itertools,os,shutil,json
os.chdir(Path(__file__).resolve().parents[1])
cap=Path(os.environ["TEMP"])/'BlazikinPetDemo40'
data=cap/'live.csv'
groups=[list(g) for _,g in itertools.groupby(csv.DictReader(data.read_text().splitlines()),lambda r:r['block'])]
results=[]
for g,h in zip(groups,groups[1:]):
 a=g[0]
 s=a['state']
 t=int(a['started'])/1e6
 duration=(int(h[0]['started'])-int(a['started']))/1000
 gap=float(h[0]['prev_gap_ms'])
 holds=[(int(y['us'])-int(x['us']))/1e3 for x,y in zip(g,g[1:])]
 r=[(int(a['block'])+1)//2,s,f'{int(t//60):02d}:{t%60:06.3f}',5,round(duration/1000,4),round(duration-5000,1),round(gap,1),len(set(z['frame'] for z in g)),round(max(holds or [0]),1)]
 results.append(r)
 if gap>100 or r[-1]>100 or r[5]>100:print(r)
if results:print(len(results),'segments. Max overrun, update gap, capture gap (ms)',*[max(row[i] for row in results) for i in [5,6,8]])
if len(results)==80:
 assert {x[1] for x in results[::2]} in [set(json.loads(Path('tools/tama.json').read_text())),(set(json.loads(Path('tools/tama.json').read_text()))-{'EggHatch'})|{'Adopt'}]
 assert all(x[1]=='RestPose' for x in results[1::2])
 with open('output/Blazikin-Pet-Timing.csv','w',newline='') as f:
  w=csv.writer(f)
  w.writerow(['Chapter','State','Start','Expected s','Observed s','Overrun ms','Max update gap ms','Distinct frames of 120','Max capture gap ms'])
  w.writerows(results)
 shutil.copyfile(data,'.work/pet-live.csv')
 for rows in (results[::2],results[1::2]):
  print('Range',min(x[4] for x in rows),max(x[4] for x in rows),'missed frames',sum(120-x[7] for x in rows))
