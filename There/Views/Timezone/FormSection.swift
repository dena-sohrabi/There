import SwiftUI

struct FormSection: View {
    @Binding var name: String
    @Binding var city: String
    @Binding var selectedTimeZone: TimeZone?
    @Binding var isShowingPopover: Bool
    @ObservedObject var searchCompleter: SearchCompleter
    @Binding var countryEmoji: String
    @Binding var image: NSImage?
    @State var showError: Bool = false
    var isEditing: Bool = false
    let saveEntry: () -> Void
    private var isValid: Bool {
        !city.isEmpty && selectedTimeZone != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            StyledLabel(title: "Name")
            Input(text: $name, placeholder: "eg. Dena or London Office")
                .padding(.bottom, 6)
                .onSubmit {
                    if isValid {
                        Analytics.capture("timezone_added")
                        saveEntry()
                    } else {
                        withAnimation(.easeIn(duration: 0.1)) {
                            showError = true
                        }
                    }
                }
            if !city.isEmpty {
                SecondaryButton(title: city) {
                    withAnimation(.easeOut(duration: 0.1)) {
                        showError = false
                    }
                    isShowingPopover = true
                }
                .popover(isPresented: $isShowingPopover) {
                    CitySearchResults(
                        searchCompleter: searchCompleter,
                        isShowingPopover: $isShowingPopover,
                        selectedCity: $city,
                        selectedTimezone: $selectedTimeZone,
                        countryEmoji: $countryEmoji
                    )
                }
            } else {
                SecondaryButton(title: "Set location / timezone") {
                    withAnimation(.easeOut(duration: 0.1)) {
                        showError = false
                    }
                    isShowingPopover = true
                }
                .popover(isPresented: $isShowingPopover) {
                    CitySearchResults(
                        searchCompleter: searchCompleter,
                        isShowingPopover: $isShowingPopover,
                        selectedCity: $city,
                        selectedTimezone: $selectedTimeZone,
                        countryEmoji: $countryEmoji
                    )
                }
            }

            if showError {
                Text("Please select a location and timezone")
                    .font(.caption)
                    .foregroundColor(.red)
                    .fontWeight(.medium)
                    .transition(.opacity)
            }

            PrimaryButton(title: isEditing ? "Update" : "Add", action: {
                if isValid {
                    saveEntry()
                    Analytics.capture("timezone_added")
                } else {
                    withAnimation(.easeIn(duration: 0.1)) {
                        showError = true
                    }
                }

            })
            .disabled(!isValid)
            .opacity(isValid ? 1 : 0.6)
            .padding(.top, 8)
        }
    }
}
