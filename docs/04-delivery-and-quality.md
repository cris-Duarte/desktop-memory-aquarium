# 04 · Delivery and quality

**Last reviewed** · 2026-12-29  
**Stage** · Pre-implementation  
**Test status** · All checks planned

## Delivery plan and progress

Use the [Discovery decision](01-discovery.md#discovery-plan) to confirm the command-recall scenarios for the prototype. The milestones cover [MVP requirements F-01 through F-05](02-product.md#scope-and-prioritization) and use the [proposed SwiftUI and JSON architecture](03-architecture.md#decision).

| Milestone | Deliverable and exit criteria | Status | Evidence to capture |
|---|---|---|---|
| M1 · Save and retrieve a command | Create and edit a fish in the stationary view. Quit and reopen the app, find the intended fish by text and project, and copy its body with whitespace intact. Pass T-01 and T-02. | Planned | A clean-checkout run guide, automated test results, and a short capture-to-copy demo. |
| M2 · Complete the local lifecycle | Release, restore, and permanently delete fish from the local collection. Verify that real file writes, failed saves, and restarts leave the visible state consistent with the saved file. Pass T-03 through T-07. | Planned | Local repository and restart test results, including failure and interruption outcomes. |
| M3 · Deliver the accessible aquarium | Select a moving text fish or a stationary result, pause motion, and toggle the ASCII ornament. Run the 50-fish protocol, record a baseline, and verify the resulting performance budget. Pass T-08 through T-10. | Planned | Raw timing and resource measurements, profiling traces, and keyboard and VoiceOver notes. |
| M4 · Verify the MVP candidate | Build from a clean checkout, repeat the core flow on the development Mac and the proposed minimum macOS version, and review the [product validation gates](02-product.md#roadmap-and-decision-gates). Record the build, supported versions verified, and remaining issues. | Planned | Build and test report, one-workweek usage log, and a link to the reviewed commit or release candidate. |

## Reproducible setup

- **Build.** Record the project and scheme names, exact Xcode build, macOS version, and clean-checkout build, run, and test commands with the first working app. Treat macOS 14 Sonoma as the proposed minimum until tested.
- **Test storage.** Run each repository test against a fresh temporary directory. Use a disposable test app data location for relaunch and profiling runs. Load fixtures through the real JSON repository and keep the fixture and build revision with the results.
- **Synthetic collection.** Prepare one repeatable version 1 fixture with 50 active fish and stable UUIDs. Use 20 commands and 10 each of reminders, tasks, and ideas. Assign 20 fish to Sample App A, 20 to Sample App B, and leave 10 without a project. Include short and long titles, accented text, emoji, a right-to-left title, similar command names, and multiline bodies. Give one fish in each sample project the title *Check current branch* with distinct bodies and known IDs.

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
| T-08 | F-04 · Frame pacing and interaction | Run the 50-fish protocol in moving, paused, and hidden modes. Check selection at the reference and narrow window sizes. | The right details open from the tank and list. Titles remain legible or truncate predictably. The stopped-motion and performance checks below pass. | Profile and manual interaction check |
| T-09 | F-01–F-04 · Accessible workflow | Use keyboard only, then VoiceOver, to create, find, copy, edit, and release a fish and access restoration. Repeat with Reduce Motion on. | Labels include the full title and category. Focus moves to details and returns to a usable control. Pause and Reduce Motion stop swimming and skip hatch and release effects while actions remain available. | Manual on macOS |
| T-10 | F-05 · Ornament | Toggle the built-in ASCII ornament with 50 fish outside the measured runs and select a fish near it. | The ornament shows and hides, and adjacent fish and stationary controls remain operable. | Manual on macOS |

For T-02, use a command body containing tabs, blank lines, trailing spaces, a final newline, and non-ASCII text. Compare the bytes of the decoded body string across the round trip. JSON escaping can change the serialized representation of the same text.

## Animation protocol · 50 fish

1. **Fix the conditions.** Use the same test Mac, profile build, fixture, display refresh rate, and a reference window of 1,000 by 700 points. Record the Mac model and chip, macOS and Xcode builds, commit, animation cadence setting, window size, and ornament state. Leave the ornament enabled for the recorded runs. Use a narrower window for the separate selection and clipping check.
2. **Measure idle behavior.** Record three 60-second runs for each mode with 10 seconds to settle before recording. Use the aquarium visible and moving, visible with **Pause Motion**, and the app hidden. Keep search, selection, and fixture constant. Capture animation update count and average process CPU usage for each run, plus the count and total duration of frame hitches where available. Label any timing based on timeline updates as update cadence. Inspect expensive SwiftUI updates or main-thread work in Instruments. [Apple · SwiftUI performance](https://developer.apple.com/documentation/xcode/understanding-and-improving-swiftui-performance), [Apple · Detecting animation hitches](https://developer.apple.com/documentation/xcode/improving-app-responsiveness/)
3. **Measure retrieval under motion.** In separate visible runs, search for *current branch*, filter to Sample App B, open its result, and copy its text. Repeat five times with motion enabled and five times paused, resetting the query and details between attempts. Count correct results and record time from applying the search and filters to the intended result becoming available, and from opening the result to its details becoming available. Keep per-attempt data and report the median and slowest result for each mode.
4. **Check transitions.** Pause and resume mid-swim, then hide and show the app. Confirm that the fish resume from where they stopped and that selection still opens the correct fish. With Reduce Motion enabled, save and release a fish to check that those changes are immediate. Start these functional checks from a fresh copy of the fixture.

Pass the functional check when each retrieval selects and copies the right fish, moving fish and results share the same details, and paused and hidden runs show zero recurring swim updates after settling. Motion during an idle run leaves the fish file unchanged. After the first traces, record the acceptable hitch and interaction-latency budget for the reference Mac. Repeat the same runs against that budget before closing M3. Keep these engineering timings alongside the build record. The [product experiment](02-product.md#product-success-criteria) measures how people perform the task.

## Process-interruption protocol

1. Start with a verified saved snapshot in a disposable directory and prepare one identifiable edit. In a test build, stop at a checkpoint immediately before the atomic write. Terminate the test app, then relaunch and compare the decoded file with the complete previous snapshot.
2. Repeat with a checkpoint after the atomic write returns and before the UI reports success. After relaunch, the complete edited snapshot should load. Run a regular save through confirmation and relaunch to verify the same outcome.
3. Attempt to terminate while the actual atomic write is in progress. Use a disposable stress fixture if the write window is too short to observe with 50 fish. Compare the entire decoded file with the expected previous and edited snapshots. Record when termination was observed. Mark the during-write case unverified if the timing could not be confirmed.

Any partial document, missing previously committed record, or discrepancy after a confirmed save fails this protocol. The deterministic checkpoints verify both sides of the commit boundary. Retain those results separately from the during-write stress attempt.

## CI, release, and evidence

Once the build is reproducible, run deterministic repository and search tests with the macOS build checks. Keep hardware profiling, VoiceOver, clipboard, and process-interruption checks in the local verification report.

Record each run's date, commit, test ID, environment, fixture, and result. Include the version and build validation in the release record once an artifact exists. Link the fixture, test output, traces, and synthetic demo from the evidence index.

## Current limitations

The build setup, timings, platform compatibility, and recovery results are pending. The 50-fish baseline will describe the recorded hardware and fixture. Verify the proposed minimum OS before publishing compatibility and record the profile machine alongside performance claims.
