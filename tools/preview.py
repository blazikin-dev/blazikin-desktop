"""Preview each animation between complete forward-facing rest loops."""
import time,urllib.request,json,sys
from pathlib import Path
logfile=Path(__file__).resolve().parents[1]/('.work/selected.log' if sys.argv[1:] else '.work/cycle-labeled.log')
logfile.parent.mkdir(exist_ok=True)
logfile.write_text('')
trace=logfile.with_suffix('.csv')
trace.write_text("seconds,wall,request_ms,command,state,frame,previous_state,previous_duration_ms,previous_max_gap_ms,max_gap_ms\n")
start=time.perf_counter()
def call(key,**args):
 t=time.perf_counter()
 body={"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"desktop_"+key,"arguments":args}}
 req=urllib.request.Request("http://127.0.0.1:6519/mcp",json.dumps(body).encode(),{"Content-Type":"application/json"})
 with urllib.request.urlopen(req,timeout=4) as r:
  reply=json.load(r)
 end=time.perf_counter()
 status=reply.get("result",{}).get("structuredContent",{})
 with trace.open('a') as f:
  print(f"{end-start:.4f},{time.time():.4f},{1000*(end-t):.2f},{key},{status.get('state','')},{status.get('frame','')},{status.get('previous_state','')},{status.get('previous_duration_ms','')},{status.get('previous_max_gap_ms','')},{status.get('max_gap_ms','')}",file=f)
 return reply
def run(key,**args):
    r=call(key,**args)['result']['structuredContent']
    if 'error' in r: raise RuntimeError(r)
    return r
groups=run('catalog')
order=['Show','Greeting','Wave','Alert','GetAttention','Explain','Hearing_1']+sum([groups[k] for k in ['Work','Special','Idle','Point','Look']],[])+['GoodBye','Hide']
pets=sum([groups[k] for k in ['Care','Activities','Feelings']],[])
assert set(order+['RestPose']+pets)==set(sum(groups.values(),[])) and len(order)==42 and len(pets)==40
slow = '--half-speed' in sys.argv
selected = [arg for arg in sys.argv[1:] if arg not in ('--half-speed','--pets','--all')]
if '--pets' in sys.argv: selected=pets
if '--all' in sys.argv: selected=order[:-2]+pets+order[-2:]
if selected:
    if not set(selected).issubset(order+pets):
        raise SystemExit('Use animation names from desktop_catalog')
    order=selected
before=run('status')
def log(msg):
    line=time.strftime('%H:%M:%S')+' '+msg
    print(line,flush=True)
    with logfile.open('a') as f: print(line,file=f)
def wait_for(state):
    deadline=time.monotonic()+20
    while time.monotonic()<deadline:
        time.sleep(.13)
        r=run('status')
        if r['state']==state: return r
    raise RuntimeError((state,r))
def rest():
    r=wait_for('RestPose')
    assert r['label']=='RestPose',r
    log('2/43 RestPose' if i==0 and not selected else 'RestPose')
    prev=r['frame']
    for _ in range(120):
        time.sleep(.14)
        r=run('status')
        if r['state']!='RestPose':raise RuntimeError(r)
        if r['frame']<prev: return
        prev=r['frame']
    raise RuntimeError('Idle timeout')
try:
    config=run('configure',idle=False,pin=True,labels=True,half_speed=slow)
    assert config['half_speed']==slow
    for i,state in enumerate(order):
        r=run('summon') if state=='Show' else run('play',state=state)
        assert r['state']==r['label']==state,r
        log(f'{i+1}/{len(order)} {state}' if selected else str(1 if i==0 else i+2)+'/43 '+state)
        if state in ['GoodBye','Hide']:
            wait_for('Hidden')
            time.sleep(.45)
            assert run('summon')['label']=='Show'
            log('Return via Show')
        rest()
    log('Complete')
finally:
    run('configure',idle=before['idle'],half_speed=before['half_speed'],pin=before['pin'],labels=bool(before.get('label')))
