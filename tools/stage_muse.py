"""Decode Muse MP4s, check framing and motion, and stage packs for visual review."""
from pathlib import Path
import io, json, struct, zipfile, sys, subprocess, shutil
import cv2
import numpy as np
from PIL import Image,ImageDraw
root=Path(__file__).resolve().parents[1]
review=root/'review'
incoming=review/'incoming'
stage=review/'staged'
stage.mkdir(exist_ok=True)
cuts=json.loads((root/'tools/cuts.json').read_text())
with (root/'clips/RestPose.frames').open('rb') as f:
    f.read(4)
    x,y,n=struct.unpack('<HHI',f.read(8))
    idle=struct.pack('<HHI',x,y,n)+f.read(n)
    rest=Image.new('RGBA',(640,470))
    rest.paste(Image.open(io.BytesIO(idle[8:])),(x,y))

def key(rgb):
    # Recover coverage from excess green and suppress chroma spill.
    r,g,b=cv2.split(rgb.astype(np.int16))
    excess=g-np.maximum(r,b)
    matte=np.clip((excess-12)*1.38,0,255).astype(np.uint8)
    alpha=255-matte
    alpha[excess>174]=0
    g=np.minimum(g,np.maximum(r,b)+4)
    return np.dstack((r,g,b,alpha)).astype(np.uint8)

def ingest(path):
    name=path.stem.removeprefix('Blazikin_')
    assert name in cuts,name
    probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(path)]))
    tracks=[s for s in probe['streams'] if s['codec_type']=='video']
    assert len(tracks)==1 and 1.76<tracks[0]['width']/tracks[0]['height']<1.79
    raw=subprocess.run(['ffmpeg','-v','error','-xerror','-i',str(path),'-an','-t','10','-vf','fps=24,scale=640:360:flags=lanczos','-pix_fmt','rgb24','-f','rawvideo','-'],check=True,stdout=subprocess.PIPE).stdout
    frames=np.frombuffer(raw,dtype='uint8').reshape((-1,360,640,3))
    total=len(frames)
    assert 40<=total<=216,(name,total)
    idx=[0,4,9]+[round((total-1)*i/10) for i in range(2,9)]+[total-9,total-4,total-1]
    strip=Image.new('RGB',(len(idx)*128,142),'#464955')
    draw=ImageDraw.Draw(strip)
    diff=[];contact=[];bbox=[];prev=None
    with (stage/(name+'.frames')).open('wb') as f:
        f.write(struct.pack('<I',total))
        for i,rgb in enumerate(frames):
            rgba=key(rgb)
            x,y,w,h=cv2.boundingRect((rgba[:,:,3]>135).astype('uint8'))
            bbox.append((x,y,w,h))
            if not x or not y or x+w>=640 or y+h>=360: contact.append(i)
            # Use one transform for every frame. The reference feet are at (314.5,314).
            mat=np.float32([[240/266,0,306-314.5*240/266],[0,240/266,406-314*240/266]])
            im=Image.fromarray(cv2.warpAffine(rgba,mat,(640,470),flags=cv2.INTER_AREA))
            if i in idx:
                tile=im.crop((126,88,486,448)).resize((128,128))
                strip.paste(tile,(idx.index(i)*128,0),tile)
                draw.text((idx.index(i)*128,127),str(i))
            small=np.asarray(im.convert('RGBa').resize((160,118)),dtype='int16')
            if prev is not None:diff.append(float(np.abs(small-prev).mean()))
            prev=small
            dist=min(i,total-1-i)
            if dist==0:
                f.write(idle)
                continue
            if dist<4:
                im=Image.blend(rest.convert('RGBa'),im.convert('RGBa'),dist/4).convert('RGBA')
            a,b,c,d=im.getbbox() or (0,0,1,1)
            buf=io.BytesIO()
            im.crop((a,b,c,d)).save(buf,'WEBP',quality=92,method=3)
            f.write(struct.pack('<HHI',a,b,buf.tell()))
            f.write(buf.getvalue())
    strip.save(stage/(name+'.jpg'),quality=95)
    info=dict(state=name,frames=total,resolution=[tracks[0]['width'],tracks[0]['height']],start=bbox[0],end=bbox[-1],touch=contact,peak=round(max(diff),2),peak_frame=int(np.argmax(diff))+1,mean=round(float(np.mean(diff)),3))
    (stage/(name+'.json')).write_text(json.dumps(info,indent=2))
    print(name,total,bbox[0],bbox[-1],len(contact),info['peak'],info['mean'],flush=True)

def read_input(path):
    if path.suffix.lower()=='.mp4':
        yield path
        return
    with zipfile.ZipFile(path) as z:
        for item in z.infolist():
            if not item.filename.lower().endswith('.mp4'):continue
            name=Path(item.filename).stem.removeprefix('Blazikin_')
            if name not in cuts or item.file_size>64000000:
                print('Skipped',item.filename)
                continue
            dest=incoming/(name+'.mp4')
            dest.write_bytes(z.read(item))
            yield dest

if __name__=='__main__':
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(3) as workers:
        list(workers.map(ingest, (path for arg in sys.argv[1:] for path in read_input(Path(arg)))))
