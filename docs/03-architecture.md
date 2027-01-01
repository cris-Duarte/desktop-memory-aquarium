# 03 · System design and architecture

**Last reviewed** · 2026-12-30

**Status** · Desktop implementation with [measured results and open checks](04-delivery-and-quality.md#desktop-verification).

## Decision

Use AppKit for transparent desktop surfaces, the menu bar, global shortcut and temporary fishing panels. SwiftUI supplies the fish artwork, accessible selection, search, details and editing. A shared motion clock drives all screens. Keep the existing Foundation repository, versioned JSON and explicit pasteboard action.

Use **macOS 14 Sonoma** as the provisional deployment target. It supports SwiftUI Observation for application state and keeps SwiftData available as an alternative if storage needs change. Compatibility at the minimum target is pending verification. [Apple · Managing model data in SwiftUI](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app), [Apple · SwiftData ModelContainer](https://developer.apple.com/documentation/swiftdata/modelcontainer)

## Goals and constraints

The [MVP](02-product.md#scope-and-prioritization) needs legible, selectable fish, a stationary keyboard-accessible path to the same text, and reliable local capture, editing, release, restoration, and deletion. Copying a command must preserve its saved whitespace and line breaks.

The app owns one collection across Spaces, with one desktop surface per extended display. The 50-fish fixture measures both full density and constrained capacity. The original M3 window measurements remain a historical baseline.

## System context

The aquarium and stationary list use the same committed collection and open the same detail view. The application state owns drafts, selection, and search. One repository owns persistence.

```mermaid
flowchart LR
  User["Mac user"] --> Menu["Menu bar and shortcut"]
  Menu --> Views
  Geometry["Screens, Dock and Finder coordinates"] --> Motion["Shared motion clock and depth order"]
  Motion --> Tank["Desktop fish and frozen fishing targets"]
  User --> Views["List, details and editor · SwiftUI"]
  Tank -->|Select fish by ID| State["Application state"]
  Views <-->|Committed fish and user actions| State
  State -->|Titles, categories and selection| Tank
  State <-->|Load or commit a mutation| Store["Local repository · serialized I/O"]
  Store <--> File[("Application Support · aquarium.json")]
  Views -->|Copy Text| Clipboard["macOS pasteboard"]
```

## Desktop and fishing

- **Desktop.** Keep transparent, non-key windows above the wallpaper and below icons. Join desktop Spaces. Restrict input to the visible fish and keep the decoration and empty water click-through. Validate the native pointer routing before enabling desktop copy. Use global screen points for routes and translate for each display. Cross only a shared edge with sufficient clearance. [Apple · Spaces](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallspaces), [Apple · Screen geometry](https://developer.apple.com/documentation/appkit/nsscreen/screens)
- **Fishing.** Freeze the existing scene, show accessible targets and one keyboard-focused floating panel. Both routes resolve the same UUID. Esc dismisses fishing and restores the previous motion policy. Keep the editor draft independent of panel lifetime. The menu bar app registers a single configurable Carbon hot key and unregisters it during full-screen presentation. It does not monitor general keystrokes. The menu remains available for shortcut conflicts. Respect full-screen presentation before taking focus. [Apple · Presentation options](https://developer.apple.com/documentation/appkit/nsapplication/currentsystempresentationoptions)
- **Scenery.** Infer the Dock boundary from the usable frame. Leave the activation edge free when auto-hidden. Request Finder Automation when the user enables **Use Finder Icons…**. Send two grouped Apple events for desktop positions, one for folders and one for all items. Poll every five seconds while enabled and visible outside fishing. A failed read stops polling until retry or a later refresh. Read groups of folder and item positions off the animation path, retain only geometry in memory and drop stale geometry on failure. No file contents, paths, names, screen captures or Accessibility privileges are needed. Bounds, stacks, hidden icons and Dock magnification require real-world checks. [Apple · Visible frame](https://developer.apple.com/documentation/appkit/nsscreen/visibleframe), [Apple · Automation](https://support.apple.com/guide/mac-help/mchl108e1718/mac)
- **Depth.** Capacity depends on geometry. Maintain a queue of active IDs. Every five seconds of active motion, the longest-visible fish yields to the longest-waiting fish. A one-second fade on either side hides the exchange. Switch identities once per transition. Fishing makes the current occupant legible and stops the clock. The search index always covers all active IDs. Geometry, animation and rotation never write the store.

### Routes and hit targets

Derive the animal from the saved category. All species retain the same UUID, text, category filter and clipboard flow. Reuse the swim routes for fish, rays and octopuses. Give crabs a separate route along the usable edge of the Dock and near the protected bounds of Finder icons. When scenery is unavailable, use free desktop edges. Rotate the crab places when the tracks are full and keep the entire collection searchable.

Use the same compact title layout for crabs and octopuses on the desktop and in fishing. The layout defines their silhouette bounds and gives the desktop click area enough height to cover all three title lines. The copy action resolves the complete saved body by UUID.

`SwimMap` places candidate centers in usable screen space. It reserves the footprint of each 172 × 30 point fish, a small sway margin, ASCII art and approximate icon bounds. Neighbors connect only when a whole fish can pass. Each swimmer reserves its origin and destination until the current leg ends. The map leaves about a fifth of its sites free for movement. An offset or stacked display can share a passage. Disconnected edges have no route.

On entering fishing, freeze the scene and hide the desktop artwork. Open a fishing window on each connected display using its own active Space placement. A fish straddling a display boundary or covered by the search panel moves to a nearby free target on one screen. If the panel leaves insufficient room, the list still includes the entire collection. The underlying swim clock resumes at its previous time. A screen reconfiguration can rebuild the routes, while search, selection and the draft belong to the model.

Finder's desktop input window spans the screen. Keep the artwork below it and place a small, non-key window inside the title area of each unobstructed fish, just above Finder. Windows, the Dock and the menu bar remain above the hit targets. Activate these targets after a successful icon geometry read. When a read fails, retire the targets and keep fishing available. An icon move is reflected when Finder's coordinates next refresh.

Use the rendered pose to locate desktop targets and reuse the windows across fish and drawing ticks. Poll the current pointer position while exposed fish can receive clicks and keep targets only in its vicinity. Pausing stops drawing updates and leaves the pointer check available for access to stationary fish. Complete a click when it begins and ends on the same fish within a small pointer movement threshold. Desktop and fishing share the saved body lookup by UUID. Close fishing after a successful copy and keep it open on failure so the search remains available.

Allow diagonal travel when the full silhouette clears the route and neighboring swimmers. Blend the heading through a short turn. Project the title through the same bend and profile compression as the fish and use that projection for its click area. Restore comfortable reading on both sides of the turn. Use cached artwork and the shared clock for tail, fin, leg and tentacle movement.

## Rendering and animation

| Option | Strength | Cost and fit for the MVP |
|---|---|---|
| **SwiftUI artwork and Core Animation layers** | The current desktop build caches both directions at each screen’s backing scale. A shared 30 Hz timer updates positions, scale and opacity on each visible surface. | Keeps repeated layout work out of the swim loop. Fishing swaps the artwork for native SwiftUI buttons with the same IDs and full accessible titles. |
| **SwiftUI `Text` and `Button` with `TimelineView`** | Native controls carry a title, accessibility label, and selection action. The stationary list and tank can share the same selection state. | Layout and view updates may become expensive at higher counts. The M3 window established a baseline for this approach. [Apple · TimelineView](https://developer.apple.com/documentation/swiftui/timelineview), [Apple · SwiftUI performance](https://developer.apple.com/documentation/xcode/understanding-and-improving-swiftui-performance) |
| **SwiftUI `Canvas` with `TimelineView`** | Draws text and shapes in one surface. A candidate for decorative layers such as ripples and a denser background. | Individual drawing elements need separate hit testing and accessible controls. Use ordinary SwiftUI text for the built-in ASCII ornament first. [Apple · Canvas](https://developer.apple.com/documentation/swiftui/canvas) |
| **SpriteKit in SwiftUI via `SpriteView`** | A 2D scene with label nodes, animation, and physics. A candidate for denser motion or richer interactions such as fish steering around obstacles. | Requires a bridge between scene nodes and SwiftUI selection, focus, and pause state. Each fish must keep a stable identity across both. [Apple · SpriteView](https://developer.apple.com/documentation/spritekit/spriteview), [Apple · SpriteKit](https://developer.apple.com/documentation/spritekit), [Apple · Adding text to a scene](https://developer.apple.com/documentation/spritekit/adding-text-to-a-scene) |

- **Draw text as text.** Build the silhouette with monospaced fin and tail characters, a visible title, and category styling. Reverse the fins when swimming direction changes and keep the title readable left to right or in its natural writing direction. Truncate visually when space is tight and expose the full title in the accessibility label and details.
- **Keep one clock in the tank.** Calculate bounded 2D positions from each fish's stable ID, monotonic elapsed active time, and available view size. Account for the entire title and fins during obstacle avoidance. Only the drawing surfaces update at swim cadence. Search and the editor update independently when their inputs change. [Apple · Animation timeline schedule](https://developer.apple.com/documentation/swiftui/timelineschedule/animation%28minimuminterval%3Apaused%3A%29)
- **Pause in place.** Freeze elapsed animation time when the user pauses, macOS Reduce Motion is enabled, during fishing, or when the aquarium is hidden. Another app taking focus must not freeze a visible aquarium. Resume from the frozen time. Use immediate visual changes for hatch and release while paused, and keep selection and copying available. Check keyboard focus and VoiceOver with the tank moving and paused. [Apple · Reduce Motion environment value](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion)
- **Resolve by ID.** Fish targets copy their exact saved text. Stationary results select the same records for reading and editing. Released fish leave desktop copy and active search as soon as the repository commits the change.

## Local persistence

| Option | Strength | Cost and fit for the MVP |
|---|---|---|
| **Versioned JSON with Foundation `Codable`** | A small file and stable IDs make the lifecycle easy to inspect and test with fixtures. In-memory text search is straightforward at the proposed size. | Rewrites the collection on each saved mutation. The app owns validation, version handling, and write serialization. Choose this for the first release. [Apple · JSONEncoder](https://developer.apple.com/documentation/foundation/jsonencoder), [Apple · Atomic writes](https://developer.apple.com/documentation/foundation/nsdata/writingoptions/atomic) |
| **SwiftData** | Managed models, queries, persistence, and schema evolution through a model container. | An explicit save flow still needs draft isolation and failure handling. Revisit it if relationships or store-backed queries become important. [Apple · ModelContainer](https://developer.apple.com/documentation/swiftdata/modelcontainer), [Apple · ModelContext](https://developer.apple.com/documentation/swiftdata/modelcontext) |
| **SQLite** | Explicit transactions, indexes, and incremental updates for larger collections or richer queries. | Adds responsibility for SQL schema, migrations, and Swift mapping. Consider it when query or write workloads justify that control. [SQLite · Transactions](https://sqlite.org/transactional.html), [SQLite · Query planning](https://sqlite.org/queryplanner.html) |

Store `aquarium.json` in a bundle-specific subdirectory resolved from Foundation's Application Support URL. Use `UserDefaults` for motion, decoration, the shortcut and Finder opt-in. Hiding the aquarium lasts for the current session. The file is the source of saved fish. Load it once at startup, then search the committed snapshot by title or body and filter by category and project. [Apple · Application Support directory](https://developer.apple.com/documentation/foundation/url/applicationsupportdirectory), [Apple · UserDefaults](https://developer.apple.com/documentation/foundation/userdefaults)

## Data model and contracts

| Field | Contract |
|---|---|
| `schemaVersion` | Integer at the top of the file. Read it before decoding records. The first format is version 1. |
| `id` | Unique, stable UUID assigned when a fish is created. Editing, releasing, and restoring keep the same ID. |
| `title` and `body` | Required, nonblank strings. Validate the body without trimming it. Save and copy the exact string, including tabs, blank lines, and trailing whitespace. |
| `category` | One of `command`, `reminder`, `task`, or `idea`. Colors and silhouettes derive from the category. |
| `project` | Optional text label. Trim surrounding whitespace and treat a blank label as absent. |
| `releasedAt` | Optional UTC timestamp. A fish without a timestamp is active. Release sets the timestamp, restore clears it, and permanent deletion removes a released record after confirmation. |

The version 1 document contains a `fish` array. This is a synthetic active record.

```json
{
  "schemaVersion": 1,
  "fish": [
    {
      "id": "76241865-8a32-4bc9-8801-238bec1d73b8",
      "title": "Check branch and status",
      "body": "git branch --show-current\ngit status --short\n",
      "category": "command",
      "project": "Sample App"
    }
  ]
}
```

## Main flow and data boundaries

1. **Open the aquarium.** Load, decode, and validate the file on a serial worker off the UI thread. Publish the committed fish to application state. A missing file starts an empty collection and the first successful save creates the file.
2. **Commit a change.** Keep form edits in a draft. On Save, Release, Restore, or Delete Permanently, send the operation and fish ID to the repository. The worker applies the mutation to the latest committed snapshot and writes the candidate with `Data.write(to:options:)` and `.atomic`. Publish the new snapshot and play any animation after the write succeeds. [Apple · Data.write](https://developer.apple.com/documentation/foundation/data/write%28to%3Aoptions%3A%29), [Apple · Atomic writes](https://developer.apple.com/documentation/foundation/nsdata/writingoptions/atomic)
3. **Copy text.** Resolve the clicked or selected fish by ID and write its saved body as plain text to `NSPasteboard`. Show confirmation after a successful write. If copying fails in fishing, keep the panel open with the body selectable. [Apple · Pasteboard string writing](https://developer.apple.com/documentation/appkit/nspasteboard/setstring%28_%3Afortype%3A%29)

The repository serializes the entire mutation and file replacement, including operations submitted close together. Keep one editor and one pending mutation across panels. A create draft retains its UUID across retries. Search, selection, positions, and draft text live in memory. The tank receives titles and categories while full saved bodies are displayed in the stationary detail view.

## Reliability and privacy

- **Read failure.** If the file is malformed, contains duplicate IDs, has an unsupported version, or is unreadable, show a load error with Retry and leave the file untouched. Writes remain unavailable until a valid collection loads. When the app introduces a schema version, test migration from each supported older version.
- **Write failure.** Keep the previous committed snapshot and retain the draft for retry. Release, restore, and delete leave the fish in its previously saved state when a write fails. Keep read and write error messages free of command text.
- **Data lifecycle.** Released fish remain recoverable until the user restores or permanently deletes them. Permanent deletion removes the record from the app's collection. Store user data in the app-owned Application Support location and use synthetic files for fixtures, screenshots, and profiling.

## Validation and revisit triggers

| Check | Proposed verification | Revisit when |
|---|---|---|
| Text, hit targets, and accessibility | Use short, long, multilingual, and emoji titles on different displays. Confirm that clicking a fish selects the right record, and complete the full flow with keyboard and VoiceOver. Check stable positions and focus under Pause Motion and macOS Reduce Motion. | Revise fish layout or focus if text becomes unreadable or selection depends on chasing a moving target. |
| Frame pacing and idle work | Run the product retrieval task with 50 synthetic fish. Record Mac model, OS, display geometry, and build configuration. Profile animation hitches, view updates, and CPU with motion running, paused, and the aquarium hidden. Set a performance budget from the baseline. [Apple · SwiftUI performance](https://developer.apple.com/documentation/xcode/understanding-and-improving-swiftui-performance) | Try Canvas if a decorative layer dominates. Compare the same tank in SpriteKit if fish motion still makes search or selection lag after isolating timeline updates and tuning cadence. |
| Local data and copy | Reopen after create, edit, release, restore, and permanent delete. Compare the saved and copied multiline body byte for byte. Simulate an interrupted replacement, a failed write, unreadable or malformed input, duplicate IDs, and a future schema version. Verify retained drafts and the ability to retry. | Revisit JSON if measured full-file writes stall the save flow at the expected collection size, indexed queries or relationships become necessary, or another process needs to write to the store. |
| Platform support | Build and run the capture-to-copy flow on the development Mac and the proposed minimum macOS version before publishing a compatibility claim. | Adjust the deployment target based on the APIs used and the environments available for verification. |

The technology choice is provisional until these checks run. Record the results in the evidence index.
