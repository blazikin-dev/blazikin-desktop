# Blazikin Desktop

Windows x64 companion built with Blazium 0.9.83. Run **output/Blazikin Desktop.exe** with **TrayWindow.exe** beside it. Start directly in the notification area with **"Blazikin Desktop.exe" -- --tray**. Run a single copy.

Drag the fox to reposition it. Double-click the fox to replay Show. Double-click its tray icon to summon it. Right-click the character or use the notification area menu to summon, banish, pick an animation, set a focus timer, resize, change pinning, switch random idles or quit. Closing the overlay sends it to the tray. A scheduled reminder brings it back unless you disable reminder wake. When disabled, the reminder waits until you show the fox. Position, size, pinning and idle preferences survive restarts. Timers do not.

## Build from a clone

The runtime animation packs are included in clips/. Install Blazium 0.9.83 and its Windows x64 release template, GCC (MinGW), Python and Pillow. Run `./build.ps1` in PowerShell from the project folder with the app closed. Keep both executables together. The optional `-Repack` workflow requires the original video archives and reviewed source MP4s, which are kept outside the public repository.

## Settings and tray

Right-click Blazikin or the tray icon to open the menu, even when the fox is hidden. **Show Blazikin** and **Hide Blazikin** play the entrance and exit. A single left tray press also summons the fox. Repeated presses during Show leave it visible. Middle-click opens care.

Turn off **Mouse interaction** to pass mouse clicks through the overlay. Use the tray to turn it back on. **Always above other apps** controls overlay pinning separately. Open **Settings** for startup in tray, reminder wake, labels, playback speed, idle motion, size, recentering and care permissions. Start in tray affects the next app launch and does not register a Windows startup task.

## Pet care

Right-click Blazikin or the tray icon and choose **Pet care...**. Middle-clicking the fox opens the same panel. You can also launch with **"Blazikin Desktop.exe" -- --care**. Click **Adopt Blazikin** once to start. Close the panel to keep the pet running. Press Pause to freeze its needs while continuing to use the desktop assistant. Banish hides both windows. Summon resumes desktop display.

- Watch Food, Joy, Energy, Hygiene, Health and Bond. Orange buttons highlight urgent care. Hover over an action for its effect. The tray tooltip shows advice when there is no reminder.
- Try a meal, a walk and brushing teeth to complete today's Meal, Fun and Care goals. Goals reset on the next active local calendar day. Each first goal grants 4 extra XP. Completing all three adds 10 XP and fireworks.
- A snack gives a little food and more joy. Every third serving can leave a mess. Clean up before it drains hygiene. Bathing and brushing improve hygiene. Use medicine below 80 health. Persistent low food, hygiene or energy hurts health.
- Play Memory by watching the Sun, Leaf and Moon sequence, then pressing the same buttons in order. The sequence grows from three to six steps as you rank up. A wrong answer still gives a little joy. Praise, cuddles and gifts boost bond. Most care actions have a 12-second cooldown, social actions two minutes.
- Nap restores 40 energy per hour until full. Wake early whenever you like. Assistant actions and timers work during naps. Pause stops the clock for needs. A single absence costs at most eight hours of needs. Bond never decays and Blazikin cannot die. Departure is available for manual playback only.
- Earn New friend, Little scout, Companion and Best friend at 0, 30, 90 and 180 XP. Rank changes trigger Evolution. Progress is local to the Windows user in Blazium's user://blazikin-care.cfg. The desktop preferences are stored separately. Animation previews have no care consequences.

## Stars, titles and care routines

Adoption welcomes Blazikin with a wave and a blush. Existing pets keep their progress. Each new daily goal earns 2 stars, completing the set adds 2 plus up to 5 streak stars, and a memory win earns 2 stars. Open **Stars** to unlock and equip profile titles. Re-equipping an owned title is free. **Journal** shows recent care by you, local automation and MCP clients.

**Automatic essentials** is an optional local routine, off by default. Once per minute while idle or hidden it can perform one needed action for health, mess, food, hygiene, energy or joy. It waits during sleep, paused care, active animations, conversations and open pet care. It cannot adopt, spend stars, or wake the pet. It runs while the app is open and never contacts a model. Hidden care stays silent.

**Allow MCP pet changes** controls writes from connected agents, independently of local automation. Turning it off leaves pet status, recommendations and history readable. Ask a connected agent to use the blazikin_caretaker, blazikin_daily, blazikin_play or blazikin_focus prompt. For example, “Check on Blazikin, take care of one essential need if necessary and tell me what changed.” MCP calls are explicit requests. The desktop app does not start an external AI session by itself.

## Local assistant control

Blazium hosts JustAMCPRuntime on http://127.0.0.1:6519/mcp while running, including in the tray. The endpoint has no authentication. Only use it on a trusted computer. Other local processes can show messages and change the overlay. Text is plain and visible to anyone viewing your desktop. The companion does not read your screen, listen to your microphone or perform file, mail or printer operations. Agents supply the answers. Animation names describe visual cues.

To connect a local Antigravity CLI session, run the following.

~~~powershell
agy mcp add --type http blazikin-desktop http://127.0.0.1:6519/mcp
~~~

