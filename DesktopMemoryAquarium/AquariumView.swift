import SwiftUI

struct AquariumView: View {
    private struct LifecycleFeedback {
        let message: String
        var isError = false
        var offersReleasedFish = false
        var copyID: Fish.ID?
    }

    @Bindable var model: AquariumModel
    var close: () -> Void
    var copy: () -> Void
    var onResults: (([Fish.ID]) -> Void)?
    var onDetails: ((Fish.ID) -> Void)?
    @FocusState private var searchFocused: Bool
    @State private var feedback: LifecycleFeedback?
    @State private var deletionCandidate: Fish?
    @State private var confirmDeletion = false

    var body: some View {
        Group {
            if let draft = model.editingFish {
                FishEditor(model: model, draft: binding(for: draft), original: model.fish.first { $0.id == draft.id })
                    .id(draft.id)
            } else {
                VStack(spacing: 0) {
                    searchBar
                    Divider()
                    HStack(spacing: 0) {
                        sidebar.frame(width: 266)
                        Divider()
                        detail.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if let feedback { feedbackBar(feedback) }
                }
                .onAppear { searchFocused = true }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.12)))
        .onChange(of: model.displayedFish.map(\.id), initial: true) { _, ids in
            if !ids.contains(where: { $0 == model.selectedID }) { model.selectedID = ids.first }
            onResults?(ids)
        }
        .onChange(of: model.searchText) { model.selectedID = model.displayedFish.first?.id }
        .onChange(of: model.collection) { searchFocused = true }
        .onChange(of: model.searchFocusRequest) { searchFocused = true }
        .onChange(of: model.selectedID) { _, id in
            if let copied = feedback?.copyID, copied != id { feedback = nil }
        }
        .onChange(of: model.copyRevision) {
            if let success = model.copySuccess {
                feedback = LifecycleFeedback(message: success ? "Copied" : "Couldn’t copy. Select the text to copy it manually.",
                                             isError: !success, copyID: model.selectedID)
            }
        }
        .alert("Permanently Delete This Fish?", isPresented: $confirmDeletion, presenting: deletionCandidate) { fish in
            Button("Cancel", role: .cancel) { deletionCandidate = nil }
            Button("Delete Permanently", role: .destructive) {
                deletionCandidate = nil
                perform(.deletePermanently, for: fish)
            }
        } message: { fish in
            Text("“\(fish.title)” and its saved text will be removed permanently.")
        }
    }

    // AppKit can read the text field one last time while its panel is closing.
    // Never force-unwrap a dismissed draft or write an old field into a new one.
    private func binding(for draft: Fish) -> Binding<Fish> {
        Binding(get: {
            guard let current = model.editingFish, current.id == draft.id else { return draft }
            return current
        }, set: { value in
            if model.editingFish?.id == draft.id { model.editingFish = value }
        })
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(model.collection == .aquarium ? "Search fish" : "Search released fish", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($searchFocused)
                .disableAutocorrection(true)
            if !model.searchText.isEmpty {
                Button { model.searchText = ""; searchFocused = true } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
            Button("New Fish", systemImage: "plus", action: model.newFish)
                .keyboardShortcut("n").disabled(!model.canCreateFish)
            Button(action: close) { Image(systemName: "xmark") }
                .buttonStyle(.plain).accessibilityLabel("Exit fishing").help("Exit fishing (Esc)")
        }
        .padding(.horizontal, 18).frame(height: 56)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            Picker("Collection", selection: Binding(
                get: { model.collection },
                set: { showCollection($0) }
            )) {
                ForEach(AquariumModel.Collection.allCases) { collection in
                    Text(collection.rawValue).tag(collection)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .disabled(model.loadState != .ready || model.isSaving)

            if model.collection == .aquarium {
                aquariumFilters
            }

            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.displayedFish) { fish in
                            resultRow(fish).id(fish.id)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                }
                .onChange(of: model.selectedID, initial: true) { _, id in
                    if let id { reader.scrollTo(id) }
                }
            }
            .accessibilityLabel(model.collection == .aquarium ? "Fish" : "Released Fish")
        }
    }

