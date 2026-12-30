import AppKit
import SwiftUI

struct FishEditor: View {
    let model: AquariumModel
    @FocusState private var titleFocused: Bool
    @Binding private var draft: Fish
    private var isSaving: Bool { model.isSaving }
    @State private var confirmDiscard = false

    private let original: Fish
    private let isNew: Bool

    init(model: AquariumModel, draft: Binding<Fish>, original: Fish?) {
        self.model = model
        _draft = draft
        self.original = original ?? Fish(id: draft.wrappedValue.id)
        isNew = original == nil
    }

    private var hasChanges: Bool {
        draft != original || !draft.body.utf8.elementsEqual(original.body.utf8)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "New Fish" : "Edit Fish")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    Text("Title")
                    TextField("Check current branch", text: $draft.title)
                        .accessibilityLabel("Title")
                        .focused($titleFocused)
                }
                GridRow {
                    Text("Category")
                    Picker("Category", selection: $draft.category) {
                        ForEach(FishCategory.allCases) { category in
                            Text(category.title).tag(category)
                        }
                    }
                    .labelsHidden()
                }
                GridRow {
                    Text("Project")
                    TextField("Optional", text: Binding(
                        get: { draft.project ?? "" },
                        set: { draft.project = $0.isEmpty ? nil : $0 }
                    ))
                    .accessibilityLabel("Project")
                }
            }
            .disabled(isSaving)

            VStack(alignment: .leading, spacing: 6) {
                Text("Text").font(.headline)
                PlainTextEditor(text: $draft.body, isEditable: !isSaving)
                    .frame(minHeight: 80, maxHeight: 210)
            }

            if let saveError = model.editorError {
                Label(saveError, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Saving")
                }
                Button("Cancel") {
                    if hasChanges {
                        confirmDiscard = true
                    } else {
                        model.editingFish = nil
                    }
                }
                .keyboardShortcut(.cancelAction)
                .disabled(isSaving)

                Button("Save Fish") { Task { await model.submitDraft() } }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .disabled(!draft.hasRequiredText || isSaving)
            }
        }
        .padding(24)
        .frame(maxWidth: 580)
        .onAppear { titleFocused = true }
        .interactiveDismissDisabled(hasChanges || isSaving)
        .alert("Discard Unsaved Changes?", isPresented: $confirmDiscard) {
            Button("Keep Editing", role: .cancel) {}
            Button("Discard Changes", role: .destructive) { model.editingFish = nil }
        }
    }
}

private struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.borderType = .lineBorder
        if let textView = scrollView.documentView as? NSTextView {
            textView.isRichText = false
            textView.importsGraphics = false
            textView.isAutomaticQuoteSubstitutionEnabled = false
            textView.isAutomaticDashSubstitutionEnabled = false
            textView.isAutomaticTextReplacementEnabled = false
            textView.isAutomaticSpellingCorrectionEnabled = false
            textView.isAutomaticLinkDetectionEnabled = false
            textView.isContinuousSpellCheckingEnabled = false
            textView.allowsUndo = true
            textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
            textView.textContainerInset = NSSize(width: 8, height: 8)
            textView.setAccessibilityLabel("Text")
            textView.delegate = context.coordinator
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        guard let textView = scrollView.documentView as? NSTextView else { return }
        textView.isEditable = isEditable
        if !textView.string.utf8.elementsEqual(text.utf8) {
            textView.string = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            if let textView = notification.object as? NSTextView {
                text.wrappedValue = textView.string
            }
        }
    }
}