In an Antigravity session, try “Summon Blazikin, then use desktop_say to explain this result in one short sentence.” Antigravity follows its own model and data settings. The desktop app itself runs locally.

| MCP tool | Arguments and behavior |
|---|---|
| desktop_status | Current state, visibility, queue, frame, preferences, position and timer |
| desktop_catalog | All 83 states grouped by purpose |
| desktop_pet_status | Read needs, daily goals, rank, XP, best memory score and available actions |
| desktop_pet_care | action from desktop_pet_status. Changes care progress. Use the interactive panel to play the memory game |
| desktop_pet_plan | Read priorities, cooldowns and the next action. Optional routine is essentials, companionship or daily |
| desktop_pet_tend | Recheck and perform up to one recommended action for the selected routine. Respects pause and sleep |
| desktop_pet_journal | Up to 32 timestamped care events with source |
| desktop_settings / desktop_settings_panel | Read preferences or open the settings window |
| desktop_pet_panel | Open the care window for the user. Summon first if hidden |
| desktop_summon / desktop_banish | Show or Hide. Both interrupt and clear the queue |
| desktop_play | state from the catalog. Show and Greeting can wake the fox. Hide and GoodBye dismiss it |
| desktop_sequence | states array of 1–12 names. An exit may only come last |
| desktop_say | text of 1–120 characters, optional state and seconds from 1–60. Long lines may be clipped. Click to dismiss |
| desktop_remind | text and seconds from 1–86400. Replaces the single pending timer |
| desktop_cancel | Cancel the reminder |
| desktop_configure | Optional interact, half_speed, labels, idle and pin booleans, scale from 0.5–1.0, desktop x and y in pixels |

The desktop_guide MCP prompt summarizes usage. Hidden assistants reject ordinary play and speech requests until summoned. A tray menu animation explicitly wakes the fox.

## Motion and verification

The original VP9 alpha videos supply the retained states. Their zero-based trim ranges in tools/cuts.json exclude the end frame. RestPose uses the forward blink from the original Wave. Show enters from below. Hide and GoodBye finish transparent. Other boundaries use the same encoded RestPose frame.

The replacements listed in tools/approved.json use complete Muse renders, including the head and body together for all upward glances. Each uses a fixed transform to place the neutral pose at 240 pixels tall in a 640 by 470 viewport. The first and last four frame intervals blend with RestPose in premultiplied alpha.

Run **python tools/preview.py** with the assistant open to see the original 43 states. Add **--pets** for the 40 new clips or **--all** for both sets. Run **python tools/preview.py LookUp LookUpLeft LookUpRight** for the upward glances. Add **--half-speed** to slow the actions while retaining the five-second idle.

## Updating clips

Keep original ZIPs in Downloads and approved MP4s in review/incoming. Back up any previous take before restaging a state. Run **python tools/stage_muse.py review/incoming/Batch.zip** for a ZIP of Blazikin_STATE.mp4 files. Inspect each contact sheet and JSON in review/staged, checking gaze, body alignment, props, edge contact and neutral recovery. Run **python tools/approve.py STATE** for each accepted take. The first promotion saves the old frame pack in review/original. For rejected retakes restore the previous MP4 and staging files before repacking.

Open project.godot in Blazium 0.9.83 and run in a separate window. The reference for JustAMCPRuntime and StatusIndicator comes from that editor's built-in class documentation, also available via --headless --dump-extension-api-with-docs. The native Windows helper calls ShowWindowAsync because Blazium rejects hiding the main Window directly. Keep the helper alongside the executable. The fallback minimizes the window.

Run **./build.ps1** with the x64 Windows release template, MinGW GCC, Python, NumPy, OpenCV and Pillow installed. Add **-Repack** to regenerate clips from the five original ZIPs, nine Blazikin_Tama ZIPs in Downloads and approved MP4s using ffprobe and FFmpeg with libvpx-vp9. The runtime needs none of those build dependencies. Run **python tools/verify.py** to validate every packed frame and render .work/joins.png. With the app closed, **python tools/smoke.py** starts a temporary release instance and checks MCP, playback, timers and native window visibility.



## Playback timing

Playback uses monotonic time at 24 fps. After a slow update it skips outdated frames so the action can return to idle on time. A suspended window cannot draw until the next update. Run the editor with `--headless --disable-game-mcp --script res://tools/test_timing.gd` to simulate a two-second stall. The preview writes request latency and engine timing to .work/selected.csv or .work/cycle-labeled.csv. Compare previous_duration_ms at the first RestPose sample with the intended duration. previous_max_gap_ms measures the longest interval between app updates during that action.

## Pet asset checks and testing

Run **python tools/pack_tama.py** after packing RestPose. It checks archive integrity and individual content hashes, applies the two retakes when comparing batches to the 40-clip master, and creates keyed frame packs using the existing neutral pose. Source hashes are in tools/tama.json. The source pack retains the original egg footage for archival compatibility. The live catalog uses Adopt in its place, with the Wave asset. The supplied animation styles include intentional close-ups and offscreen props.

Run the editor with **--headless --disable-game-mcp --quit-after 10 --script res://tools/test_pet.gd** for lifecycle tests. For the panel walkthrough use **--disable-game-mcp --script res://tools/test_panel.gd -- --care-test --rest**. The smoke test runs the exported app with disposable pet state.
