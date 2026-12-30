import AppKit
import Foundation

@main
struct CommandFlowChecks {
    @MainActor
    static func main() async {
        let testDirectory = FileManager.default.temporaryDirectory
            .appending(path: "aquarium-checks-\(UUID())", directoryHint: .isDirectory)
        do {
            if CommandLine.arguments.dropFirst().first == "--write-checkpoint" {
                try await runWriteCheckpoint(Array(CommandLine.arguments.dropFirst(2)))
                return
            }
            defer { try? FileManager.default.removeItem(at: testDirectory) }
            try await checkCommandFlow(
                at: testDirectory.appending(path: "round-trip/aquarium.json")
            )
            try await checkUnreadableStore(
                at: testDirectory.appending(path: "invalid/aquarium.json")
            )
            try await checkLifecycle(at: testDirectory.appending(path: "lifecycle/aquarium.json"))
            try await checkFailedWrites(at: testDirectory.appending(path: "failures/aquarium.json"))
            try await checkLoadRetries(at: testDirectory.appending(path: "load-retries/aquarium.json"))
            try await checkWriteCheckpoints(at: testDirectory.appending(path: "interruption/aquarium.json"))
            try await checkSerializedWrites(at: testDirectory.appending(path: "serialized/aquarium.json"))
            try await checkAquariumMotion()
        } catch {
            FileHandle.standardError.write(Data("FAIL  \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    @MainActor
    private static func checkCommandFlow(at fileURL: URL) async throws {
        let model = AquariumModel(repository: FishRepository(fileURL: fileURL))
        await model.load()
        try expect(model.loadState == .ready && model.fish.isEmpty, "A missing file starts empty")
        try expect(!FileManager.default.fileExists(atPath: fileURL.path), "Load leaves a missing file absent")
        model.newFish()
        guard var first = model.editingFish else { throw CheckFailure("New Fish opens a draft") }

        do {
            try await model.save(first)
            throw CheckFailure("A blank draft must not save")
        } catch FishStoreError.missingText {}
        try expect(!FileManager.default.fileExists(atPath: fileURL.path), "An invalid draft leaves the file absent")

        let body = "\tgit status --short  \r\n\n# café 🐟\n"
        first.title = " Check current branch "
        first.body = body
        first.project = " Sample App A "
        try await model.save(first)
        try expect(model.selectedID == first.id, "Saving selects the newly saved fish")
        try expect(model.selectedFish?.project == "Sample App A", "Project labels are normalized")
        try expect(model.selectedFish?.title == "Check current branch", "Titles are normalized")
        print("PASS  Create, validate and save a command")

        let second = Fish(title: "Check current branch", body: "git branch --show-current", project: "Sample App B")
        try await model.save(second)
        try await model.save(Fish(title: "Check current branch", body: "Read the project notes", category: .task))

        var edit = first
        edit.title = "Check branch and status"
        try await model.save(edit)
        edit.title = "Discarded edit"

        let reopened = AquariumModel(repository: FishRepository(fileURL: fileURL))
        await reopened.load()
        try expect(reopened.fish.count == 3, "An edit replaces the saved fish")
        reopened.searchText = "café"
        try expect(reopened.visibleFish.map(\.id) == [first.id], "Search matches a fragment of the saved body")
        reopened.searchText = "branch"
        reopened.projectFilter = "Sample App B"
        reopened.categoryFilter = .command
        try expect(reopened.visibleFish.map(\.id) == [second.id], "Project filtering disambiguates commands")
        reopened.projectFilter = nil
        try expect(Set(reopened.visibleFish.map(\.id)) == Set([first.id, second.id]), "Category filtering excludes tasks")
        reopened.projectFilter = "Sample App A"
        reopened.selectedID = first.id
        guard let fish = reopened.selectedFish else { throw CheckFailure("The saved fish can be selected") }
        try expect(fish.title == "Check branch and status", "Only the saved edit persists")
        try expect(fish.body.utf8.elementsEqual(body.utf8), "Reloaded bytes match input")
        print("PASS  Edit, reopen, search and filter the saved collection")

        let pasteboard = NSPasteboard(name: .init("com.crisduarte.aquarium.checks.\(UUID())"))
        defer { pasteboard.releaseGlobally() }
        try expect(FishClipboard.copy(fish.body, to: pasteboard), "The pasteboard accepts the saved text")
        guard let copied = pasteboard.string(forType: .string) else {
            throw CheckFailure("The pasteboard contains plain text")
        }
        try expect(copied.utf8.elementsEqual(body.utf8), "Copied bytes match input")
        print("PASS  Plain-text copy preserves tabs, Unicode and line endings")
    }

    @MainActor
    private static func checkUnreadableStore(at fileURL: URL) async throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let invalid = Data("{\"schemaVersion\":99,\"fish\":[]}".utf8)
        try invalid.write(to: fileURL)
        let model = AquariumModel(repository: FishRepository(fileURL: fileURL))
        await model.load()

        guard case .failed = model.loadState else { throw CheckFailure("A future file version must fail to load") }
        try expect(!model.canCreateFish, "A load failure disables creation")
        do {
            try await model.save(Fish(title: "Check", body: "git status"))
            throw CheckFailure("A future file version must block saves")
        } catch FishStoreError.unsupportedVersion(99) {}
        let stored = try Data(contentsOf: fileURL)
        try expect(stored == invalid, "A failed load or save preserves existing file bytes")
        print("PASS  An unsupported store stays untouched")
    }

    static func expect(_ condition: Bool, _ message: String) throws {
        guard condition else { throw CheckFailure(message) }
    }

    struct CheckFailure: LocalizedError {
        let errorDescription: String?

        init(_ message: String) { errorDescription = message }
    }
}
