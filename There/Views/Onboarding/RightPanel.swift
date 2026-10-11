// RightPanel.swift

import SwiftUI

struct RightPanel: View {
    @Binding var email: String
    let saveEmail: () async -> Bool
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) var presentationMode
    @AppStorage("analyticsEnabled") private var analyticsEnabled = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Please enter your email")
                .font(.callout)
                .fontWeight(.medium)
                .padding(.bottom, 2)

            Input(text: $email, placeholder: "dena@example.com")

            Toggle("Share anonymous usage analytics", isOn: $analyticsEnabled)
                .toggleStyle(.switch)
                .onChange(of: analyticsEnabled) { newValue in
                    Analytics.setEnabled(newValue)
                }

            if let errorMessage = errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.top, 4)
            }

            PrimaryButton(title: isSubmitting ? "Working..." : "Continue", action: {
                guard !email.isEmpty else {
                    errorMessage = "Please enter a valid email address."
                    return
                }

                errorMessage = nil
                isSubmitting = true

                Task {
                    let success = await saveEmail()
                    await MainActor.run {
                        isSubmitting = false
                        if success {
                            appState.presentMenu()
                            presentationMode.wrappedValue.dismiss()
                        } else {
                            errorMessage = "Signup failed. Please try again."
                        }
                    }
                }
            })
            .disabled(isSubmitting)

            SecondaryButton(title: "Skip", action: {
                UserDefaults.standard.setValue(true, forKey: "hasCompletedInitialSetup")
                Analytics.capture("sign_up_skipped", properties: ["date": Date.now])
                appState.presentMenu()
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}
