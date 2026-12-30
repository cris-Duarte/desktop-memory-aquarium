import Foundation

enum FishCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case command
    case reminder
    case task
    case idea

    var id: Self { self }
    var title: String { rawValue.capitalized }
}

enum FishLifecycleAction: Equatable, Sendable {
    case release
    case restore
    case deletePermanently
}

struct Fish: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var title: String
    var body: String
    var category: FishCategory
    var project: String?
    var releasedAt: Date?

    init(
        id: UUID = UUID(),
        title: String = "",
        body: String = "",
        category: FishCategory = .command,
        project: String? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.category = category
        self.project = project
    }

    var hasRequiredText: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func validatedForSave() throws -> Fish {
        guard hasRequiredText else { throw FishStoreError.missingText }
        var fish = self
        fish.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedProject = project?.trimmingCharacters(in: .whitespacesAndNewlines)
        fish.project = cleanedProject?.isEmpty == false ? cleanedProject : nil
        return fish
    }
}
