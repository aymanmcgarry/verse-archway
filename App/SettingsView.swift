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

/// Apple's page for changing or cancelling a plan. On iOS 27 it sometimes doesn't come, without saying so (Dec 30, 2026).
/// Then the next press opens the same page through the App Store's address.
struct PlanPage {
    static let address = URL(string: "https://apps.apple.com/account/subscriptions")!

    var isShown = false {
        // Nobody reads and closes a page this fast.
        didSet { if oldValue, !isShown, Date.now.timeIntervalSince(pressed) < 1 { didNotCome = true } }
    }
    private var pressed = Date.distantPast
    private var didNotCome = false

    /// True when the address has to be opened instead.
    mutating func press(at now: Date = .now) -> Bool {
        // The button can't be pressed under Apple's page, so a page that should be there by now has not come.
        let missing = isShown || didNotCome
        isShown = !missing
        pressed = now; didNotCome = false
        return missing
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var planPage = PlanPage()
    @State private var restored: Bool?

    var body: some View {
        Page(title: "Settings") {
            CardGroup {
                Menu {
                    Picker("Bible", selection: Bindable(model).choices.bible) {
                        ForEach(Bible.allCases, id: \.self) { Text($0.fullName).tag($0) }
                    }
                } label: { Row(title: "Bible", value: model.choices.bible.tapName, symbol: "chevron.up.chevron.down") }
                NavigationLink { StepsView(place: .lockScreen) } label: { Row(title: "Add to Lock Screen") }
                NavigationLink { StepsView(place: .homeScreen) } label: { Row(title: "Add to Home Screen") }
                NavigationLink { IconsView() } label: { Row(title: "App icon", last: true) }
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
                    Button { if planPage.press() { openURL(PlanPage.address) } } label: { Row(title: "Manage subscription") }
                }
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
        .manageSubscriptionsSheet(isPresented: $planPage.isShown)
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
                part("What stays on your iPhone", "Your Bible, topics, style, reminder times, favorite verses, the verse you keep or learn by heart and the chapter you read last are saved on your iPhone so the app and its widgets can use them. If you put your own photo behind the verse, the app keeps a small copy of that one photo and sees no others. Deleting the app deletes all of it.")
                part("Payments", "Apple handles every payment. We never see your name, card or Apple Account.")
                part("Reminders", "Your iPhone creates the reminders itself. They are not sent from a server.")
                part("If you write to us", "We get your email address and what you write, and use them only to answer you. The app adds only its name and version.")
                part("Bible text", "All Bible text is from the King James Version and the World English Bible. Both are in the public domain in the United States.")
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
