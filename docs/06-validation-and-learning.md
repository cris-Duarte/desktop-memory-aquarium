# 06 · Outcomes, validation and learning

**Last reviewed** · 2026-12-30

**Stage** · Personal validation pending

**Primary user** · Project owner

## Validation question

When I forget a terminal command I have used before, does the aquarium help me recover the right text and return to work? Does the moving view help me recognize what I saved, and do I choose to use it again during a normal workweek?

My day-to-day workflow is the basis for the MVP decision. Feedback from other Mac developers can surface unfamiliar workflows or usability issues and inform a later decision about a wider audience.

## Experiment design

| ID | Method | Comparison and decision |
|---|---|---|
| E-01 · Current workflow | For one workweek, log each eligible command recall episode while using my usual tools. Record days with zero episodes. Identify two representative situations to bring into the prototype. | Establish frequency, current success and elapsed time, and which details I typically remember. |
| E-02 · Aquarium and list | Try four matched pairs of retrieval tasks with synthetic commands. Use an aquarium with its stationary search and a list-only presentation with the same collection, search, and filters. Start each task with the same query and selection state. Use a different, comparable target for each presentation and alternate which presentation comes first. | Compare correct selections and elapsed time, then record the path I took and which cue helped or got in the way. Use the result to choose how prominent motion should be. |
| E-03 · MVP in daily work | Use the app for one comparable workweek on my usual Mac. At the start, record the small set of familiar commands I choose to save. Log each eligible episode, including times I go straight to my usual tools. Flag whether the fish was saved before the search and capture which tool eventually resolved it. | Compare with E-01 using similar tasks. Identify voluntary reuse, missing fish, and friction from search, tagging, or motion. |

An **eligible episode** begins when I need an exact command I have used before and have to look it up. Start timing when I begin the lookup and stop when the correct command is ready to use or I abandon the search. Count a switch from the aquarium to shell history or notes as part of the same episode. Record elapsed seconds when measured and mark untimed or interrupted episodes. Keep those episodes in the outcome counts.

