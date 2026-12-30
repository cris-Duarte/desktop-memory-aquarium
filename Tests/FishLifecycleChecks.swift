import Foundation

extension CommandFlowChecks {
    @MainActor
    static func checkLifecycle(at fileURL: URL) async throws {
        let model = await reopened(at: fileURL)
        let original = Fish(title: "Find status", body: "\tgit status --short  \n", project: "Sample App")
        let other = Fish(title: "Keep this fish", body: "Follow up", category: .task)
        try await model.save(original)
        try await model.save(other)
        do {
            try await model.changeLifecycle(.deletePermanently, for: original.id)
            throw CheckFailure("An active fish must be released before deletion")
        } catch FishStoreError.fishIsActive {}

        model.selectedID = original.id
        try await model.changeLifecycle(.release, for: original.id)
        try expect(model.selectedID == other.id, "Releasing the selected fish selects a remaining result")
        let released = await reopened(at: fileURL)
        released.searchText = "Find status"
        try expect(released.displayedFish.isEmpty, "Active search excludes released fish")
        released.showCollection(.released)
        released.selectedID = original.id
        try expect(released.releasedFish.count == 1, "The released state survives reopening")
        try expect(released.selectedFish?.body == original.body, "Released text remains accessible")
        do {
            try await released.save(original)
            throw CheckFailure("A stale edit cannot reset a release")
        } catch FishStoreError.alreadyReleased {}

        try await released.changeLifecycle(.restore, for: original.id)
        let restored = await reopened(at: fileURL)
        try expect(restored.activeFish.contains(original), "Restore keeps the original ID, text and tags")
        try expect(restored.releasedFish.isEmpty, "The restored fish leaves Released Fish")
        try await restored.changeLifecycle(.release, for: original.id)
        try await restored.changeLifecycle(.deletePermanently, for: original.id)

        let deleted = await reopened(at: fileURL)
        try expect(deleted.fish == [other], "Permanent deletion survives reopening and preserves other fish")
        print("PASS  Release, restore and permanent deletion survive reopening")
    }

