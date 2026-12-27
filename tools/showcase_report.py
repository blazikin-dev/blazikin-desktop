from pathlib import Path
import csv,itertools,os,struct,shutil
root=Path(__file__).resolve().parents[1]
os.chdir(root)
data=Path(os.environ["TEMP"])/'BlazikinCapture43/live.csv'
record=list(csv.DictReader(data.read_text().splitlines()))
groups=[list(g) for _,g in itertools.groupby(record,lambda r:(r['state'],r['started']))]
results={}
rests=[]
for g,h in zip(groups,groups[1:]):
 first,last=g[0],g[-1]
 state=first['state']
 if state=='Hidden':continue
 with open('clips/'+state+'.frames','rb') as f: count=struct.unpack('<I',f.read(4))[0]
 expected=count/24
 start=int(first['us'])/1e6
 actual=(int(h[0]['started'])-int(first['started']))/1e6
 if h[0]['state']=='Hidden':
  actual=(int(h[0]['us'])-int(first['started']))/1e6
 if state in ['GoodBye','Hide'] and h[0]['state']!='Hidden':
  actual=(int(last['us'])-int(first['started']))/1e6+1/24
 if state=='RestPose' and actual<4.8: continue
 peak=max(float(r['gap_ms']) for r in g)
 if h[0]['state']!='Hidden':peak=max(peak,float(h[0]['prev_gap_ms']))
 late=round(1000*(actual-expected))
 frame_hold=max([(int(b['us'])-int(a['us']))/1000 for a,b in zip(g,g[1:])]+[0])
 row=[state,f'{int(start//60):02d}:{int(start%60):02d}.{int(start*10)%10}',round(expected,3),round(actual,3),late,round(peak,1),len(set(int(r['frame']) for r in g)),count,round(frame_hold,1)]
 if state=='RestPose':rests.append(row)
 results.setdefault(state,row)
headers=['State','Video start','Expected s','Observed s','Overrun ms','Max update gap ms','Distinct frames captured','Source frames','Max time between captures ms']
out=Path('output')
for row in results.values():
 if row[4]>100 or row[5]>100 or row[0] in ('GetTechy','LookUp','GoodBye','Hide'): print(row)
print(len(results),'states',len(rests),'full idle loops',sum(r[5]>100 for r in rests),'idle gaps above 100 ms')
if len(results)==43:
 with (out/'Blazikin-Timing.csv').open('w',newline='') as f:
  w=csv.writer(f);w.writerow(headers);w.writerows(results.values())
 with (out/'Blazikin-Idle-Timing.csv').open('w',newline='') as f:
  w=csv.writer(f);w.writerow(headers);w.writerows(rests)
 shutil.copyfile(data,'.work/showcase-live.csv')
 shutil.copyfile('.work/cycle-labeled.csv','.work/showcase-control.csv')
