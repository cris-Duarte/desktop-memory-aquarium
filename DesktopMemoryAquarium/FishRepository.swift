import Foundation

enum FishStoreError: LocalizedError {
    case missingText
    case unsupportedVersion(Int)
    case duplicateFish
    case invalidFish
    case fishNotFound
    case alreadyReleased
    case fishIsActive
    case saveInProgress

    var errorDescription: String? {
        switch self {
        case .missingText:
            "Enter a title and text for this fish."
        case .unsupportedVersion(let version):
            "The aquarium file uses format version \(version). Open it with a compatible version of the app."
        case .duplicateFish:
            "The aquarium file contains duplicate fish IDs."
        case .invalidFish:
            "The aquarium file contains a fish without a title or text."
        case .fishNotFound:
            "This fish is no longer in the collection."
        case .alreadyReleased:
            "This fish is in Released Fish. Restore it before editing."
        case .fishIsActive:
            "This fish must be in Released Fish for that action."
        case .saveInProgress:
            "The aquarium is still saving another change."
        }
    }
}

actor FishRepository {
    private struct Document: Codable {
        var schemaVersion = 1
        var fish: [Fish]
    }

    private struct DocumentVersion: Decodable {
        let schemaVersion: Int
    }

    static var defaultURL: URL {
        #if DEBUG
        if let directory = ProcessInfo.processInfo.environment["AQUARIUM_DATA_DIRECTORY"],
           !directory.isEmpty {
            return URL(fileURLWithPath: directory, isDirectory: true)
                .appending(path: "aquarium.json")
        }
        #endif

        let appID = Bundle.main.bundleIdentifier ?? "com.crisduarte.desktopmemoryaquarium"
        return URL.applicationSupportDirectory
            .appending(path: appID, directoryHint: .isDirectory)
            .appending(path: "aquarium.json")
    }

    private let fileURL: URL
    private let write: @Sendable (Data, URL) throws -> Void
    private var committedFish: [Fish]?

    init(
        fileURL: URL,
        write: @escaping @Sendable (Data, URL) throws -> Void = { data, url in
            try data.write(to: url, options: .atomic)
        }
    ) {
        self.fileURL = fileURL
        self.write = write
    }

    func load() throws -> [Fish] {
        if let committedFish { return committedFish }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            committedFish = []
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let version = try decoder.decode(DocumentVersion.self, from: data).schemaVersion
        guard version == 1 else { throw FishStoreError.unsupportedVersion(version) }

        let fish = try decoder.decode(Document.self, from: data).fish
        guard Set(fish.map(\.id)).count == fish.count else { throw FishStoreError.duplicateFish }
        guard fish.allSatisfy(\.hasRequiredText) else { throw FishStoreError.invalidFish }

        committedFish = fish
        return fish
    }

    func save(_ draft: Fish) throws -> [Fish] {
        let savedFish = try draft.validatedForSave()
        guard savedFish.releasedAt == nil else { throw FishStoreError.alreadyReleased }
        var fish = try load()
        if let index = fish.firstIndex(where: { $0.id == savedFish.id }) {
            guard fish[index].releasedAt == nil else { throw FishStoreError.alreadyReleased }
            fish[index] = savedFish
        } else {
            fish.append(savedFish)
        }
        return try commit(fish)
    }

    func changeLifecycle(_ action: FishLifecycleAction, for id: Fish.ID) throws -> [Fish] {
        var fish = try load()
        guard let index = fish.firstIndex(where: { $0.id == id }) else {
            throw FishStoreError.fishNotFound
        }

        switch action {
        case .release:
            guard fish[index].releasedAt == nil else { throw FishStoreError.alreadyReleased }
            // Match the resolution of the ISO 8601 dates in the JSON file.
            fish[index].releasedAt = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down))
        case .restore:
            guard fish[index].releasedAt != nil else { throw FishStoreError.fishIsActive }
            fish[index].releasedAt = nil
        case .deletePermanently:
            guard fish[index].releasedAt != nil else { throw FishStoreError.fishIsActive }
            fish.remove(at: index)
        }

        return try commit(fish)
    }

    private func commit(_ fish: [Fish]) throws -> [Fish] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(Document(fish: fish))
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try write(data, fileURL)

        committedFish = fish
        return fish
    }
}
