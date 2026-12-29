# 01 · Problem discovery

**Project** · Desktop Memory Aquarium  
**Last reviewed** · 2026-12-29  
**Stage** · Discovery

## Context and origin

I use the terminal frequently as a developer and sometimes forget commands I have used before. Could I keep commands I want to reuse where I can recognize them and get back to my work quickly?

The proposed macOS app represents saved text as moving fish. Each fish holds related text with a category and an optional project. Reminders, tasks, and ideas could use the same format. Command recall is the first use case to investigate because it comes from my own experience.

## Users and jobs to be done

| User or segment | Task they need to accomplish | Potential friction | Evidence |
|---|---|---|---|
| Mac developer who uses the terminal frequently | Recover a previously used command and reuse it in the right project | The purpose may be easier to remember than the exact command or its flags | I have reported forgetting commands. Frequency, impact, and project-specific mistakes are unmeasured. |
| The same developer during day-to-day work | Capture a reminder, task, or idea and find it later | A quick note can lose its project context or be forgotten after capture | Proposed use cases. Their frequency and need for a shared tool are untested. |

## Current workflow

1. A terminal task calls for a command the developer has used before.
2. The developer tries to recall its exact text. This is where I have noticed friction.
3. When recall fails, the developer may search shell history, project docs, or personal notes. Which paths people actually use and how often they switch between them are open questions.
4. The developer identifies the correct command and context before returning to the task. Measure how long this takes and whether it requires a retry.

## Evidence and assumptions

| ID | Finding or assumption | Type | Source | Next check |
|---|---|---|---|---|
| D-01 | I sometimes forget commands during frequent terminal use. | First-person report | Project brief, December 2026 | Log occurrences and the time or steps needed to recover. |
| D-02 | Some Mac developers repeatedly need to recover commands that their usual tools make hard to find. | Hypothesis | Inferred from D-01 | If exploring a wider audience, ask participants to walk through a recent instance using their current tools. |
| D-03 | A title and project tag help distinguish similar commands when the syntax is fuzzy. | Hypothesis | Proposed product design | Compare retrieval of similar snippets across two sample projects. |
| D-04 | Text, color, and spatial cues in an aquarium can make saved items easier to recognize. Motion may also make items harder to read or select. | Hypothesis | Proposed aquarium interaction | Compare the aquarium with a stationary list using the same content and search. |
| D-05 | Reminders, tasks, and ideas benefit from the same quick capture and retrieval flow. | Hypothesis | Additional cases in the project brief | Collect examples and identify which cases need behavior such as scheduling or completion. |

## Problem statement

When a developer on macOS remembers what a command does but forgets its text, recovering the right command can interrupt a terminal task. The initial focus is on commands the developer expects to use again. How often the interruption happens and what it costs are still open questions.

## Existing alternatives and constraints

| Alternative to test | Where it may work well | Gap to investigate |
|---|---|---|
| Shell history or reverse search | Retrieving a recent command when part of its text is known | Finding a command by purpose or project when its text is fuzzy |
| Project README or runbook | Sharing canonical commands with teammates | Capturing a personal reminder or finding a command across multiple projects |
| Notes or a snippet manager | Keeping searchable text with labels | Whether a separate capture habit fits terminal work and whether an aquarium adds any value to an already effective workflow |

The target platform is macOS. Capture and retrieval should be usable during focused work, including with a keyboard and with motion paused. Use synthetic command text in public research materials. Shell history, screenshots, and project names can contain private information.

## Why this is worth solving

If the need recurs often enough, a short title and project tag could make a command quicker to recover than searching for a remembered fragment. The aquarium is worth developing if people can use it comfortably during real work and can point to a visual cue or reason to return. If their current workflow is already reliable and captures enough context, revisit the command use case before investing in desktop effects.

## Discovery plan

| Step | Method | What it informs |
|---|---|---|
| Establish a personal baseline | For one workweek, log each time I need to look up a command I have used before. Record what prompted the search, the method, elapsed time, and whether I found the right command. | How often the problem arises and which two scenarios to prototype first. |
| Compare workflows, if exploring a wider audience | Invite Mac developers who use the terminal frequently to walk through a recent occurrence, including their existing tools and what they remembered. | Which retrieval gaps recur beyond my workflow and whether project context matters. |
| Test the product form | Use paired tasks from my workflow with synthetic commands and similar titles across two projects. Compare retrieval in an aquarium and a stationary list with the same content and search. Alternate the presentation order. | Whether the aquarium helps recognition, interferes with retrieval, or mainly changes how the experience feels. |

Use the personal baseline to identify two representative command scenarios for the prototype. If examples are sparse, extend the diary or revise the use case. The [validation plan](06-validation-and-learning.md#experiment-design) defines how to compare my own workflow before and after the MVP. An optional external round can help evaluate a wider audience.

The [product definition](02-product.md) specifies the tasks and proposed success criteria. Add results to the evidence index when there is material to share.

## My contribution

I identified the command recall problem in my own workflow and proposed the aquarium as a way to keep reusable text nearby. The personal baseline and prototype comparison are planned.
