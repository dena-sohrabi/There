import SwiftUI

/// A question or error shown inside the menu bar window.
///
/// System alerts close the menu bar window and appear detached in a corner
/// of the screen, where their buttons don't respond to clicks. Prompts stay
/// inside the window instead.
struct Prompt: Identifiable {
    let id = UUID()
    var title: String
    var message: String? = nil
    /// Shows a text field with this placeholder. The confirm action receives
    /// its trimmed text and stays disabled while the field is empty.
    var placeholder: String? = nil
    /// Without a confirm title, the prompt only offers OK.
    var confirmTitle: String? = nil
    var onConfirm: (String) -> Void = { _ in }
}

struct PromptOverlay: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        if let prompt = appState.prompt {
            PromptCard(prompt: prompt) {
                if appState.prompt?.id == prompt.id { appState.prompt = nil }
            }
            .id(prompt.id)
            .transition(.opacity)
        }
    }
}

private struct PromptCard: View {
    let prompt: Prompt
    let dismiss: () -> Void
    @State private var text = ""
    @FocusState private var fieldFocused: Bool
    @State private var appeared = false

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canConfirm: Bool { prompt.placeholder == nil || !trimmed.isEmpty }

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}

            VStack(alignment: .leading, spacing: 10) {
                Text(prompt.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let message = prompt.message, !message.isEmpty {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let placeholder = prompt.placeholder {
                    TextField(placeholder, text: $text)
                        .textFieldStyle(.roundedBorder)
                        .focused($fieldFocused)
                        .onSubmit(confirm)
                }
                HStack {
                    Spacer()
                    if let confirmTitle = prompt.confirmTitle {
                        Button("Cancel", role: .cancel, action: dismiss)
                            .keyboardShortcut(.cancelAction)
                        Button(confirmTitle, action: confirm)
                            .keyboardShortcut(.defaultAction)
                            .disabled(!canConfirm)
                    } else {
                        Button("OK", action: dismiss)
                            .keyboardShortcut(.defaultAction)
                    }
                }
            }
            .padding(16)
            .frame(width: 260)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.08))
            )
            .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
            .scaleEffect(appeared ? 1 : 0.94)
        }
        .onAppear {
            fieldFocused = prompt.placeholder != nil
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { appeared = true }
        }
    }

    private func confirm() {
        guard canConfirm else { return }
        // Dismiss first: the action may present a follow-up prompt.
        dismiss()
        prompt.onConfirm(trimmed)
    }
}
