# Desktop Memory Aquarium

A menu bar app for macOS that turns the titles of saved commands, reminders, tasks and ideas into fish. They swim on the desktop behind your windows. Fish for a command, copy it exactly, then return to your terminal.

**Status** · Local development build targeting macOS 14+. [Desktop measurements and remaining checks](docs/04-delivery-and-quality.md#desktop-verification) are separate from the original window benchmark.

![Fishing mode with 50 synthetic fish and a selected Git command](docs/evidence/fishing-preview.png)

*The app's fishing views rendered on a plain background with sample data.*

## Run locally

Open `DesktopMemoryAquarium.xcodeproj` in Xcode with Swift 6 support and run the **Desktop Memory Aquarium** scheme. You can also build and open the app with the macOS Command Line Tools for Xcode.

```sh
bash scripts/build-app.sh
open ".build/Desktop Memory Aquarium.app"
```

Look for the fish in the macOS menu bar. The app starts without a Dock icon or a main window. An empty aquarium shows only the optional ASCII decoration.

1. Choose **New Fish…**, enter a title like *Current branch* and a command like `git branch --show-current`, then select **Save Fish**. Press **Esc** to leave fishing.
2. Choose **Quit Desktop Memory Aquarium** from the menu, reopen the app, then press **⌃⌘P** or choose **Fish Now** on a regular desktop. The menu lets you change or disable the shortcut. Fishing is disabled in full-screen apps.
3. Click a stationary fish to copy its text and exit fishing. Type in search and use **↑** and **↓** to find and inspect any fish, including submerged fish. Filter by category or project to tell similar titles apart. **Return** and **Copy Text** also copy and exit. Press **Esc** to dismiss fishing.
4. Use **Edit** or **Release Fish** in the details. Open **Released Fish** to restore a fish or confirm permanent deletion. Changes appear after the file is saved. A failed operation can be retried.

## Desktop behavior and privacy

Fish change direction, move their tails and fins, and keep their titles horizontal. Extended displays share one collection. When space is tight, fish take turns on the surface. Search still covers all active fish. **Pause Motion** and Reduce Motion stop the entire swim animation. **Hide Aquarium** and **ASCII Decoration** live in the menu.

Fish follow the visible Dock edge. Choose **Use Finder Icons for Desktop Copy…** to enable desktop copy, folder shelters and steering around files. macOS asks for Automation access to Finder. The app uses only icon coordinates to keep clicks on icons and drags in empty space working as usual. Click the title of an exposed fish to copy it. Fishing remains available if desktop copy cannot get the icon positions. After granting access in System Settings, choose **Retry Finder Access** if needed.

Fish are stored as plain text in `~/Library/Application Support/com.crisduarte.desktopmemoryaquarium/aquarium.json`. Keep secrets out of the collection. Titles appear on the desktop, so hide the aquarium before sharing your screen.

## Verify locally

From a macOS terminal, use `bash scripts/test-command-flow.sh` for persistence, failed writes, copy fidelity and motion simulation. Run `AQUARIUM_PANEL_CHECKS=1 bash scripts/profile-aquarium.sh` to exercise the menu, pointer and keyboard on synthetic fish. Both checks use disposable data and isolated pasteboards. The [profiling procedure](docs/04-delivery-and-quality.md#desktop-verification) covers moving, paused and hidden modes.

## Product engineering case study

The case study follows the project from the first problem statement through design decisions, delivery, and validation.

- [Problem discovery and validation](docs/01-discovery.md)
- [Product scope and user experience](docs/02-product.md)
- [Architecture and trade-offs](docs/03-architecture.md)
- [Delivery and quality](docs/04-delivery-and-quality.md)
- [Distribution, operation, and costs](docs/05-deployment-and-cost.md)
- [Validation, outcomes, and learning](docs/06-validation-and-learning.md)

## Contribute

Share an idea, raise a question, or point out a documentation issue on GitHub. You can also propose a change through a pull request.

- [Open or browse issues](https://github.com/cris-Duarte/desktop-memory-aquarium/issues)
- [Contribution guide](CONTRIBUTING.md)
