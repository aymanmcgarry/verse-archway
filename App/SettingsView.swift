import ArchwayCore
import StoreKit
import SwiftUI

enum Links {
    /// Apple's standard terms for apps.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// The support address. Settings shows "Contact us" only when this is filled in.
    static let contact: URL? = nil
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var managesPlan = false
    @State private var restored: Bool?
    @State private var boughtOnce = false
    @State private var failed = false
    @State private var isBuying = false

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
                    Button { model.openPlus() } label: { Row(title: "Get Plus", value: model.shop.yearly.map { "\($0.displayPrice) a year" } ?? "") }
                    Button { Task { restored = await model.restore() } } label: { Row(title: "Restore purchase", symbol: nil, last: true) }
                case .yearly:
                    Button { managesPlan = true } label: { Row(title: "Plus", value: "Yearly") }
                    if let once = model.shop.once {
                        Button { keepForGood(once) } label: { Row(title: "Pay once instead", value: once.displayPrice, last: true) }
                    }
                case .lifetime:
                    Row(title: "Plus", value: "Never expires", symbol: "checkmark", last: true)
                }
            }
            if model.plus == .yearly, model.shop.once != nil {
                Note("Paying once gives you a license to use Plus under the Terms below. It never expires.")
            }
            CardGroup {
                NavigationLink { PrivacyView() } label: { Row(title: "Privacy policy") }
                Link(destination: Links.terms) { Row(title: "Terms", last: Links.contact == nil) }
                if let contact = Links.contact { Link(destination: contact) { Row(title: "Contact us", last: true) } }
            }
            Note("Nothing you do in this app leaves your iPhone.")
        }
        .buttonStyle(.plain)
        .manageSubscriptionsSheet(isPresented: $managesPlan)
        .alert(restored == true ? "Plus is back" : "No purchase found", isPresented: Binding(get: { restored != nil }, set: { if !$0 { restored = nil } })) {
        } message: {
            Text(restored == true ? "Everything is open again." : "There is no active Plus on this Apple Account.")
        }
        .alert("Plus never expires now", isPresented: $boughtOnce) {
            Button("Cancel yearly plan") { managesPlan = true }
            Button("Later", role: .cancel) {}
        } message: {
            Text("Your yearly plan is still on. Cancel it so you are not charged again.")
        }
        .alert("Plus was not bought", isPresented: $failed) {} message: { Text("You were not charged. Your yearly plan keeps working.") }
    }

    private func keepForGood(_ product: Product) {
        guard !isBuying else { return }
        isBuying = true
        Task {
            defer { isBuying = false }
            switch await model.buy(product) {
            case .bought: boughtOnce = true
            case .failed: failed = true
            case .cancelled, .waiting: break
            }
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
                part("Bible text", "The verses are from the King James Version and the World English Bible. Both are in the public domain in the United States.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20).background(.white, in: .rect(cornerRadius: 22))
        }
    }

    private func part(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.ui(17.5, .bold)).foregroundStyle(Look.ink).accessibilityAddTraits(.isHeader)
            Text(text).font(.ui(16)).foregroundStyle(Look.quiet)
        }
    }
}
