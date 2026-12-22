import Foundation
import OpenScreensCore
import SwiftUI

/// Compose text locally, then type it on the remote computer.
///
/// Writing in a local field first means everything the device offers for
/// text works: dictation, emoji, input methods for other scripts, password
/// managers, autocorrection. The finished text is then typed remotely as
/// characters.
struct TypeTextSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: RemoteSession

    @State private var text = ""
    @State private var pressesReturn = false
    @FocusState private var isFocused: Bool

    #if os(iOS)
    @AppStorage("typeText.savedTexts") private var savedTextData = Data()
    #endif

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                TextEditor(text: $text)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 12, style: .continuous))
                    .focused($isFocused)
                    .frame(minHeight: 120)
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("Type, dictate or paste text here.")
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }

                #if os(iOS)
                savedTextMenu
                #endif

                Toggle("Press Return Afterwards", isOn: $pressesReturn)

                Text("The text is typed on \(session.computer.displayName) wherever its cursor is.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .navigationTitle("Type Text")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    // Not the "Type" that names a kind of thing, which
                    // other languages say with another word.
                    Button(LocalizedStringResource(
                        "Type (verb)", defaultValue: "Type",
                        comment: "A button that types the text on the remote computer.")
                    ) {
                        send()
                    }
                    .disabled(text.isEmpty || !session.canSendInput)
                }
            }
        }
        #if os(macOS)
        .frame(width: 440, height: 320)
        #else
        .presentationDetents([.medium, .large])
        #endif
        .onAppear { isFocused = true }
        .onDisappear { session.requestKeyboardFocus() }
    }

    #if os(iOS)
    private var savedTexts: [String] {
        (try? JSONDecoder().decode([String].self, from: savedTextData)) ?? []
    }

    private var savedTextMenu: some View {
        Menu {
            ForEach(savedTexts, id: \.self) { saved in
                Button(snippetTitle(saved)) { text = saved }
            }
            Button("Save Current Text", systemImage: "plus") {
                updateSavedTexts([text] + savedTexts)
            }
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || savedTexts.contains(text))

            if !savedTexts.isEmpty {
                Menu("Remove Saved Text", systemImage: "trash") {
                    ForEach(savedTexts, id: \.self) { saved in
                        Button(snippetTitle(saved), role: .destructive) {
                            updateSavedTexts(savedTexts.filter { $0 != saved })
                        }
                    }
                }
            }
        } label: {
            Label("Saved Text", systemImage: "bookmark")
        }
    }

    private func snippetTitle(_ saved: String) -> String {
        let trimmed = saved.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(while: { !$0.isNewline }).prefix(80))
    }

    private func updateSavedTexts(_ texts: [String]) {
        if let data = try? JSONEncoder().encode(texts) {
            savedTextData = data
        }
    }
    #endif

    private func send() {
        let pending = text
        let finishWithReturn = pressesReturn
        dismiss()
        // Let the sheet get out of the way so the remote window is active
        // again before the keystrokes arrive.
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            for line in pending.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if line.offset > 0 {
                    session.tap(.special(.returnKey))
                }
                session.type(String(line.element))
            }
            if finishWithReturn {
                session.tap(.special(.returnKey))
            }
        }
    }
}
