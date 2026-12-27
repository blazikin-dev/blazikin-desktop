"""Build indexed transparent frame packs from the supplied VP9 videos."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import zipfile, subprocess, struct, io, sys, json
from PIL import Image

root = Path(__file__).resolve().parents[1]
downloads = Path(sys.argv[1]) if len(sys.argv)>1 else Path.home()/'Downloads'
source = zipfile.ZipFile(downloads/'Blazikin_Clippy_AlphaVideo_43.zip')
videos = {Path(n).stem.removeprefix('Blazikin_'):n for n in source.namelist() if n.endswith('.webm')}
green = set()
for i in range(1,5):
    with zipfile.ZipFile(downloads/f'Greenscreen_Part{i}of4.zip') as z:
        assert z.testzip() is None
        green.update(Path(n).stem.removeprefix('Blazikin_') for n in z.namelist() if n.endswith('.mp4'))
print('Missing green counterparts',videos.keys()-green,'extra',green-videos.keys(),flush=True)
assert len(videos)==43
(root/'clips').mkdir(exist_ok=True)
from lookup import compose
cuts=json.loads((root/'tools/cuts.json').read_text())
assert set(cuts)==set(videos)==green
size=640*360*4

def decode(name):
    data=subprocess.run(['ffmpeg','-loglevel','error','-threads','2','-c:v','libvpx-vp9','-i','pipe:0','-vf','fps=24,scale=640:360:flags=lanczos','-pix_fmt','rgba','-f','rawvideo','-'],input=source.read(videos[name]),stdout=subprocess.PIPE,check=True).stdout
    assert len(data)%size==0 and len(data)//size>=cuts[name]['end']
    return data

def read(data,i):
    return Image.frombytes('RGBA',(640,360),data[i*size:(i+1)*size])

def fit(reference):
    mask=reference.getchannel('A').point(lambda a:255 if a>=128 else 0)
    l,t,r,b=mask.getbbox()
    left,_,right,_=mask.crop((0,b-10,640,b)).getbbox()
    return 240/(b-t),(left+right)/2,b

def align(im,transform):
    scale,cx,baseline=transform
    out=Image.new('RGBA',(640,470))
    rect=im.getbbox()
    if rect:
        x,y,r,b=rect
        patch=im.crop(rect).resize((max(1,round(scale*(r-x))),max(1,round(scale*(b-y)))),Image.Resampling.LANCZOS)
        out.paste(patch,(round(306+(x-cx)*scale),round(406+(y-baseline)*scale)))
    return out


# Wave has a straight-on blink before the arm lifts. Use that for the
# entire neutral loop, including every entry and recovery frame.
wave=decode('Wave')
rest=read(wave,0)
blink=[align(read(wave,i),fit(rest)) for i in range(22)]
idle=align(rest,fit(rest))
rest.crop(rest.getbbox()).resize((128,192)).crop((0,0,128,128)).save(root/'icon.png')

approved=json.loads((root/'tools/approved.json').read_text())

def convert(name):
    if name in approved:
        from stage_muse import ingest, stage
        from shutil import copyfile
        ingest(root/'review/incoming'/(name+'.mp4'))
        copyfile(stage/(name+'.frames'),root/'clips'/(name+'.frames'))
        return
    data=decode(name)
    start,end=cuts[name]['start'],cuts[name]['end']
    closeup=name.startswith('LookUp')
    transform=fit(rest if closeup else read(data,end-1 if name=='Show' else 0))
    with (root/'clips'/(name+'.frames')).open('wb') as f:
        f.write(struct.pack('<I',end-start))
        for i in range(start,end):
            im=read(data,i)
            if closeup:
                im=compose(name,im,rest)
            im=align(im,transform)
            if name=='RestPose':
                im=blink[i-53] if 53<=i<75 else idle
            # Join dissimilar orientations at a single neutral pose in premultiplied alpha.
            distance=min(i-start if name!='Show' else 99,end-1-i if name not in ('Hide','GoodBye') else 99)
            if distance<5:
                t=distance/5
                im=Image.blend(idle.convert('RGBa'),im.convert('RGBa'),t*t*(3-2*t)).convert('RGBA')
            x,y,r,b=im.getbbox() or (0,0,1,1)
            buf=io.BytesIO()
            im.crop((x,y,r,b)).save(buf,'WEBP',quality=92,method=3)
            f.write(struct.pack('<HHI',x,y,buf.tell()))
            f.write(buf.getvalue())
    print(name,end-start,transform,flush=True)

selected = list(sys.argv[2:] or videos)
if 'RestPose' in selected or not (root/'clips/RestPose.frames').exists():
    convert('RestPose')
with ThreadPoolExecutor(3) as pool:
    list(pool.map(convert, (name for name in selected if name!='RestPose')))
