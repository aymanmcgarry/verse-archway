import ArchwayCore
import StoreKit
import SwiftUI

enum Links {
    /// Our terms, which give each app under Apple's standard license.
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    /// Answers to common questions, and how to write to us.
    static let help = URL(string: "https://jobcatcherapp.com/support/verse-archway")!
    /// Opens an email with only the app's name and version filled in.
    static let feedback: URL = {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        var mail = URLComponents(string: "mailto:inquiries@jobcatcherapp.com")!
        mail.queryItems = [URLQueryItem(name: "subject", value: "Verse Archway \(version)")]
        return mail.url!
    }()
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var managesPlan = false
    @State private var restored: Bool?

    var body: some View {
        Page(title: "Settings") {
            CardGroup {
                Menu {
                    Picker("Bible", selection: Bindable(model).choices.bible) {
                        ForEach(Bible.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                } label: { Row(title: "Bible", value: model.choices.bible.name, symbol: "chevron.up.chevron.down") }
                NavigationLink { StepsView(place: .lockScreen) } label: { Row(title: "Add to Lock Screen") }
                NavigationLink { StepsView(place: .homeScreen) } label: { Row(title: "Add to Home Screen", last: true) }
            }
            CardGroup {
                switch model.plus {
                case .none:
                    Button { model.openPlus() } label: { Row(title: "Get Plus", value: model.shop.monthly.map { String(localized: "\($0.displayPrice) a month") } ?? "") }
                case .monthly:
                    Row(title: "Plus", value: String(localized: "Monthly plan"), symbol: "checkmark")
                case .yearly:
                    Row(title: "Plus", value: String(localized: "Yearly plan"), symbol: "checkmark")
                }
                if model.plus.isActive || model.paymentFailed {
                    // Apple's own page: change between monthly and yearly, cancel, or fix a refused card.
                    Button { managesPlan = true } label: { Row(title: "Manage subscription") }
                }
                NavigationLink { NewEachMonthView() } label: { Row(title: "New each month") }
                Button { Task { restored = await model.restore() } } label: { Row(title: "Restore purchase", symbol: nil, last: true) }
            }
            CardGroup {
                Button {
                    // Without an email app, our help page has another way to write.
                    openURL(Links.feedback) { opened in if !opened { openURL(Links.help) } }
                } label: { Row(title: "Send feedback") }
                NavigationLink { PrivacyView() } label: { Row(title: "Privacy policy") }
                Link(destination: Links.terms) { Row(title: "Terms") }
                Link(destination: Links.help) { Row(title: "Help and contact", last: true) }
            }
            Note("Nothing you do in this app leaves your iPhone, unless you write to us.")
        }
        .buttonStyle(.plain)
        .manageSubscriptionsSheet(isPresented: $managesPlan)
        .alert(restored == true ? "Plus is back" : "No purchase found", isPresented: Binding(get: { restored != nil }, set: { if !$0 { restored = nil } })) {
        } message: {
            Text(restored == true ? "Everything is open again." : "There is no active Plus on this Apple Account.")
        }
    }
}

struct PrivacyView: View {
    var body: some View {
        Page(title: "Privacy policy") {
            VStack(alignment: .leading, spacing: 14) {
                part("What we collect", "Nothing. Verse Archway has no account, no ads and no tracking, and it sends no information about you to us or to anyone else.")
                part("What stays on your iPhone", "Your Bible, topic, style and reminder time are saved on your iPhone so the app and its widgets can use them. Deleting the app deletes them.")
                part("Payments", "Apple handles every payment. We never see your name, card or Apple Account.")
                part("Reminders", "Your iPhone creates the reminders itself. They are not sent from a server.")
                part("If you write to us", "We get your email address and what you write, and use them only to answer you. The app adds only its name and version.")
                part("Bible text", "The verses are from the King James Version and the World English Bible. Both are in the public domain in the United States.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20).background(.white, in: .rect(cornerRadius: 22))
        }
    }

    private func part(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.ui(17.5, .bold)).foregroundStyle(Look.ink).accessibilityAddTraits(.isHeader)
            Text(text).font(.ui(16)).foregroundStyle(Look.quiet)
        }
    }
}
