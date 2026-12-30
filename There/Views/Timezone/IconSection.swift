import SwiftUI

struct IconSection: View {
    @Binding var image: NSImage?
    @Binding var countryEmoji: String
    @Binding var pickedFlag: Bool

    var body: some View {
        VStack {
            IconView(
                image: $image,
                countryEmoji: $countryEmoji,
                pickedFlag: $pickedFlag
            )
            .padding(.bottom, 6)
        }
    }
}

struct SocialMediaInput: View {
    let platform: String
    @Binding var username: String
    @Binding var image: NSImage?
    @Binding var isPresented: Bool
    @State private var request: Task<Void, Never>?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading) {
            StyledLabel(title: platform == "X" ? "Enter an \(platform) username" : "Enter a \(platform) username")
                .padding(.top, 8)
            Input(text: $username, placeholder: "eg. dena_sohrabi")
                .onChange(of: username) { _ in request?.cancel() }
                .onSubmit(loadPhoto)
        }
        .onDisappear { request?.cancel() }
        .alert("Couldn’t load photo", isPresented: $failed) {}
    }

    private func loadPhoto() {
        request?.cancel()
        let text = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let handle = (text.hasPrefix("@") ? String(text.dropFirst()) : text).lowercased()
        guard !handle.isEmpty, handle.count <= (platform == "X" ? 15 : 32),
              handle.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) else {
            failed = true
            return
        }
        request = Task {
            do {
                let url = URL(string: "https://unavatar.io")!
                    .appendingPathComponent(platform.lowercased())
                    .appendingPathComponent(handle)
                    .appending(queryItems: [URLQueryItem(name: "fallback", value: "false")])
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      http.mimeType?.hasPrefix("image/") == true,
                      let photo = NSImage(data: data), photo.isValid else { throw URLError(.cannotDecodeContentData) }
                guard !Task.isCancelled, isPresented else { return }
                image = photo
                isPresented = false
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}