In E-03, record whether I used the menu or shortcut, a fish or the result list, and whether I could return directly to Terminal. Note screen sharing, full-screen work, distracting movement and occasions when I paused or hid the aquarium. Keep the log local and omit desktop names, icon locations and command bodies. The [synthetic engineering runs](04-delivery-and-quality.md#desktop-verification) do not count as personal recall episodes.

For E-02, time from reading the prompt to finding the correct text ready to copy. Record the selection path, retries, and any unfinished tasks.

Record the dates for each phase, the app build and macOS version when applicable, and any meaningful difference in workload. If a week yields too few comparable episodes, continue the log or report the comparison as inconclusive.

## Metrics and decision criteria

| Metric | How to count it | Proposed interpretation or target |
|---|---|---|
| Recall opportunities | Eligible episodes per workday. Include days with zero. | Indicates how often the MVP has a chance to help. |
| Correct retrieval | Correct commands ready to use divided by all eligible episodes. Count direct aquarium success, direct success with usual tools, success after switching tools, and unresolved episodes. Record wrong selections and confirmed wrong copies separately. | Aim to maintain or improve the overall success rate from E-01. Review any wrong copy to identify what led to it. |
| Time to recover | Median elapsed seconds for comparable, timed, successful episodes. Include time spent in fallback tools. Show the number timed, untimed, and unsuccessful alongside each median. | Aim for the E-03 median at or below E-01. Use at least five comparable timed successes per period for a personal timing comparison. |
| Voluntary reuse | Count real-work episodes where I chose the aquarium and recovered the correct command there without switching tools. Count the distinct workdays involved. | At least three successful episodes across two workdays in E-03 is an initial target for my own workflow. |
| Coverage and fallback | Count eligible episodes with a fish already saved, aquarium attempts, and switches to usual tools. Record why I switched or skipped the aquarium. | Distinguish commands I chose to leave unsaved, friction while saving, and difficulty finding a saved fish. |
| Capture friction | Record seconds from opening New Fish to a successful save, and count canceled or failed attempts. Note the reason for each. | Use repeated hesitation, extra steps, or failures to prioritize the next change. |
| Contribution of the aquarium view | In E-02, compare correct selections and paired times. In E-03, record the path used, any visual cue that helped, and moments when I paused motion or switched to the list. | Keep the animated presentation prominent if it offers a concrete benefit while retrieval remains as reliable and timely as in the list. |

Keep reminders, tasks, and ideas as secondary observations. Record when I save one and later act on it or refer back to it. Review those examples when deciding whether a category needs its own behavior. The [delivery checks](04-delivery-and-quality.md#acceptance-and-test-matrix) cover storage integrity, clipboard fidelity, accessibility, and performance alongside this product study.

## Recording feedback

### Episode log

Keep a private local note. Enter one row just after each episode, including cases where I chose my usual tools. Use project aliases and command IDs so the record can be summarized safely.

| Date, phase, and episode | Task and project alias | Fish saved at start | First method and any fallback | Seconds and outcome | Cue or friction |
|---|---|---|---|---|---|
| Example only · E-03 · 01 | Check the current branch in Sample App B | Yes | Aquarium list → shell history | 32 s, recovered after switching | Two items had the same title and I missed the project filter. |

For each capture attempt, note the category, elapsed time or untimed status, whether it was saved, canceled, or failed, and the reason. Note any interruption or unusual workload at the end of the day. If I collect feedback from someone else, record an anonymous participant label, the build, the task, what they did, and their explanation. Obtain consent for recordings or public quotes.

### From observation to decision

Review the log at the end of each week. Group observations about the same moment in the workflow. For each change considered, link the relevant episodes, record the interpretation as a hypothesis, and define how to retest it.

| Observation and evidence | Interpretation | Decision and next check | Status |
|---|---|---|---|
| Example only · E-03 · 01 missed the correct project after seeing duplicate titles. | The project context may be too easy to miss in results. | Try showing the project alongside the title. Repeat two comparable ambiguous lookups and record correctness and retries. | Example, untested |

Keep raw logs private. Publish summarized counts, timings, anonymized findings, and synthetic screenshots or reproductions in the evidence index. Use a [GitHub issue](https://github.com/cris-Duarte/desktop-memory-aquarium/issues) for an actionable finding that can be reproduced publicly with synthetic text.

## Results and interpretation

| Evidence | Summary to record after running it | Status |
|---|---|---|
| E-01 · Baseline | Dates and workdays, episodes, correct and unresolved counts, timed sample and median, two representative situations. | Pending |
| E-02 · Prototype | Build or prototype version, correct selections and paired times by presentation, useful visual cues, and pain points. | Pending |
| E-03 · Daily use | Dates and build, outcomes and time against baseline, saved-fish coverage, reuse days, fallbacks, capture friction, and decisions. | Pending |

Compare episodes with similar work and project context. Report raw counts and the size of each timing sample. Interpret the before-and-after numbers in light of familiarity with the commands, the initial saved collection, and the fact that I designed the app. Treat the diary as evidence about my workflow. Report synthetic tasks and any external observations under their own methods and results.

## Retrospective and next iteration

- **Continue the MVP** if I return to it voluntarily, recover commands accurately, and the comparable lookup times meet the proposed target. Record one example of where it helped during real work.
- **Improve capture or search** if the log repeatedly shows missing fish, missed project context, or reliance on fallback tools. Pick the most frequent friction and repeat the affected scenario after the change.
- **Adjust the motion** if I repeatedly pause the aquarium, lose a target, or get better results in the stationary list. Check whether slower motion or a calmer default addresses the observed problem.
- **Follow up on incorrect or lost text** as soon as it appears. Preserve a synthetic reproduction and verify the fix against the delivery test matrix.

At the review, record what worked, what surprised me, and the next decision with links to the episodes that informed it. Run the same check after the change and add the result to the feedback entry.
