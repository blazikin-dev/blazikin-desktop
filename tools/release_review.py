"""Run after verify.py to record release coverage and local review links."""
from pathlib import Path
import hashlib,json,shutil,struct
root=Path(__file__).resolve().parents[1]
review=root/'review'
cuts=json.loads((root/'tools/cuts.json').read_text())
approved=json.loads((root/'tools/approved.json').read_text())
keep={line.split(']')[0][2:] for line in (review/'Review.md').read_text(encoding='utf-8').splitlines() if '|Keep|' in line}
assert len(cuts)==43 and set(approved)==set(cuts)-keep, set(cuts)-keep-set(approved)
lines=[]
hashes=[]
total=0
for name in sorted(cuts):
    path=root/'clips'/(name+'.frames')
    pack=path.read_bytes()
    frames=struct.unpack('<I',pack[:4])[0]
    total+=frames
    paths=[path]
    source='Original'
    edges='-'
    if name in approved:
        stage=review/'staged'
        assert pack==(stage/path.name).read_bytes(),name
        stats=json.loads((stage/(name+'.json')).read_text())
        assert stats['frames']==frames==approved[name]
        paths.append(review/'incoming'/(name+'.mp4'))
        source=f'[Muse](staged/{name}.jpg)'
        edges=str(len(stats['touch']))
    for p in paths:
        hashes.append(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.relative_to(root).as_posix())
    lines.append(f'|{name}|{source}|{frames}|{frames/24:.2f}|{edges}|')
shutil.copy2(root/'.work/joins.png',root/'tools/AnimationReview.png')
(review/'release.sha256').write_text('\n'.join(hashes)+'\n')
(review/'Verified.md').write_text(f"""# Blazikin release review

{len(cuts)} states at 24 fps, {total} decoded frames. {len(approved)} Muse replacements and {len(keep)} retained originals.

[Packed samples](../tools/AnimationReview.png) · [Original findings](Review.md) · [Source and pack hashes](release.sha256)

The first and last packed frames match RestPose exactly except for the Show entrance and the Hide and GoodBye exits. This checks the join itself. Use the individual sheets to inspect poses during each action. Edge counts include props touching the source boundary before compositing.

|State|Source|Frames|Seconds|Edge frames|
|---|---|---:|---:|---:|
"""+'\n'.join(lines)+'\n',encoding='utf-8')
print(total,len(approved),len(keep))