    // Keep selection in the model. A filtered-out row must never write
    // a second selection back while the search results are changing.
    private func resultRow(_ fish: Fish) -> some View {
        let selected = model.selectedID == fish.id
        return Button {
            model.selectedID = fish.id
            searchFocused = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: selected ? "fish.fill" : "fish")
                    .foregroundStyle(fish.category.tint)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: fish.title).font(.body.weight(.medium))
                    Text(verbatim: fish.contextLabel).font(.caption).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(selected ? Color.teal.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(fish.title), \(fish.contextLabel)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var aquariumFilters: some View {
        HStack(spacing: 8) {
            Picker("Category", selection: $model.categoryFilter) {
                Text("All Categories").tag(nil as FishCategory?)
                ForEach(FishCategory.allCases) { category in
                    Text(category.title).tag(Optional(category))
                }
            }
            Picker("Project", selection: $model.projectFilter) {
                Text("All Projects").tag(nil as String?)
                ForEach(model.projects, id: \.self) { project in
                    Text(project).tag(Optional(project))
                }
            }
        }
        .labelsHidden()
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .disabled(model.loadState != .ready || model.activeFish.isEmpty || model.isSaving)
    }

    @ViewBuilder
    private var detail: some View {
        switch model.loadState {
        case .notLoaded, .loading:
            ProgressView("Opening Aquarium")
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn’t Open the Aquarium", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Retry") { Task { await model.load() } }
            }
        case .ready:
            if model.collection == .aquarium && model.displayedFish.isEmpty {
                aquariumPlaceholder
            } else if model.collection == .released && model.releasedFish.isEmpty && !model.hasFilters {
                ContentUnavailableView(
                    "No Released Fish",
                    systemImage: "fish",
                    description: Text("Released fish stay here until you restore or permanently delete them.")
                )
            } else if model.displayedFish.isEmpty {
                ContentUnavailableView {
                    Label("No Matching Fish", systemImage: "magnifyingglass")
                } actions: {
                    Button("Clear Search", action: model.resetFilters)
                }
            } else if let fish = model.selectedFish {
                fishDetail(fish)
            } else {
                ContentUnavailableView("Select a Fish", systemImage: "fish")
            }
        }
    }

    private var aquariumPlaceholder: some View {
        ContentUnavailableView {
            Label(
                model.hasFilters ? "No Matching Fish" : "Your Aquarium Is Empty",
                systemImage: model.hasFilters ? "magnifyingglass" : "fish"
            )
        } description: {
            if !model.hasFilters { Text("Save a command you’ll want to find again.") }
        } actions: {
            if model.hasFilters {
                Button("Clear Search and Filters", action: model.resetFilters)
            } else {
                Button("New Fish", action: model.newFish)
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
            }
        }
    }

    private func fishDetail(_ fish: Fish) -> some View {
        FishDetail(fish: fish, isSaving: model.isSaving, copy: copy, edit: { model.editingFish = fish }) { action in
            if action == .deletePermanently {
                deletionCandidate = fish
                confirmDeletion = true
            } else {
                perform(action, for: fish)
            }
        }
        .id(fish.id)
        .onChange(of: fish.id, initial: true) { _, id in onDetails?(id) }
    }

    private func feedbackBar(_ feedback: LifecycleFeedback) -> some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                Label {
                    Text(verbatim: feedback.message)
                } icon: {
                    Image(systemName: feedback.isError ? "exclamationmark.circle" : "checkmark.circle")
                        .foregroundStyle(feedback.isError ? .red : .teal)
                }
                .font(.callout)
                Spacer(minLength: 0)
                if feedback.offersReleasedFish {
                    Button("View Released Fish") { showCollection(.released) }
                        .disabled(model.isSaving)
                }
                Button {
                    self.feedback = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Dismiss Message")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .background(.bar)
    }

    private func showCollection(_ collection: AquariumModel.Collection) {
        guard !model.isSaving else { return }
        model.showCollection(collection)
        feedback = nil
    }

    private func perform(_ action: FishLifecycleAction, for fish: Fish) {
        Task {
            guard !model.isSaving else { return }
            feedback = nil
            do {
                try await model.changeLifecycle(action, for: fish.id)
                switch action {
                case .release:
                    feedback = LifecycleFeedback(message: "Fish released.", offersReleasedFish: true)
                case .restore:
                    feedback = LifecycleFeedback(message: "Fish restored to the aquarium.")
                case .deletePermanently:
                    feedback = LifecycleFeedback(message: "Fish permanently deleted.")
                }
            } catch {
                feedback = LifecycleFeedback(
                    message: "Couldn’t \(action.verb) the fish. \(error.localizedDescription)",
                    isError: true
                )
            }
        }
    }
}

private struct FishDetail: View {
    let fish: Fish
    let isSaving: Bool
    let copy: () -> Void
    let edit: () -> Void
    let changeLifecycle: (FishLifecycleAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "fish")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(fish.category.tint)
                    .frame(width: 50, height: 50)
                    .background(fish.category.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: fish.title)
                        .font(.title2.weight(.semibold))
                        .lineLimit(2)
                        .help(fish.title)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: fish.contextLabel)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if fish.releasedAt == nil {
                    Button("Edit", systemImage: "pencil", action: edit)
                        .disabled(isSaving)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(fish.category == .command ? "Command" : "Text")
                        .font(.headline)
                    Spacer()
                    Button("Copy Text", systemImage: "document.on.document", action: copy)
                        .buttonStyle(.borderedProminent).tint(.teal)
                    .help("Copy the saved text to the clipboard")
                }
                ScrollView {
                    Text(verbatim: fish.body)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(16)
                }
                .frame(minHeight: 56, maxHeight: .infinity)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12))
            }

            HStack(spacing: 12) {
                Spacer()
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Saving")
                }
                if fish.releasedAt == nil {
                    Button("Release Fish", systemImage: "arrow.right.circle") {
                        changeLifecycle(.release)
                    }
                    .help("Move this fish to Released Fish")
                } else {
                    Button("Restore Fish", systemImage: "arrow.uturn.backward") {
                        changeLifecycle(.restore)
                    }
                    Button("Delete Permanently…", role: .destructive) {
                        changeLifecycle(.deletePermanently)
                    }
                }
            }
            .disabled(isSaving)
        }
        .padding(20)

    }
}

private extension FishLifecycleAction {
    var verb: String {
        switch self {
        case .release: "release"
        case .restore: "restore"
        case .deletePermanently: "permanently delete"
        }
    }
}

private extension Fish {
    var contextLabel: String {
        if let project { return "\(category.title) · \(project)" }
        return category.title
    }
}

private extension FishCategory {
    var tint: Color {
        switch self {
        case .command: .teal
        case .reminder: .orange
        case .task: .blue
        case .idea: .purple
        }
    }
}
