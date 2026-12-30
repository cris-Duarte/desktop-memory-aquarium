# 05 · Deployment, operations and costs

**Last reviewed** · 2026-12-30

**Status** · Local build available. GitHub distribution is pending.

## Deployment overview

Distribute Desktop Memory Aquarium through the public [GitHub Releases page](https://github.com/cris-Duarte/desktop-memory-aquarium/releases). Each release pairs a Mac download with its version, source tag, and release notes. The MVP uses a manual release from the maintainer's Mac and manual updates from the same channel. [GitHub · About releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)

| Decision | First release plan |
|---|---|
| Download | One read-only `.dmg` containing `Desktop Memory Aquarium.app` and a shortcut to Applications. A DMG supports the usual drag-to-install flow and can carry its notarization ticket directly. [Apple · Package Mac software](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) |
| Version and assets | Use `v0.1.0` as the proposed first tag, with a matching app version and a unique build number. Attach `DesktopMemoryAquarium-0.1.0-macOS-arm64.dmg` and `SHA256SUMS.txt`. |
| Compatibility | Target Apple silicon for the first candidate, matching the development Mac. Keep macOS 14 Sonoma as the proposed minimum from the [architecture](03-architecture.md#decision). List the tested minimum and architecture in the release notes. Evaluate a Universal build when there is an Intel test environment and a reason to support it. [Apple · Universal Mac binaries](https://developer.apple.com/documentation/apple-silicon/building-a-universal-macos-binary/) |
| File ownership | The app bundle is replaceable. Fish data remains in the app's Application Support location. Keep the bundle identifier, signing team, and sandbox configuration consistent across upgrades and verify the data path with each candidate. [Apple · Application Support directory](https://developer.apple.com/documentation/foundation/url/applicationsupportdirectory) |

## Release procedure

1. **Prepare the candidate.** Complete the [MVP verification milestone](04-delivery-and-quality.md#delivery-plan-and-progress). Archive the Release build in Xcode from a clean checkout of the selected commit. Record the commit, app version and build number, Xcode version, architecture, and minimum macOS target.
2. **Sign the app and disk image.** Export the archived app signed with **Developer ID Application**. Verify valid signatures, Hardened Runtime, a secure timestamp, and the release entitlements. Put the signed app and Applications shortcut into a read-only DMG and sign the DMG with the same Developer ID Application identity and its own signing identifier. [Apple · Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/), [Apple · Notarization requirements](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [Apple · Sign a disk image](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution#Build-a-disk-image-file)
3. **Notarize the DMG.** Submit the signed DMG with `notarytool` using a local Keychain profile. Keep the submission ID, confirm status **Accepted**, and review its log. Attach Apple's ticket to the DMG with `stapler` and validate it. Generate the SHA-256 checksum from the final stapled file. [Apple · Notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)
4. **Stage and test.** Create a draft GitHub release for a tag pinned to the archived commit. Upload the DMG and checksum. Compare the download from the draft against the checksum and run the checks below on that image. Include the supported macOS version and chip, install and update steps, changes, known issues, and the support link in the notes. [GitHub · Manage releases](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository)
5. **Publish the verified candidate.** After the checks pass, publish the draft and verify that a signed-out visitor can see the release and download the DMG. Link the README to the latest published release. Keep the published artifact and checksum associated with their original tag and issue binary fixes under a new version. [GitHub · Link to releases](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases)

Developer ID signing requires access to an Apple Developer Program team and an appropriate signing identity. Until that setup and the distribution checks are complete, the portfolio can share the source, documentation, and synthetic demo as they become available. [Apple · Developer ID](https://developer.apple.com/developer-id/), [Apple · Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)

## Distribution checks

| Check | Pass criterion and evidence |
|---|---|
| Package and provenance | The download matches `SHA256SUMS.txt`. The DMG and app signatures verify, the DMG has a valid stapled ticket, and the tag resolves to the tested commit. Record the artifact digest and notarization result. |
| Fresh install | On a clean macOS test environment, open the browser-downloaded DMG, drag the app to Applications, and open it with Gatekeeper enabled. Verify the normal first-launch flow, save a synthetic command, quit, reopen, and copy it. Test the oldest macOS version claimed in the notes. [Apple · Test a direct distribution](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution#Test-your-distributed-product) |
| Desktop and Finder permissions | Verify the menu bar fish appears without a main window or Dock icon. Check `LSUIElement`, the Finder usage message and the signed `com.apple.security.automation.apple-events` entitlement. On a clean account, check that Automation is requested only after opting in. Test allowing, declining, revoking and retrying. Copying must work in each case. |
| Offline first launch | In a clean test environment, disconnect after download and before opening the disk image. Repeat the standard install and launch with the stapled ticket. Record the OS and result. [Apple · Staple the notarization ticket](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow#Staple-the-ticket-to-your-distribution) |
| Upgrade | On updates after the first release, create active and released fish with the previous public build. Quit, replace the app in Applications, and reopen. Verify that the existing fish, tags, and exact command text remain available. |
| Public download | After publishing, verify the visible release notes and asset download in a signed-out browser session and compare the downloaded digest with the one recorded for the candidate. |

## Installation, updates, and support

Users download the DMG from the release's **Assets**, open it, drag the app to Applications, and launch the installed copy from Finder. Open **Fish Now** from the menu bar fish or use **⌃⌘P** on a desktop. To update, quit from the fish menu and replace the bundle in Applications with the copy from the newer DMG.

Use [GitHub Issues](https://github.com/cris-Duarte/desktop-memory-aquarium/issues) for reports. Ask for the release version, macOS version, chip, exact error, and steps to reproduce with synthetic fish. If a user reports a Gatekeeper rejection or a checksum mismatch, reproduce it using the published download and inspect the signature, ticket, and uploaded digest. Publish a verified patch with a new tag if the binary needs replacement.

Keep the prior verified release available for rollback. Recommend installing it only after testing that it can read the current file format. If a newer release changes the schema, prefer a forward fix or a tested rollback using a pre-upgrade copy. Preserve the user's data and document which versions can open it. The app's [data contract](03-architecture.md#data-model-and-contracts) governs compatibility.

Use the release asset's download count to estimate distribution volume and review issue reports after each release. Record install and launch results separately in the release evidence. [GitHub · Releases API](https://docs.github.com/en/rest/releases/releases)

## Financial model

**Estimate** · USD, checked 2026-12-29. Assumes a public repository on GitHub Free, an existing development Mac, and one maintainer handling releases.

| Cost | Assumption | Estimated spend |
|---|---|---|
| Apple Developer Program | One new membership for Developer ID distribution. Apple lists USD 99 per year, with regional pricing shown at enrollment. An existing eligible membership covers this line without an additional subscription. [Apple · Enrollment and payment](https://developer.apple.com/help/account/membership/program-enrollment/) | **USD 99/year** at US list price, equivalent to **USD 8.25/month** for budgeting. |
| GitHub Releases | Use the public repository on GitHub Free. GitHub documents a per-file limit under 2 GiB and up to 1,000 assets per release. GitHub currently publishes no release bandwidth limit. [GitHub · Plans](https://docs.github.com/en/get-started/learning-about-github/githubs-plans), [GitHub · Release quotas](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases#storage-and-bandwidth-quotas) | **USD 0** expected on the planned tier. |
| Build, testing, and support | Build and sign locally. Use available test machines or VMs. Track the time for packaging, validation, and issue triage per release. | **USD 0** additional hardware spend assumed. Time and any hardware rental are unpriced. |
| Hosted application services | The aquarium runs locally. GitHub serves downloads and Apple handles notarization. | **USD 0** app server budget. |

At the US list price, the estimated direct cost is **USD 99/year** with a new membership. The final amount depends on checkout pricing and access to test hardware. Actual spend is pending.

| Download scenario | Illustrative transfer for a 25 MB DMG | Estimated direct cost under the assumptions above |
|---|---|---|
| 100 downloads | 2.5 GB | USD 99/year |
| 1,000 downloads | 25 GB | USD 99/year |

Replace the assumed DMG size with the first artifact's measured size. Review distribution policies at each release. Automate packaging and verification once the manual procedure is repeatable and release effort justifies it.

## Data and credential handling

- Keep the signing private key and notarization credentials in the maintainer's Keychain. Run signing and release publishing under maintainer access. Attach the packaged app and checksum to the release and put setup and change information in the release notes. [Apple · Protect signing credentials](https://developer.apple.com/help/account/certificates/certificates-overview), [Apple · Keychain profile for notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow#Upload-your-app-to-the-notarization-service)
- Publish evidence using synthetic fish. Use synthetic command bodies and project names in release artifacts, issue logs, and screenshots. The notarization submission contains the packaged app. User fish are stored separately in Application Support.

## Current state and limits

The package format, release steps, compatibility target, and costs are planned. The first release still needs a build, signing setup, notarization, clean-install verification, and a public download check. Record the actual DMG size, verified macOS version, architecture, release URL, and test evidence in the evidence index.