    @MainActor
    static func checkFailedWrites(at fileURL: URL) async throws {
        let directory = fileURL.deletingLastPathComponent()
        let failureFlag = directory.appending(path: "fail-write")
        let model = AquariumModel(repository: FishRepository(fileURL: fileURL) { data, url in
            if FileManager.default.fileExists(atPath: failureFlag.path) {
                throw CocoaError(.fileWriteNoPermission)
            }
            try data.write(to: url, options: .atomic)
        })
        let original = Fish(title: "Find status", body: "git status")
        try await model.save(original)

        let draft = Fish(title: "New fish", body: "git branch")
        try await checkWriteFailure(model, at: fileURL, flag: failureFlag) { try await model.save(draft) }
        model.editingFish = draft
        try Data().write(to: failureFlag)
        await model.submitDraft()
        try expect(model.editorError != nil && model.editingFish == draft && model.fish == [original],
                   "The draft and save error are retained outside the panel")
        try FileManager.default.removeItem(at: failureFlag)
        await model.submitDraft()
        try expect(model.editorError == nil && model.editingFish == nil, "Only an accepted save clears the draft")
        try expect(model.fish.filter { $0.id == draft.id }.count == 1, "Retry saves the same draft exactly once")

        var edit = original
        edit.title = "Updated title"
        try await checkWriteFailure(model, at: fileURL, flag: failureFlag) { try await model.save(edit) }
        try await model.save(edit)

        try await checkWriteFailure(model, at: fileURL, flag: failureFlag) {
            try await model.changeLifecycle(.release, for: original.id)
        }
        try await model.changeLifecycle(.release, for: original.id)
        try await checkWriteFailure(model, at: fileURL, flag: failureFlag) {
            try await model.changeLifecycle(.restore, for: original.id)
        }
        try await model.changeLifecycle(.restore, for: original.id)
        try expect(model.activeFish.contains(edit), "Retry restores the same fish")

        try await model.changeLifecycle(.release, for: original.id)
        try await checkWriteFailure(model, at: fileURL, flag: failureFlag) {
            try await model.changeLifecycle(.deletePermanently, for: original.id)
        }
        try await model.changeLifecycle(.deletePermanently, for: original.id)
        try expect(model.fish == [draft], "Retry permanently deletes only the released fish")
        print("PASS  Failed create, edit, release, restore and delete preserve memory and file bytes")

        let bytes = try Data(contentsOf: fileURL)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path) }
        do {
            try await model.changeLifecycle(.release, for: draft.id)
            throw CheckFailure("The atomic write must fail in a read-only directory")
        } catch let error as CocoaError where error.code == .fileWriteNoPermission {}
        let currentBytes = try Data(contentsOf: fileURL)
        try expect(currentBytes == bytes && model.activeFish == [draft], "A real write error preserves the saved state")
        print("PASS  A real atomic-write permission error preserves the previous snapshot")
    }

    @MainActor
    private static func checkWriteFailure(
        _ model: AquariumModel,
        at fileURL: URL,
        flag: URL,
        mutation: () async throws -> Void
    ) async throws {
        let previous = model.fish
        let previousSelection = model.selectedID
        let bytes = try Data(contentsOf: fileURL)
        try Data().write(to: flag)
        defer { try? FileManager.default.removeItem(at: flag) }
        do {
            try await mutation()
            throw CheckFailure("An injected write failure must reach the caller")
        } catch let error as CocoaError where error.code == .fileWriteNoPermission {}

        let stored = try Data(contentsOf: fileURL)
        try expect(model.fish == previous && model.selectedID == previousSelection && !model.isSaving,
                   "A failed write preserves the visible collection and selection and allows retry")
        try expect(stored == bytes, "A failed write preserves the exact previous file bytes")
        let loaded = await reopened(at: fileURL)
        try expect(loaded.loadState == .ready && loaded.fish == previous,
                   "A fresh model loads the previous state after a failed write")
    }

    @MainActor
    static func checkLoadRetries(at fileURL: URL) async throws {
        let fish = Fish(title: "Find status", body: "git status")
        _ = try await FishRepository(fileURL: fileURL).save(fish)
        let valid = try Data(contentsOf: fileURL)
        let record = try JSONEncoder().encode(fish)
        let json = String(decoding: record, as: UTF8.self)
        let duplicate = Data("{\"schemaVersion\":1,\"fish\":[\(json),\(json)]}".utf8)

        for invalid in [Data("{".utf8), duplicate] {
            try invalid.write(to: fileURL, options: .atomic)
            let model = await reopened(at: fileURL)
            guard case .failed = model.loadState else { throw CheckFailure("A bad file must fail to load") }
            do {
                try await model.changeLifecycle(.release, for: fish.id)
                throw CheckFailure("A bad file must block lifecycle writes")
            } catch is DecodingError {
            } catch FishStoreError.duplicateFish {}
            let stored = try Data(contentsOf: fileURL)
            try expect(stored == invalid, "A load error preserves the original file")
            try valid.write(to: fileURL, options: .atomic)
            await model.load()
            try expect(model.loadState == .ready && model.fish == [fish], "Retry loads the repaired file")
        }

        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: fileURL.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path) }
        let unreadable = await reopened(at: fileURL)
        guard case .failed = unreadable.loadState else {
            throw CheckFailure("An unreadable file must not appear as an empty aquarium")
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        let stored = try Data(contentsOf: fileURL)
        try expect(stored == valid, "The unreadable file keeps its original bytes")
        await unreadable.load()
        try expect(unreadable.loadState == .ready && unreadable.fish == [fish], "Retry after restoring read access")
        print("PASS  Malformed JSON, duplicate IDs and unreadable files stay intact; Retry recovers")
    }

    @MainActor
    static func checkSerializedWrites(at fileURL: URL) async throws {
        let repository = FishRepository(fileURL: fileURL)
        let first = Fish(title: "First command", body: "git status")
        let second = Fish(title: "Second command", body: "git branch")
        async let saveFirst = repository.save(first)
        async let saveSecond = repository.save(second)
        _ = try await (saveFirst, saveSecond)

        let gate = DispatchSemaphore(value: 0)
        let model = AquariumModel(repository: FishRepository(fileURL: fileURL) { data, url in
            gate.wait()
            try data.write(to: url, options: .atomic)
        })
        await model.load()
        try expect(Set(model.activeFish.map(\.id)) == Set([first.id, second.id]), "Queued writes preserve both fish")
        let draft = Fish(title: "Third command", body: "git log -1")
        let save = Task { try await model.save(draft) }
        defer { gate.signal() }
        try await waitUntil("The model enters its saving state") { model.isSaving }
        do {
            try await model.save(draft)
            throw CheckFailure("Save must reject repeated input during a pending write")
        } catch FishStoreError.saveInProgress {}
        gate.signal()
        try await save.value
        let reloaded = await reopened(at: fileURL)
        try expect(reloaded.fish.count == 3, "The duplicate input produces a single new fish")
        print("PASS  Repository writes serialize and the app rejects a second pending save")
    }

    @MainActor
    static func checkWriteCheckpoints(at fileURL: URL) async throws {
        let fish = Fish(title: "Find status", body: "git status")
        _ = try await FishRepository(fileURL: fileURL).save(fish)
        let before = try Data(contentsOf: fileURL)

        for checkpoint in ["before", "after"] {
            try before.write(to: fileURL, options: .atomic)
            let marker = fileURL.deletingLastPathComponent().appending(path: "\(checkpoint)-write")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["--write-checkpoint", fileURL.path, marker.path, checkpoint]
            try process.run()
            defer {
                if process.isRunning { process.terminate() }
                process.waitUntilExit()
            }
            try await waitUntil("Reached the \(checkpoint) checkpoint") {
                FileManager.default.fileExists(atPath: marker.path)
            }
            process.terminate()
            process.waitUntilExit()
            try expect(process.terminationReason == .uncaughtSignal, "The writer process was interrupted")

            let model = await reopened(at: fileURL)
            if checkpoint == "before" {
                let bytes = try Data(contentsOf: fileURL)
                try expect(model.activeFish == [fish] && bytes == before,
                           "An interruption before the write retains the exact original snapshot")
            } else {
                try expect(model.fish.count == 1 && model.releasedFish.first?.id == fish.id
                           && model.releasedFish.first?.body == fish.body,
                           "An interruption after the atomic write retains the complete updated snapshot")
            }
        }
        print("PASS  Terminating the writer before and after atomic replacement recovers the expected snapshot")
    }

    static func runWriteCheckpoint(_ arguments: [String]) async throws {
        guard arguments.count == 3, ["before", "after"].contains(arguments[2]) else {
            throw CheckFailure("Expected a file, checkpoint marker and before/after flag")
        }
        let fileURL = URL(fileURLWithPath: arguments[0])
        let marker = URL(fileURLWithPath: arguments[1])
        let checkpoint = arguments[2]
        let repository = FishRepository(fileURL: fileURL) { data, url in
            if checkpoint == "after" {
                try data.write(to: url, options: .atomic)
            }
            try Data().write(to: marker)
            DispatchSemaphore(value: 0).wait()
        }
        guard let fish = try await repository.load().first else {
            throw CheckFailure("The checkpoint must start with a saved fish")
        }
        _ = try await repository.changeLifecycle(.release, for: fish.id)
    }

    @MainActor
    private static func reopened(at fileURL: URL) async -> AquariumModel {
        let model = AquariumModel(repository: FishRepository(fileURL: fileURL))
        await model.load()
        return model
    }

    @MainActor
    private static func waitUntil(_ message: String, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            guard ContinuousClock.now < deadline else { throw CheckFailure(message) }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
