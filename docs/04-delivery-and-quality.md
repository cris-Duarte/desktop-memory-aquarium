# 04 · Delivery and quality

**Last reviewed** · 2027-01-01

**Stage** · M4 candidate built and tested on the development Mac. Minimum-version, manual accessibility and personal validation gates remain open. [M4 candidate report](#m4-candidate-report)

## Delivery plan and progress

Use the [Discovery decision](01-discovery.md#discovery-plan) to confirm the command-recall scenarios for the prototype. The milestones cover [MVP requirements F-01 through F-06](02-product.md#scope-and-prioritization) and use the [AppKit, SwiftUI and JSON architecture](03-architecture.md#decision).

| Milestone | Deliverable and exit criteria | Status | Evidence to capture |
|---|---|---|---|
| M1 · Save and retrieve a command | Create and edit a fish in the stationary view. Quit and reopen the app, find the intended fish by text and project, and copy its body with whitespace intact. Pass T-01 and T-02. | Verified on the development Mac | [Local run guide](../README.md#run-locally) and M1 verification below. |
| M2 · Complete the local lifecycle | Release, restore, and permanently delete fish from the local collection. Verify that real file writes, failed saves, and restarts leave the visible state consistent with the saved file. Pass T-03 through T-07. | Verified on the development Mac | Lifecycle smoke test, repository checks, and process-interruption results below. |
| M3 · Deliver the accessible aquarium | Select a text fish or a stationary result, pause motion, and toggle the ASCII ornament. Run the 50-fish protocol, record a baseline, and verify the resulting performance budget. Pass T-08 through T-10. | Implemented. The recorded samples met the budget. Manual checks are pending. | [50-fish results](#m3-verification--50-fish) and [raw measurements](evidence/aquarium-50-profile.jsonl). |
| M4 · Verify the MVP candidate | Build from a clean checkout, repeat the core flow on the development Mac and the proposed minimum macOS version, and review the [product validation gates](02-product.md#roadmap-and-decision-gates). Record the build, supported versions verified, and remaining issues. | Local build and automated checks passed. Sonoma, remaining manual checks and personal validation are pending. | [M4 candidate report](#m4-candidate-report) and [personal validation plan](06-validation-and-learning.md#experiment-design). |

The approved desktop integration extends the M3 experience before M4. Keep the original window results below as a separate baseline. Recheck T-01 through T-10 using the menu, fishing panels and shared collection. The desktop checks apply to the candidate even if the original window passed.

## M4 candidate report

On 2027-01-01, a clean source archive built successfully with `scripts/build-app.sh`. The local app is version **0.1.0 (1)**, with an ad hoc signature and an arm64 executable. The environment was a MacBook Pro (Mac15,6), Apple M3 Pro, macOS **27.3.1 (26C91)**, Swift 6.3.3 and SDK 26.5. Both the executable and bundle declare macOS 14.0 as their minimum. The bundle signature passed local verification, and a copy with an isolated data directory launched as a menu bar app. [Source commit `c131c5235a78`](https://github.com/cris-Duarte/desktop-memory-aquarium/commit/c131c5235a78b19d64842c03cddca1c167a2aa1f)

| Check | Result on the development Mac |
|---|---|
| T-01–T-07 · Capture, copy and local lifecycle | All 16 regression groups passed, including exact clipboard bytes, reopening, save failures, serialized commits and process interruption. A local probe also reopened the same disposable store across five processes. It used the production menu, search field and Return action for copy, and the app model for edits and lifecycle changes. The original text, project and deletion state each survived a relaunch. [Regression and launch evidence](evidence/m4-command-and-lifecycle.txt) |
| T-08 · Aquarium interaction | Native controls passed with 50 and 20 occupied positions. A click on each compact species copied its full body and closed fishing. The 20-position run also found and copied a submerged record. Both test data files remained unchanged. [Native control runs](evidence/m4-panel-controls.jsonl) |
| Desktop pointer routing | With synthetic Finder geometry, WindowServer routed both exposed targets to the app's copy windows. Two same-title commands copied by UUID, a drag produced no copy and blank desktop space passed input through. The turn check copied the exact body three times across the profile change. [Native control runs](evidence/m4-panel-controls.jsonl) |
| T-09 · Accessible workflow | Native keyboard search, selection, copy and dismissal passed. A simulated Reduce Motion preference stopped updates. The full keyboard and VoiceOver walkthrough with the real Reduce Motion setting remains open. |
| T-10 · ASCII ornament | Local controls toggled the ornament with the 50-animal fixture, then redrew the paused aquarium. Adjacent target clearance passed in the motion simulation. |

### Candidate performance

Both configurations loaded the same 50 synthetic animals and enabled desktop copy with simulated Finder geometry. Each configuration ran three 60-second samples while moving, three paused and three hidden, with 10 seconds of settling before each sample. The profile counts scheduled layer updates. AppKit compositor frames and physical shortcut delivery require separate checks.

| Visible positions | Scheduled updates/s in motion | Worst p95 interval | Intervals over 50 ms | Median CPU, one core | Exact copies | Maximum search / detail |
|---|---|---|---|---|---|---|
| 50 | 29.98–30.00 | 34.27 ms | 1 | 19.62% | 10/10 | 40.54 / 56.48 ms |
| 20 | 30.00 | 35.20 ms | 0 | 12.71% | 10/10 | 42.27 / 59.97 ms |

All six moving samples met the cadence budget. The longest gap was 66.12 ms and accounted for 0.056% of the intervals in its sample. The 12 paused and hidden samples recorded zero updates. All lookups met the 100 ms search and detail budget. Peak panel opening was 175.80 ms with 50 positions and 196.38 ms with 20. Both profile runs left the sample data unchanged. [Raw profile results](evidence/m4-performance.jsonl)

### M4 exit decision

macOS 27.3.1 is the runtime verified in this report. Sonoma remains pending by decision. The Xcode project and shared scheme passed format checks on the development Mac. The full scheme build is configured in the [macOS workflow](../.github/workflows/macos-checks.yml) and awaits a GitHub Actions run. GitHub retired its Sonoma-hosted runner, so the workflow uses macOS 15. [GitHub · macOS 14 runner retirement](https://github.blog/changelog/2026-10-01-github-actions-macos-14-runner-image-retirement/)

The product gate remains open. The engineering tests used synthetic data. Review the owner's usual-tools baseline and one-workweek trial for exact retrieval, comparable lookup times and voluntary reuse before closing M4. Keep the diary local and summarize its results in the case study. [Personal validation plan](06-validation-and-learning.md#experiment-design)

The remaining native checks are listed in [desktop verification](#remaining-manual-verification).

## Reproducible setup

- **Build.** Open `DesktopMemoryAquarium.xcodeproj` and run the **Desktop Memory Aquarium** scheme with Xcode, or use `bash scripts/build-app.sh` and `open ".build/Desktop Memory Aquarium.app"` from the checkout. In a regular macOS terminal, use `bash scripts/test-command-flow.sh` for the command flow checks. macOS 14 Sonoma is the deployment target and remains to be tested on that OS.
- **Test storage.** Automated checks use a fresh temporary directory. To run the same UI flow with disposable data, create a temporary directory and launch the debug build with `open -n --env "AQUARIUM_DATA_DIRECTORY=$aquarium_test_dir" ".build/Desktop Memory Aquarium.app"`, using the same directory after quitting. Load fixtures through the real JSON repository and keep the fixture and build revision with the results.
- **Synthetic collection.** The [50-fish fixture](../Tests/Fixtures/aquarium-50.json) has stable UUIDs, 20 commands, and 10 each of reminders, tasks, and ideas. Each sample project has 20 fish and 10 fish are untagged. Titles include accented text, emoji, right-to-left text, and intentionally long names. Each sample project has a distinct *Check current branch* fish.

## Acceptance and test matrix

| ID | Requirement or risk | Procedure | Pass criterion | Method |
|---|---|---|---|---|
| T-01 | F-01 · Save and edit | Launch with an absent file. Try a blank title or body, then save valid text, edit the title and tags, cancel a subsequent edit, and relaunch. | An absent file starts empty. Invalid and canceled edits leave the committed data intact. The saved body, category, and project survive relaunch under the same ID. | Repository integration and app smoke test |
| T-02 | F-02 · Find and copy | Look up a known fish by title and by a body fragment. Filter duplicate titles by project and exercise the category filter. Copy the selected fish before and after relaunch. | The intended ID is selected. The decoded JSON body, reloaded body, and pasted text match the original body byte for byte in UTF-8. | Automated search and round-trip checks, plus app clipboard check |
| T-03 | F-03 · Release, restore, and delete | Release a fish and relaunch. Restore and relaunch. Release again, cancel permanent deletion, then confirm it and relaunch. | Released fish leave active search. Restored fish keep their ID, text, category, and project. Canceling deletion keeps the fish recoverable. Confirmed deletion removes the record from the saved collection. | Repository integration and app smoke test |
| T-04 | Commit failures and retries | Inject a deterministic write failure for create, edit, release, restore, and delete. Retry after restoring writes. Include a real Foundation write failure against an unwritable disposable location. | Failure is visible. Previously saved data stays intact and the last committed list and tank remain consistent. Drafts survive failed saves. A retried create retains its ID and produces exactly one fish. | Repository fault test and app smoke test |
| T-05 | Invalid or inaccessible store | Open malformed JSON, duplicate IDs, a valid file with a future schema version, and an unreadable file. Compare the saved bytes after restoring read access. Correct the test fixture and retry. | The app reports a read error, preserves the file, and blocks writes until a valid collection loads. Retry recovers once the file can be loaded. | Repository integration |
| T-06 | Interruption during save | Run the process-interruption protocol in a disposable test store. Relaunch after each termination and decode the file. | The entire previous or next snapshot loads according to when termination occurred. An acknowledged save survives relaunch. | Process-level test |
| T-07 | Serialized commits | Queue changes to two different fish through the same repository. In the app, hold a save in progress, try Save again, and let the original write complete. Relaunch and inspect the file. | Both repository changes persist. The repeated Save results in one commit and one fish. | Repository integration and app smoke test |
| T-08 | F-04 · Frame pacing and interaction | Run the 50-fish protocol in moving, paused, and hidden modes. Check stationary fish on wide and narrow desktops, including targets near a screen seam or the search panel. | A fishing target copies the intended body and closes the search panel. A list result opens the matching details. Titles remain legible or truncate predictably. The stopped-motion and performance checks below pass. | Profile and manual interaction check |
| T-09 | F-01–F-04 · Accessible workflow | Use keyboard only, then VoiceOver, to create, find, copy, edit, and release a fish and access restoration. Repeat with Reduce Motion on. | Labels include the full title and category. Focus moves to details and returns to a usable control. Pause and Reduce Motion stop swimming and skip hatch and release effects while actions remain available. | Manual on macOS |
| T-10 | F-05 · Ornament | Toggle the built-in ASCII ornament with 50 fish outside the measured runs and select a fish near it. | The ornament shows and hides, and adjacent fish and stationary controls remain operable. | Manual on macOS |

### Desktop checks before M4

| Scenario | Evidence required |
|---|---|
| Launch and Spaces | No conventional app window. Change between two Spaces and click a visible fish to copy it. Click and drag in empty water, on Finder icons and in another app's window. Verify the desktop click preserves keyboard focus and higher windows receive input as usual. |
| Fishing | Activate from the menu and shortcut. With 50 animals loaded, click an octopus and a crab in separate fishing sessions. Compare each full body with the clipboard and verify that the search panel closes after each click. Check focus, first character, arrows, Return and Copy Text. Simulate a pasteboard error and verify the panel stays open for retry. Check Esc, an occupied shortcut, keyboard-only controls and VoiceOver. |
| Turning and articulation | Check a reversal frame by frame. The body and title bend together, compress briefly in profile and recover smooth movement and normal reading. Copy by UUID before, during and after the turn. Pause, fishing and Reduce Motion stop all recurring animation updates. |
| Species and scenery | Profile 50 mixed animals and stress the task routes with 50 tasks. Check that crabs follow the Dock edge and icon contours before and after geometry changes, with a free edge when scenery is missing. Finder and Dock keep their clicks and drags. Check that limited physical places leave all saved records searchable. |
| Compact titles | Render short and long task and reminder titles on the desktop and in fishing. Check that the third line fits and that a longer title ends in an ellipsis. Click the top and bottom of each compact desktop target and compare the clipboard with the complete saved body. |
| Real scenery | Test bottom, left, right and auto-hidden Dock. Move a folder, remove it mid-visit, group icons, open files, drag a document between two narrow obstacles, deny and revoke Finder access. No invisible click traps. |
| Displays | Change scale, offset and arrangement. Follow a single ID across a shared edge. Disconnect a screen during fishing, editing and failed save. Retain the query, selection and draft. Check separate Spaces and mirrored displays. |
| Depth | With 50 active fish and 20 places, see all 50 IDs after 30 replacements. Freeze just before and after a swap. Verify the selected identity, search and copy a submerged command. With no space, all 50 remain searchable. |
| Storage | Reload the same file after a desktop session. Motion never changes its bytes. Exercise the failure, retry and permanent deletion cases from T-03 to T-07. |

Measure 50 simultaneously drawn fish separately from 50 stored with 20 drawn. Use the M3 thresholds below and repeat three 60-second samples per state after 10 seconds settling. Record hardware, usable display geometry, visible count, update cadence, CPU and whether the desktop was visible or fully covered. Check paused and hidden idleness. Time shortcut-to-search separately from search and detail appearance. Start five fishing lookups in motion and five paused. Require ten exact copies. Keep public evidence synthetic, identify measurements that use a harness and mark untested native cases explicitly.

For T-02, use a command body containing tabs, blank lines, trailing spaces, a final newline, and non-ASCII text. Compare the bytes of the decoded body string across the round trip. JSON escaping can change the serialized representation of the same text.

### M1 verification

On 2026-12-29, the local build and four command flow checks passed on Apple silicon with macOS 27.3.1, Swift 6.3.3, and macOS SDK 26.5 from the Command Line Tools. The checks covered validation, search by title and body, category and project filtering, edits under a stable ID, exact text copying, and preservation of an unsupported store.

The manual smoke test used a temporary store. The saved multiline command survived canceling an edit, quitting, and reopening. Searching by a body fragment found the fish, and **Copy Text** put the original UTF-8 bytes on the system pasteboard. The shared Xcode scheme and project structure were checked separately. Running the scheme in the full Xcode app and launching on macOS 14 remain to be verified.

### M2 verification

The macOS smoke test used two synthetic fish in a temporary store. The released fish appeared in **Released Fish** after relaunch. A read-only data directory prevented restoration, kept the fish selected in Released Fish, and left the file byte-for-byte intact. After restoring write access, the same action succeeded. Relaunch confirmed the original ID, text, category, and project in the aquarium. Canceling permanent deletion kept the fish available. Confirming it removed the fish across the next relaunch and preserved the other record.

The command-flow script covers failure and retry for create, edit, release, restore, and delete, including a real write-permission failure. It also checks malformed JSON, duplicate IDs, unsupported versions, unreadable input, serialized writes, and repeated Save input while a model write is pending. A child process using the real repository was terminated at each side of the atomic write and reopened with the expected complete snapshot. In a separate 64 MiB stress check of Foundation's atomic write, a partially written temporary file was observed when the writer was terminated. The destination matched a complete snapshot.

## Desktop verification

The development build was exercised on 2026-12-30 on a MacBook Pro (Mac15,6), M3 Pro, macOS 27.3.1 (26C91), Swift 6.3.3 and SDK 26.5. The code was in the working tree based on `ec1587f`. The single display measured 1512 × 982 points with 1512 × 897 usable, starting at (0, 52). The optimized profile used the [same 50 synthetic records](../Tests/Fixtures/aquarium-50.json), the ASCII decoration and a 30 Hz target. Reduce Motion was off. Finder queries were disabled.

### Reproduce on a Mac

Run the commands separately in a normal desktop Space. Leave part of the desktop visible. The two full profiles take about 11 minutes each. The separate panel check briefly shows the fishing controls. Its optional shortcut check tries to register ⌃⌘P twice and releases it immediately.

```sh
bash scripts/test-command-flow.sh
AQUARIUM_PANEL_CHECKS=1 AQUARIUM_SHORTCUT_CHECK=1 bash scripts/profile-aquarium.sh
AQUARIUM_PANEL_CHECKS=1 AQUARIUM_PROFILE_LIMIT=20 bash scripts/profile-aquarium.sh
AQUARIUM_PROFILE_RESULTS=.build/desktop-50.jsonl bash scripts/profile-aquarium.sh
AQUARIUM_PROFILE_LIMIT=20 AQUARIUM_PROFILE_RESULTS=.build/desktop-20.jsonl bash scripts/profile-aquarium.sh
```

The harness builds the production surfaces and model with a separate bundle identifier, disposable storage and an isolated pasteboard. Timing runs omit the live shortcut and menu. A capacity override simulates a crowded desktop. The panel tests use real menu actions and send local AppKit events only to the app's own windows. The [50-fish view](evidence/fishing-preview.png) and [copy result](evidence/fishing-panel.png) come from app-owned views rendered with synthetic data.

### Functional evidence

| Check | Observation |
|---|---|
| Launch and selection | The [panel run](evidence/desktop-checks.jsonl) verified a non-key, click-through surface configured to join all Spaces. A local click on a frozen fish opened the matching ID. The search field accepted the first character, arrows changed the result, Return copied the body and Esc left the original app in front with pause intact. |
| Menu and interruption | The native registration conflict left **Fish Now** available. Releasing the conflicting registration restored the shortcut. The menu opened a draft and the released collection. An interruption preserved search and selection. Hiding, showing and changing the decoration during pause kept the fish visible on return. |
| Density | The [20-button check](evidence/desktop-checks-20.jsonl) searched and copied a record outside the button set. The simulation showed all 50 IDs over 30 exchanges, one replacement at a time. An empty map preserved all IDs. |
| Routes and recovery | The command-flow suite passed 14 groups including the local lifecycle, atomic-write failure, draft retry, byte preservation, separated targets, obstacle clearance, temporary shelter and shared display edges. Screen layouts and icon coordinates were synthetic. Finder requests were constructed without sending them. |
| Simulated system signals | An injected full-screen flag blocked fishing through both entry points. A Reduce Motion signal stopped updates. An unavailable Finder reader left search working and exposed the retry action. |

### Desktop timing results

Each long run used three 60-second samples per state with 10 seconds to settle. The app was inactive during sampling. The clock counts calls to the layer update loop. It cannot measure presented frames or compositor hitches. CPU is process time expressed as a percentage of one core. The early [20-slot profile](evidence/desktop-20.jsonl) preceded the final search and artwork refinements. The [50-slot profile](evidence/desktop-50.jsonl) repeats the full run after a shell error on exit from the first attempt. Measurement apps used separate bundles when one was already idle. Both profiles compare the entire data file before and after.

| Surface | Scheduled updates per second | Worst sample p95 | Intervals over 50 ms | Median process CPU |
|---|---|---|---|---|
| 50 moving | 29.99–30.01 | 34.17 ms | 0 | 1.00% |
| 50 paused | 0 | — | 0 | 0.006% |
| 50-slot aquarium hidden | 0 | — | 0 | 0.004% |
| 50-slot aquarium covered | 0 | — | 0 | 0.006% |
| 20 moving, 30 submerged | 29.17–30.00 | 34.14 ms | 3 | 1.26% |
| 20 paused, 30 submerged | 0 | — | 0 | 0.004% |
| 20-slot aquarium hidden | 0 | — | 0 | 0.005% |

Both moving profiles met the cadence thresholds. All three long intervals in the denser scenario occurred in one sample, about 0.17% of its intervals. The longest was 600 ms. This isolated stall merits follow-up in Instruments despite meeting the aggregate budget. The first 50-slot session emitted all nine samples and its unchanged-file marker, then the wrapper failed after being edited mid-run. The table uses the independent repeat.

The [separate covered run](evidence/desktop-covered.jsonl) used an opaque, noninteractive test panel over the unpaused aquarium, both below the desktop window level. Lowering the aquarium alone had failed the visibility check and produced no valid sample. With the cover, AppKit reported the surface occluded and all three runs recorded zero updates. To repeat, run `AQUARIUM_PROFILE_SKIP_SEARCH=1 AQUARIUM_PROFILE_PLAN=covered,covered,covered AQUARIUM_PROFILE_RESULTS=.build/desktop-covered.jsonl bash scripts/profile-aquarium.sh`. This isolates occlusion from the menu’s Hide action. Frontmost Terminal use still needs a manual run.

### Fishing latency

The probe opened fishing five times from motion and five from pause. It entered *current branch* and selected *Sample App B* in the model. The panel time runs from calling the fishing action until the initial results callback. The search and detail times each start at the query change and end at the corresponding SwiftUI callback. The detail figure includes search. These times exclude physical hotkey delivery and display presentation.

| Final panel | Exact copies | Median / maximum panel opening | Maximum search | Maximum time to details |
|---|---|---|---|---|
| [50 visible](evidence/desktop-search-50.jsonl) | 10/10 | 111.36 / 412.50 ms | 41.12 ms | 57.84 ms |
| [20 visible](evidence/desktop-search-20.jsonl) | 10/10 | 90.79 / 159.64 ms | 36.36 ms | 50.62 ms |

The first 20-slot run had a 116.71 ms query-to-detail result, exceeding the 100 ms budget. Sorting once per saved snapshot removed repeated work. A [second run](evidence/desktop-20-recheck.jsonl) peaked at 61.91 ms. Rapid filtering also produced an AppKit warning about reentrant table selection. Moving selection into the model and presenting results as a scrollable stack of buttons eliminated the warning in both panel checks. The final search and detail measurements passed in both configurations. Opening the panel itself still warrants attention, particularly with 50 targets.

For these short retrieval checks, add `AQUARIUM_PROFILE_RUNS=1 AQUARIUM_PROFILE_SETTLE=2 AQUARIUM_PROFILE_SECONDS=5` to the corresponding profile command. Use their ten retrieval events to compare interaction timing. The cadence table uses only the long samples.

### Live desktop walkthrough

On 2026-12-30, a separate demo bundle ran on the project owner's Mac with macOS 27.3.1 and all 50 fixture records in a temporary store. The Mac had one 1512 × 982 point display with a 52-point bottom Dock inset. All fixture records were preserved after a test fish was added.

| Check | Observation |
|---|---|
| Bottom Dock | The owner saw fish swimming beside the real Dock. Running the production motion logic for 60 simulated seconds with the Mac's current screen geometry confirmed that three fish swam parallel to the reef and then turned away. Fish stayed out of the Dock inset. |
| Desktop Spaces | The owner saw the aquarium in two ordinary Spaces. A window-server check also found the demo's surface at the configured desktop layer. |
| Finder shelters | The owner granted Finder Automation access in the demo and found the behavior hard to distinguish from ordinary swimming. The product decision is to keep the existing shelter dynamics. |

### Desktop copy and swimming refinements

On 2026-12-30, the native Finder read succeeded after consent on macOS 27.3.1. The check read only icon geometry. WindowServer routed background clicks to Finder below the icon level and routed a title click to its small AppKit window above that level when the foreground window was excluded from the hit check. Empty water stayed click-through, and a normal window covering a fish kept priority.

The [desktop check](evidence/copy-and-swim-controls.jsonl) used simulated geometry with real AppKit windows and an isolated pasteboard. It sent down and up events to the app's windows and copied the two same-title commands by UUID. A drag produced no copy. An earlier run repeated the exact copies before and after a real Space change while paused. A separate 20-slot run copied a submerged fish from search and confirmed that fishing still worked when Finder access was unavailable. A forced clipboard failure kept the search open for retry.

The route tests ran 50 fish against the existing reef, icon and display geometry. They checked diagonals, upward and downward pitch, distinct tail and fin movement, nonoverlapping swimming bounds and frozen poses. The 50-slot interaction profile copied 10/10 exact bodies and dismissed fishing on each success. Its longest query-to-detail time was 58.62 ms.

With the first set of 50 moving click targets, the process used 29.50% of one core in a 60-second sample. Restricting the active targets to the pointer's neighborhood yielded 12.90–15.55% across three 60-second moving samples in the [optimized profile](evidence/copy-and-swim-50.jsonl). The cadence was 29.48–30.00 scheduled updates per second, with a worst p95 of 34.29 ms. Three intervals exceeded 50 ms in one run, including one 565.61 ms gap. Pause and hide produced zero swim updates. Pointer tracking during pause measured 0.44% of one core. After replacing the translucent hit areas with solid title strips, the [final 60-second sample](evidence/copy-and-swim-window-final.jsonl) measured 29.73 updates per second, a 34.27 ms p95 and 14.73% CPU. It also recorded one 565.12 ms gap.

Run `AQUARIUM_PANEL_CHECKS=1 AQUARIUM_DESKTOP_HIT_CHECK=1 bash scripts/profile-aquarium.sh` for the controls. Add `AQUARIUM_SPACE_CHECK=1` and switch to a second ordinary Space when the harness reports that it is waiting. Use `AQUARIUM_PROFILE_DESKTOP_INPUT=1` for the cadence profile with the simulated icon reader and click windows enabled.

The native check covers event routing and clipboard behavior in the test app. A physical pointer walkthrough of the same live fish in both Spaces and another mixed-scale display configuration remain open.

### Organic turns and animals by category

On 2026-12-30 the macOS regression suite passed 16 groups. The simulation verified continuous heading, positive-width title projection, shared route reservations, crab tracks beside a bottom or side Dock, and reconfiguration around a moved icon. A crowd of 50 tasks rotated through the available edge places and retained every saved ID. The four species use the existing fixture categories and store format.

In the [native controls run](evidence/animals-controls.jsonl), the isolated pasteboard received the exact command at the start, profile and end of a turn. The app's hit areas measured 120, 28 and 120 points. A real Space transition occurred between two local AppKit click checks. The second Space exposed both titles to WindowServer. Empty desktop points passed through, a drag produced no copy and fishing dismissed only after a successful write. The fixture remained unchanged.

The [mixed-species profile](evidence/animals-profile.jsonl) exercised 50 visible animals with synthetic Finder geometry and desktop click targets enabled. Three 60-second moving samples recorded 29.36–30.00 scheduled updates per second. Worst p95 was 34.29 ms and CPU ranged from 19.11% to 22.60% of one core. Six intervals exceeded 50 ms across the run, with a maximum of 587.07 ms. Pause and hide recorded zero swim updates. Ten of ten lookups copied the exact text and dismissed fishing.

The [final 60-second check](evidence/animals-profile-final.jsonl) repeated the moving sample after refining the silhouettes and synchronizing the click windows. It measured 30.00 scheduled updates per second, a 33.38 ms p95 and 20.01% of one CPU core. No update interval exceeded 50 ms in that sample.

The controls run used synthetic pointer events inside the app. A manual walkthrough of dragging real Finder icons while crabs are nearby and a mixed-scale monitor check are still pending for the new routes.

For the compact titles, an offscreen preview rendered both the desktop and fishing artwork. It showed three lines and a trailing ellipsis for long titles. The desktop target check copied the complete saved body from the first and third lines of each compact animal, four exact copies in total.

The fishing panel previously hid the desktop windows and then checked their active Space membership before showing its targets. This could leave the search panel open with no clickable animals. Fishing windows now use their own active Space placement.

On macOS 27.3.1 with one display, the [native panel check](evidence/fishing-compact-controls.jsonl) showed 50 clickable animals. Local AppKit clicks on an octopus and a crab copied their 62-byte and 58-byte bodies to an isolated pasteboard, including the final newline, and closed the search panel and fishing windows each time. The check also opened targets while the desktop aquarium was hidden and verified that the fixture remained byte-for-byte unchanged.

### Remaining manual verification

Use a regular and a full-screen Terminal and two extended displays with mixed scaling. Check shortcut delivery and keyboard return across Spaces, dragging icons through the desktop surface, Dock relocation and auto-hide, Finder revocation, icon movement and stacks. Repeat with VoiceOver and the system Reduce Motion preference. Check physical display removal mid-edit, macOS 14, the Xcode scheme, and frame presentation in Instruments. These checks remain open even where synthetic signals and coordinates passed.

## Animation protocol · 50 fish

The following protocol applied to the original M3 window. The desktop build now uses the [desktop procedure](#desktop-verification) above.

1. **Fix the conditions.** Use the same test Mac, profile build, fixture, display refresh rate, and a reference window of 1,000 by 700 points. Record the Mac model and chip, macOS and Xcode builds, commit, animation cadence setting, window size, and ornament state. Leave the ornament enabled for the recorded runs. Use a narrower window for the separate selection and clipping check.
2. **Measure idle behavior.** Record three 60-second runs for each mode with 10 seconds to settle before recording. Use the aquarium visible and moving, visible with **Pause Motion**, and the app hidden. Keep search, selection, and fixture constant. Capture animation update count and average process CPU usage for each run, plus the count and total duration of frame hitches where available. Label any timing based on timeline updates as update cadence. Inspect expensive SwiftUI updates or main-thread work in Instruments. [Apple · SwiftUI performance](https://developer.apple.com/documentation/xcode/understanding-and-improving-swiftui-performance), [Apple · Detecting animation hitches](https://developer.apple.com/documentation/xcode/improving-app-responsiveness/)
3. **Measure retrieval under motion.** In separate visible runs, search for *current branch*, filter to Sample App B, open its result, and copy its text. Repeat five times with motion enabled and five times paused, resetting the query and details between attempts. Count correct results and record time from applying the search and filters to the intended result becoming available, and from opening the result to its details becoming available. Keep per-attempt data and report the median and slowest result for each mode.
4. **Check transitions.** Pause and resume mid-swim, then hide and show the app. Confirm that the fish resume from where they stopped and that selection still opens the correct fish. With Reduce Motion enabled, save and release a fish to check that those changes are immediate. Start these functional checks from a fresh copy of the fixture.

Pass the functional check when each retrieval selects and copies the right fish, moving fish and results share the same details, and paused and hidden runs show zero recurring swim updates after settling. Motion during an idle run leaves the fish file unchanged. After the first traces, record the acceptable hitch and interaction-latency budget for the reference Mac. Repeat the same runs against that budget before closing M3. Keep these engineering timings alongside the build record. The [product experiment](02-product.md#product-success-criteria) measures how people perform the task.

### M3 performance budget

Use the 30 Hz target as the reference cadence. The short baseline on Apple M3 Pro measured 29.91 scheduled updates per second, a 34.61 ms p95 update interval, and no intervals above 50 ms. The five moving lookups finished search and detail appearance within 39 ms each.

For the longer reference run, require at least 27 updates per second while moving, a p95 update interval at or below 45 ms, and at most 1% of intervals above 50 ms. Require each search update and detail appearance to finish within 100 ms, correct copy on every attempt, and zero recurring updates while paused or hidden. Use these as development-machine thresholds. Timeline intervals measure scheduling cadence. Frame presentation and compositor hitches require a separate Instruments trace.

### M3 verification · 50 fish

On 2026-12-29, the optimized profile build ran on a MacBook Pro (Mac15,6) with Apple M3 Pro, macOS 27.3.1 (26C91), Swift 6.3.3, and macOS SDK 26.5. The reference window was 1,000 × 700 points with the ASCII ornament enabled. The display reported a maximum of 120 Hz. Each reference sample used a 10-second settling period and recorded for at least 60 seconds.

| Mode | Valid reference samples | SwiftUI updates per second | p95 update interval | Median process CPU as a share of one core |
|---|---|---|---|---|
| Moving | 3 | 29.99–30.00 | 34.79–36.18 ms | 39.44% |
| Paused | 2 | 0 | — | 0.002% |
| Hidden | 1 | 0 | — | 0.003% |

The three moving samples had zero update intervals above 50 ms. The maximum observed interval was 42.38 ms. The reference samples met the cadence budget and stopped-motion criterion. The initial run's second moving sample was excluded after the profile window failed to regain focus following an automatic unhide. The second launch collected visible samples before hiding the window and verified focus at the start and end of each sample. It ended when the final paused sample failed the window-state check. The [raw measurements](evidence/aquarium-50-profile.jsonl) include those runs and the shorter baseline.

| Prototype retrieval | Exact copies | Search update median / slowest | Detail appearance median / slowest |
|---|---|---|---|
| Moving | 5 of 5 | 14.46 / 30.29 ms | 22.85 / 38.35 ms |
| Paused | 5 of 5 | 14.05 / 14.44 ms | 22.71 / 23.38 ms |

The retrieval run changed the search and project filter programmatically, waited for the corresponding SwiftUI updates, and checked the copied UTF-8 bytes on an isolated pasteboard. The fish file remained byte-for-byte unchanged. The regression suite verified that each of the 50 fish resolves to its own details, that pause preserves elapsed time, and that hit targets remain separate and inside the tank at both 750 × 410 and 422 × 220 points. Rendering the actual SwiftUI tank with the ornament enabled and disabled confirmed the two visual states. [Preview of the paused tank with the ASCII ornament](evidence/aquarium-50.png)

The historical window run ended one paused and two hidden samples short of its protocol. Native pointer and keyboard walkthroughs, VoiceOver, and compositor measurements are pending. The desktop inspection timed out, and the final profile rerun could not reopen a desktop window. These results describe the measured timeline and instrumented retrieval flow on this machine.

## Process-interruption protocol

1. Start with a verified saved snapshot in a disposable directory and prepare one identifiable edit. In a test build, stop at a checkpoint immediately before the atomic write. Terminate the test app, then relaunch and compare the decoded file with the complete previous snapshot.
2. Repeat with a checkpoint after the atomic write returns and before the UI reports success. After relaunch, the complete edited snapshot should load. Run a regular save through confirmation and relaunch to verify the same outcome.
3. Attempt to terminate while the actual atomic write is in progress. Use a disposable stress fixture if the write window is too short to observe with 50 fish. Compare the entire decoded file with the expected previous and edited snapshots. Record when termination was observed. Mark the during-write case unverified if the timing could not be confirmed.

Any partial document, missing previously committed record, or discrepancy after a confirmed save fails this protocol. The deterministic checkpoints verify both sides of the commit boundary. Retain those results separately from the during-write stress attempt.

## CI, release, and evidence

The macOS workflow builds the shared Release scheme and runs the regression suite on pull requests and pushes to `main`. Keep hardware profiling, VoiceOver and native desktop interaction in the local verification report.

Record each run's date, commit, test ID, environment, fixture, and result. Include the version and build validation in the release record once an artifact exists. Link the fixture, test output, traces, and synthetic demo from the evidence index.

## Current limitations

Testing at the minimum macOS target remains pending. See [desktop verification](#desktop-verification) for the limits of the current evidence. The earlier window results describe a separate implementation.
