# 02 · Product definition and MVP

**Last reviewed** · 2026-12-29  
**Stage** · Concept, proposed MVP

## Product vision and value proposition

Desktop Memory Aquarium is a macOS aquarium made of the text you want to keep handy. A fish swims with its title visible. Select it to read, edit, or copy the full text at rest. A developer can save a command under a name they remember, find it by purpose or project, and paste it back into the terminal when needed.

One fish holds a title and one body of related text. The body can contain several lines, such as a small group of commands for the same job. Each fish has one category (Command, Reminder, Task, or Idea) and an optional project tag. In the tank, the title forms the readable part of a character-based fish silhouette. Each category has a color and a text label.

## MVP hypothesis

If a Mac developer saves a reusable command with a memorable title and optional project, they can retrieve the right text accurately when they remember its purpose but forget the syntax. The aquarium may add recognition cues or make the collection worth revisiting. The [discovery plan](01-discovery.md#discovery-plan) establishes current workflows. The prototype tests retrieval and the effect of presentation separately.

## Scope and prioritization

| ID | Capability | Priority | Reason and acceptance criterion |
|---|---|---|---|
| F-01 | Create and edit a fish | MVP | Save a nonblank title and body, select a category, and optionally assign a project tag. Reopening the aquarium shows the saved fish. Editing a fish updates it in place. Canceling an edit preserves the last saved version. |
| F-02 | Find and copy a fish | MVP | Search a stationary list by title or body text and filter by category or project. Opening a result shows its full body. Copy Text preserves whitespace and line breaks and gives visible confirmation after copying. |
| F-03 | Release, restore, or delete a fish | MVP | Release moves the fish out of the aquarium and active search into Released Fish. Restore brings back the same text and tags. Delete Permanently in Released Fish requires confirmation and removes the item. |
| F-04 | Show an aquarium with readable moving fish | MVP | Saved fish display their title as part of a moving silhouette. Selecting a fish opens the same stable details as selecting a list result. Pausing the aquarium keeps every action available. |
| F-05 | Place an ASCII art decoration | MVP | Toggle a built-in ornament from the aquarium view. The ornament leaves fish controls and search available. |
| F-06 | Use the real desktop as scenery | Prototype concept, later scope | Explore the Dock as a reef and folders as shelters. First test the composition with mock desktop elements, then validate how it would behave alongside the actual macOS desktop. |
| F-07 | Schedule reminders, complete tasks, and arrange the tank | Later | The MVP treats reminders, tasks, and ideas as tagged text. Review demand for due dates, notifications, completion, and a decoration editor after observing capture and retrieval. |

The MVP is a single-user, local aquarium. Terminal history import, command execution, cloud sync, and collaboration are outside its scope.

## User journey and experience

1. **Hatch a fish.** Open the aquarium and choose **New Fish**. For example, save *Check current branch* with the body `git branch --show-current`, category Command, and project Sample App. After the first successful save, an egg hatches and the fish joins the tank. Closing a changed draft offers a chance to keep editing or discard it.
2. **Find and inspect it.** Later, type *branch* into the stationary search or filter by Sample App. Select the fish in the aquarium or from the results to open its details. **Copy Text** copies the saved body to the clipboard. The user pastes it where they need it.
3. **Tend the fish.** Choose **Edit** from the details to update text or tags. The updated title and category appear in the aquarium after saving. If saving fails, show the error and keep the draft available for retry.
4. **Release it.** Choose **Release Fish** from the details. The fish swims away when motion is enabled, and the interface explains where to recover it. Released Fish offers **Restore** or **Delete Permanently**. Confirming permanent deletion removes the fish from Released Fish after a successful save.

The empty aquarium offers **New Fish**. An empty search offers **Clear Filters** when filters are active and a way to clear the query. If there is a copy error, keep the text selectable in details. If a release, restore, or delete fails, show the error and keep the last saved state visible.

### Aquarium interactions

| Interaction | Behavior | Scope |
|---|---|---|
| Swim | Fish drift with their titles visible. Their movement can give the tank character while the stationary list keeps every active fish reachable. | MVP |
| Approach the glass | A selected fish settles into view and a stationary detail panel opens. Closing the panel returns focus to the selected fish or, after release, to the next result or **New Fish**. | MVP |
| School together | In the aquarium, fish matching a selected category or project gather in one area. The fixed list displays the same matches. With motion paused, matches can be highlighted in place. | Prototype experiment for filters |
| Still water | **Pause Motion** stops swimming and skips hatch and release animations. The aquarium remains interactive. | MVP |
| Tap the glass | Clicking open water creates a brief ripple. Nearby fish turn toward it and resume swimming. Selection and data stay as they were. | Optional prototype experiment |
| Swim around shelter | Fish pass around a folder-shaped shelter or along a Dock-shaped reef. Use illustrated stand-ins to explore the composition. | Prototype experiment for the desktop setting |

The first decoration can be a small ASCII art plant or rock. Place decor away from the stationary controls and keep selected titles readable.

~~~~text
  \ | /           ____
   \|/          _/    \_
    |          /________\
~~~~

## Requirements beyond features

| Concern | Requirement or target | How to validate |
|---|---|---|
| Accessibility | Support the complete create, search, copy, edit, and release flow by keyboard. Use labeled controls, readable contrast, and category names alongside color. Respect the macOS Reduce Motion preference and offer an in-app pause. | Walk through the flow with the keyboard, VoiceOver, and Reduce Motion. |
| Privacy | Store fish locally for the MVP. Keep full text in the detail view and copy only on user action. Use synthetic fish in public demos. | Check what is displayed in the aquarium, shown in the detail view, and written to the clipboard. |
| Responsiveness | Keep search and opening details usable while fish move. Measure on a documented test Mac before setting a performance budget. | Run a retrieval task during animation with a 50-fish synthetic collection and record slowdowns. |
| Reliability | Preserve saved text and tags across app reopen. Preserve an unsaved draft if saving fails. | Reopen the app after saving, releasing, and restoring sample fish. Compare copied text with the original multiline body, including whitespace. |

## Product success criteria

The [primary validation plan](06-validation-and-learning.md#metrics-and-decision-criteria) defines success in my own workflow. The targets below apply to an optional five-person prototype round if the project explores a wider audience. In that round, test two comparable command retrieval tasks per presentation with synthetic content.

| Metric | Definition | Baseline | Proposed target | Measurement method |
|---|---|---|---|---|
| Correct retrieval | Participant finds the intended command for the requested project and selects the correct text to copy on both aquarium tasks, without prompting | To measure with the stationary list | At least four of five participants | Compare the selected text with the expected text. Record wrong selections, retries, and incomplete tasks. |
| Retrieval time | Time from receiving the task to selecting the correct text to copy | To measure with the stationary list | Aquarium median at or below list median on paired successful tasks | Use comparable tasks, vary presentation order, and report the times alongside failure counts. |
| Capture and lifecycle | Participant saves a fish, edits its tag, releases it, and finds how to restore it | To measure in the first prototype | At least four of five participants complete the flow unaided | Observe the path and ask participants what they expect Release Fish to do before they click it. |
| Value of the aquarium | Participant names a specific visual cue that helped recognition or a specific reason they would return to the aquarium | To compare with the stationary list | At least three of five participants | Ask after both presentations. Record the reasons and check them against what happened during the tasks. |

## Roadmap and decision gates

| Stage | Learning or objective | Exit condition | Response if the condition is unmet |
|---|---|---|---|
| Discovery | Understand when command recall interrupts my work | Use the [personal baseline](01-discovery.md#discovery-plan) to identify two representative command scenarios. | Extend the diary or revisit the use case based on the recorded episodes. |
| Prototype | Test whether the tank and lifecycle work in my workflow | Try the [paired retrieval tasks](06-validation-and-learning.md#experiment-design) and check that I can save, edit, release, and restore a fish. Record which behaviors help or interfere. | Simplify motion, labels, or the lifecycle based on the observed difficulty, then retest. |
| MVP | Deliver the local capture-to-copy flow on macOS | Verify the MVP acceptance criteria and review [one workweek of personal use](06-validation-and-learning.md#experiment-design) against the discovery baseline. | Fix friction in capture and retrieval before expanding into desktop integration or scheduling. |

## My product decisions

- **Start with commands.** They give the project a concrete job to measure. The other categories let people test whether the same capture flow fits related text.
- **Keep a stationary path through the moving tank.** Showing titles on moving fish keeps text central to the aquarium. A stable list and detail view make keyboard use and copying predictable.
- **Make release reversible.** Releasing has visible consequences in the tank and lets the user recover saved text. Permanent deletion has its own explicit action.
- **Test desktop scenery with stand-ins.** A mock Dock and folder shelter let us judge the idea before choosing how the aquarium should live on the macOS desktop. The MVP opens in its own view. A later desktop presentation should let users launch apps and open folders as usual.
