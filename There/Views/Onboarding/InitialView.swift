// InitialView.swift

import SwiftUI

struct InitialView: View {
    @Environment(\.database) var database
    @State private var email: String = ""
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 80) {
            LeftPanel()
            RightPanel(email: $email, saveEmail: saveEmail)
        }
        .padding()
    }

    func signupForThere(email: String) async -> Bool {
        var hostname: String {
            #if DEBUG
                return "http://localhost:8000"
            #else
                return "https://headline.inline.chat"
            #endif
        }
        let url = URL(string: "\(hostname)/api/there/signup")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let timeZone = TimeZone.current.identifier
        let body: [String: Any] = ["email": email, "timeZone": timeZone]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    func saveEmail() async -> Bool {
        let success = await signupForThere(email: email)
        if success {
            Analytics.capture("user_signed_up",
                              userProperties: ["email": email],
                              userPropertiesSetOnce: ["date_of_sign_up": Date.now])
            UserDefaults.standard.set(email, forKey: "userEmail")
            UserDefaults.standard.set(true, forKey: "hasCompletedInitialSetup")
        }
        return success
    }
}

#Preview {
    InitialView()
        .frame(width: 600, height: 400)
}
