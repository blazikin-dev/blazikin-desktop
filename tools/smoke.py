import subprocess,time,urllib.request,json
def call(key,**args):
 body={"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"desktop_"+key,"arguments":args}}
 req=urllib.request.Request("http://127.0.0.1:6519/mcp",json.dumps(body).encode(),{"Content-Type":"application/json"})
 with urllib.request.urlopen(req,timeout=4) as r:
  return json.load(r)
import ctypes as c
from ctypes import wintypes as w
from pathlib import Path
import os,socket
os.chdir(Path(__file__).resolve().parents[1])
user=c.windll.user32
def visible():
    windows=[]
    @c.WINFUNCTYPE(w.BOOL,w.HWND,w.LPARAM)
    def check(hwnd,_):
        pid=w.DWORD()
        user.GetWindowThreadProcessId(hwnd,c.byref(pid))
        if pid.value==p.pid and user.IsWindowVisible(hwnd):
            buf=c.create_unicode_buffer(300)
            user.GetWindowTextW(hwnd,buf,len(buf))
            if 'Blazikin Desktop' in buf.value: windows.append(buf.value)
        return True
    user.EnumWindows(check,0)
    return bool(windows)
def run(key,**args):
    return call(key,**args)['result']['structuredContent']
with socket.socket() as sock:
    assert sock.connect_ex(('127.0.0.1',6519))!=0,'Close running assistant before test'
p=subprocess.Popen(['output/Blazikin Desktop.exe','--quit-after','4200','--log-file',str(Path('.work/smoke.log').resolve()),'--','--care-test'])
try:
    for _ in range(60):
        time.sleep(.2)
        try:
            if run('status'):break
        except (OSError,KeyError): pass
    before=run("status")
    print("before",visible(),before,flush=True)
    assert visible()
    def rpc(method,params):
        data=json.dumps(dict(jsonrpc="2.0",id=99,method=method,params=params)).encode()
        req=urllib.request.Request("http://127.0.0.1:6519/mcp",data,{"Content-Type":"application/json"})
        return json.load(urllib.request.urlopen(req,timeout=5))['result']
    prompts={q['name'] for q in rpc('prompts/list',{})['prompts']}
    for guide in ['desktop_guide','blazikin_caretaker','blazikin_daily','blazikin_play','blazikin_focus']:
        assert guide in prompts,prompts
        assert rpc('prompts/get',{'name':guide,'arguments':{}})['messages']
    print('MCP prompts passed',flush=True)
    states=sum(run('catalog').values(),[])
    assert len(set(states))==83 and "Adopt" in states and "EggHatch" not in states
    for state in states:
        if state in ('Hide','GoodBye'):continue
        assert run('play',state=state)['state']==state,state
    assert run('settings')['interact']
    assert not run('configure',interact=False,pin=False)['interact']
    assert not run('settings')['pin']
    assert run('settings_panel')['interact']==False
    assert run('configure',interact=True,pin=True)['interact']
    assert run('pet_plan')['next']==''
    assert not run('pet_tend')['ok']
    assert not run('pet_status')['adopted']
    assert run('pet_panel')['rank']=='Awaiting adoption'
    for key,clip in [('adopt','Adopt'),('feed','EatChew'),('walk',None),('brush','BrushTeeth'),('nap','Sleeping'),('wake','ExcitedSparkles'),('pause','Sitting'),('resume','HappyPraise')]:
        reply=run('pet_care',action=key)
        assert reply['ok'] and (not clip or reply['clips'][0]==clip),reply
    assert len(run('pet_status')['goals'])==3
    assert run('pet_journal')['events'][0]['by']=='MCP'
    assert run('pet_status')['streak']==1
    assert run('pet_plan',routine='daily')['next']==''
    assert 'error' in run('pet_care',action='wrong')
    print('Pet care passed',flush=True)
    assert run('sequence',states=['Wave','Thinking'])['queue']==['Thinking']
    run("banish")
    assert run("summon")["state"]=="Show"
    assert run("configure",idle=True)["idle"]
    assert run("sequence",states=["LookUpLeft","Wave"])["queue"]==["Wave"]
    deadline=time.monotonic()+8
    while run("status")["state"]=="LookUpLeft" and time.monotonic()<deadline:
        time.sleep(.1)
    assert run("status")["state"]=="Wave"
    run("banish")
    time.sleep(4.1)
    print('banished',visible(),run('status'),flush=True)
    assert not visible() and run('status')['hidden']
    assert 'error' in run('play',state='Wave')
    assert run('pet_tend',routine='companionship').get('ok') in (True,False)
    assert run('status')['hidden']
    run('summon')
    time.sleep(.7)
    print('summoned',visible(),run('status'),flush=True)
    assert visible()
    assert run('say',text='Ready to help',seconds=2)['state']=='Explain'
    run('remind',text='Timer complete',seconds=1)
    time.sleep(1.3)
    assert run('status')['state']=='Alert'
    run('remind',text='Cancelled',seconds=5)
    assert run('cancel')['timer_seconds']==0
    assert run('play',state='GoodBye')['state']=='GoodBye'
    time.sleep(6)
    assert not visible() and run("status")["hidden"]
    run("remind",text="Hidden timer",seconds=1)
    time.sleep(1.5)
    assert visible() and run("status")["state"]=="Alert"
    print('Passed' ,flush=True)
finally:
    if "before" in globals() and p.poll() is None:
        run("configure",idle=before["idle"],pin=before["pin"])
    p.terminate()
    p.wait()
