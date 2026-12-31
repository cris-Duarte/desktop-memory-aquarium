import Foundation
import Observation

@MainActor
@Observable
final class AquariumModel {
    enum Collection: String, CaseIterable, Identifiable {
        case aquarium = "Aquarium"
        case released = "Released Fish"

        var id: Self { self }
    }

    enum LoadState: Equatable {
        case notLoaded
        case loading
        case ready
        case failed(String)
    }

    private let repository: FishRepository
    private(set) var loadState: LoadState = .notLoaded
    @ObservationIgnored var collectionChanged: (() -> Void)?
    private(set) var fish: [Fish] = [] {
        didSet {
            // Sort once per committed snapshot. Search, details and each fishing
            // surface read this order while the user types.
            orderedActive = activeFish.sorted { lhs, rhs in
                let order = lhs.title.localizedStandardCompare(rhs.title)
                if order != .orderedSame { return order == .orderedAscending }
                return lhs.id.uuidString < rhs.id.uuidString
            }
            collectionChanged?()
        }
    }
    private var orderedActive: [Fish] = []
    private(set) var collection: Collection = .aquarium
    private(set) var isSaving = false
    var searchText = ""
    var categoryFilter: FishCategory?
    var projectFilter: String?
    var selectedID: Fish.ID?
    var editingFish: Fish? {
        didSet { if oldValue?.id != editingFish?.id { editorError = nil } }
    }
    private(set) var editorError: String?
    var searchFocusRequest = 0
    var copySuccess: Bool?
    private(set) var copyRevision = 0
    @ObservationIgnored var copyText: (String) -> Bool = { FishClipboard.copy($0) }

    @discardableResult
    func copySelection() -> Bool? {
        guard let fish = selectedFish, editingFish == nil, !isSaving else { return nil }
        return copy(fish)
    }

    func copyActiveFish(_ id: Fish.ID) -> Bool? {
        guard editingFish == nil, !isSaving,
              let fish = fish.first(where: { $0.id == id && $0.releasedAt == nil }) else { return nil }
        return copy(fish)
    }

    private func copy(_ fish: Fish) -> Bool {
        let success = copyText(fish.body)
        copySuccess = success
        copyRevision += 1
        return success
    }

    func moveSelection(by delta: Int) {
        let fish = displayedFish
        guard !fish.isEmpty else { return }
        let current = fish.firstIndex { $0.id == selectedID } ?? (delta > 0 ? -1 : 0)
        selectedID = fish[min(fish.count - 1, max(0, current + delta))].id
    }

    init(repository: FishRepository) {
        self.repository = repository
    }

    var canCreateFish: Bool { loadState == .ready && editingFish == nil && !isSaving }
    var activeFish: [Fish] { fish.filter { $0.releasedAt == nil } }
    var releasedFish: [Fish] {
        fish.filter { $0.releasedAt != nil }.sorted { lhs, rhs in
            if lhs.releasedAt != rhs.releasedAt {
                return (lhs.releasedAt ?? .distantPast) > (rhs.releasedAt ?? .distantPast)
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    var projects: [String] {
        Set(activeFish.compactMap(\.project)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    var visibleFish: [Fish] {
        matchingSearch(in: orderedActive).filter { fish in
            (categoryFilter == nil || fish.category == categoryFilter)
                && (projectFilter == nil || fish.project == projectFilter)
        }
    }

    var displayedFish: [Fish] {
        switch collection {
        case .aquarium: visibleFish
        case .released: matchingSearch(in: releasedFish)
        }
    }

    var selectedFish: Fish? {
        displayedFish.first { $0.id == selectedID }
    }

    var hasFilters: Bool {
        !searchText.isEmpty || (collection == .aquarium && (categoryFilter != nil || projectFilter != nil))
    }

    func resetFilters() {
        searchText = ""
        if collection == .aquarium {
            categoryFilter = nil
            projectFilter = nil
        }
    }

    func selectFishInTank(_ id: Fish.ID) {
        guard collection == .aquarium, visibleFish.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }

    func showCollection(_ collection: Collection) {
        guard self.collection != collection, !isSaving else { return }
        self.collection = collection
        searchText = ""
        selectedID = nil
    }

    func load() async {
        guard loadState != .ready, loadState != .loading else { return }
        loadState = .loading
        do {
            fish = try await repository.load()
            loadState = .ready
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    func newFish() {
        guard canCreateFish else { return }
        showCollection(.aquarium)
        editingFish = Fish()
    }

    func save(_ draft: Fish) async throws {
        try await commit {
            fish = try await repository.save(draft)
            if !visibleFish.contains(where: { $0.id == draft.id }) {
                resetFilters()
            }
            selectedID = draft.id
        }
    }

    func submitDraft() async {
        guard let draft = editingFish, draft.hasRequiredText, !isSaving else { return }
        editorError = nil
        do {
            try await save(draft)
            editingFish = nil
        } catch {
            editorError = "Couldn’t save this fish. \(error.localizedDescription)"
        }
    }

    func changeLifecycle(_ action: FishLifecycleAction, for id: Fish.ID) async throws {
        try await commit {
            let previousIndex = displayedFish.firstIndex { $0.id == id }
            fish = try await repository.changeLifecycle(action, for: id)

            if let projectFilter, !projects.contains(projectFilter) {
                self.projectFilter = nil
            }
            if selectedID == id {
                let remaining = displayedFish
                selectedID = remaining.isEmpty ? nil : remaining[min(previousIndex ?? 0, remaining.count - 1)].id
            }
        }
    }

    private func matchingSearch(in fish: [Fish]) -> [Fish] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return fish }
        return fish.filter {
            $0.title.localizedStandardContains(query) || $0.body.localizedStandardContains(query)
        }
    }

    private func commit(_ mutation: () async throws -> Void) async throws {
        guard !isSaving else { throw FishStoreError.saveInProgress }
        isSaving = true
        defer { isSaving = false }
        try await mutation()
    }
}
