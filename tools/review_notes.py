from pathlib import Path
import json
root=Path(__file__).resolve().parents[1]
out=root/'review'
groups={
'Looks':{
'LookUp':('Cropped source needs an artificial neck join. The gaze drifts right.','Raise both pupils straight to twelve o’clock, lift chin slightly without yaw, then settle.'),
'LookUpLeft':('Source omits legs. The cheek and collar meet at a composite edge.','Eyes lead to viewer upper left, then tilt chin up-left slightly without moving chest.'),
'LookUpRight':('Close-up lacks a complete body. Right jaw overlaps the collar during tilt.','Eyes lead to viewer upper right, then tilt chin up-right slightly without moving chest.')},
'Direction':{
'LookDown':('Sideways start, drooped ears and abrupt return resemble a sad pose.','Gaze straight down at feet, chin follows, ears upright. Keep nose centered and friendly.'),
'LookDownLeft':('Three-quarter stance flashes at both ends.','Eyes lead toward bottom left of screen, then chin, keep both feet still.'),
'LookDownRight':('Side-facing hold before the actual turn and during recovery.','Eyes lead toward bottom right of screen, then chin, keep both feet still.'),
'LookLeft':('Body rotates fully into profile, hiding the tie and badge.','Eyes then slight head turn to viewer left, chest and feet remain front, both eyes visible.'),
'LookRight':('Returns through a left-facing pose and the tail jumps.','Eyes then slight head turn to viewer right, no overshoot, both eyes visible.'),
'GestureDown':('Downward point starts and ends with a left-facing dissolve.','Extend one paw toward bottom center, follow it with eyes, hold clearly, retract.'),
'GestureRight':('Brief left turn and mirrored tail at release.','Extend one paw to screen right, eyes follow it, keep tail rooted on screen right, retract.')},
'Office':{
'CheckingSomething':('Document falls away while the face remains turned.','Put on reading glasses, inspect one page, lower both page and glasses completely before neutral.'),
'Congratulate':('Jump bookended by a side-facing stance and doubled face.','Front-facing joyful two-paw clap and small hop, land with both paws down and smile.'),
'Explain':('Extended paw and turned head dissolve at the end.','Present with one open paw, small friendly nod, lower paw fully and face forward before ending.'),
'Save':('Paper already present during entry, box-to-body jump and abrupt pose change on exit.','Fold a page into a box, hop inside, lift lid, step out and remove box smoothly before neutral.'),
'Searching':('Lens vanishes into an off-axis rest and tail switches sides.','Raise a magnifying glass, scan a page left to right, lower both items and return centered.'),
'SendMail':('Side-facing lead and tail reversal at launch.','Fold one sheet into a paper plane, launch it to screen right, track it briefly then center.'),
'Processing':('Small paw motion and blinking provide little visible processing cue.','Turn a little shovel through two deliberate digging strokes on a paper pile, then clear props and relax.'),
'Print':('Printer appears partially formed in opening frames.','Bring a small printer into view, feed paper, show printed sheet, slide both offscreen before resting.'),
'Writing':('Body and tail reverse at the transition to the paper.','Show one pencil and page, scribble with three quick strokes, stow both smoothly, tail stays right.')},
'Idles':{
'Idle1_1':('Yawn from a side pose with a fast dissolve at the end.','Quiet forward blink, small ear twitch and gentle weight shift only.'),
'IdleFingerTap':('Folds arms without a clear repeated tap, turns at the join.','Tap the tip of one paw three times against the opposite palm with impatient expression, relax.'),
'IdleHeadScratch':('Tail disappears and the tilted head snaps back.','Scratch between ears twice with one paw, lower the paw, straighten the head smoothly.'),
'IdleRopePile':('Rope twirl finishes looking left.','Uncoil a small rope into a loose pile, recoil it, stow it fully and face camera.'),
'IdleSideToSide':('Mostly a glance, no clear body sway.','Sway body left then right then center over planted feet with counterbalancing tail.'),
'IdleSnooze':('Ends wide-eyed off-axis while the sleep pose dissolves.','Nod into sleep with closed eyes and soft drooping ears, startled wake, ease to open-eyed rest.'),
'IdleAtom':('Tail swaps sides, atom overlaps the face.','Let a tiny glowing atom orbit above the paw, keep face clear, let it fade as paw lowers.'),
'IdleEyeBrowRaise':('Brow movement barely readable at desktop scale.','Lift one eyebrow noticeably and hold a skeptical expression, then soften it. No head turn.')},
'Character':{
'GetAttention':('Camera pushes into the ears and clips the silhouette.','Lean a little forward and knock twice toward camera with one paw. Keep both ears fully visible.'),
'GetTechy':('Starts off-axis and finishes looking left at a tablet.','Conjure a tiny atomic nucleus with orbiting electrons around the face, then dissipate and face front.'),
'Greeting':('Side-facing opening and abrupt bike dismount.','Bring a small bicycle in from screen left, mount and pedal briefly, dismount smoothly, bike rolls out and fox returns centered.'),
'Hearing_1':('Side glance before listening and paw barely visible near ear.','Cup one paw behind one ear, lean toward the viewer and listen, then straighten and lower paw.'),
'Wave':('Ends on a blink during the dissolve.','Wave one raised paw twice, lower it completely and reopen both eyes before the final hold.'),
'Alert':('Tail jumps at onset and recovery.','Open eyes wide and lift brows, short startled lean forward, settle with tail consistently on viewer right.')}
}
keep={'RestPose':'Forward-facing Wave blink loops at the same stance.','Show':'Intentional arrival from below settles to neutral.','Hide':'Tail exits fully through the bottom edge.','GoodBye':'Bicycle travels offscreen and ends transparent.','EmptyTrash':'Bin tips, debris clears, fox returns front.','GestureUp':'Paw rises and retracts with clear upward gaze.','GestureLeft':'Paw points left and retracts to center.','GetArtsy':'Palette and beret read clearly and clear before rest.','GetWizardy':'Hat, wand and sparkles clear before neutral.','Thinking':'Paw to chin and thoughtful pause resolve forward.'}
metrics=json.loads((out/'metrics.json').read_text())
records={k:(group,*v) for group,items in groups.items() for k,v in items.items()}
assert set(records)|set(keep)==set(metrics)
standard='Use Blazikin_Neutral.png from my three-look request for BOTH first and last frames. Silent 1280x720 24fps 5s MP4, identical solid chroma green and locked camera. Full fox integrated head to feet, ears near y95, feet y627, center x629. Preserve badge on viewer left, red tie, collar and one tail on viewer right. Frames 0-7 and 112-119 hold the exact open-eyed front pose. Ease into action through frame 30, perform through frame 84, recover naturally through 111. No side-facing idle, dissolves, ghosts, new text, audio, cuts, cropping or zoom.'
lines=['# Blazikin animation review','','[Shared full-frame reference](references/Blazikin_Neutral.png)','','Each row refers to the installed clip before replacement. Frame numbers are zero-based. Peak is the largest adjacent-frame pixel change, used for inspection, not a failure score.','','|State|Frames|Peak frame|Review|Finding|','|---|---:|---:|---|---|']
for i,(name,m) in enumerate(metrics.items()):
 group,issue,fix=records.get(name,('Keep',keep.get(name),''));lines.append(f'|[{name}](check{i//8}.jpg)|{m["frames"]}|{m["peak"]}|{group}|{issue}|')
(out/'Review.md').write_text('\n'.join(lines),encoding='utf8')
for group,items in groups.items():
 prompt=f'Generate new Blazikin {group} replacements. '+standard+'\n'+'\n'.join(f'{k} — {a} Fix: {b}' for k,(a,b) in items.items())+f'\nReturn fresh files named Blazikin_STATE.mp4 in Blazikin_{group}_v2.zip. Verify playback, framing and endpoints. Attach directly to this chat. Do not buy anything or publish.'
 (out/(group+'.txt')).write_text(prompt,encoding='utf8')
print(len(records),len(keep))
