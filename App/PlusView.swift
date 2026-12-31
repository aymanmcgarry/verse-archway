import ArchwayCore
import StoreKit
import SwiftUI

struct PlusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.purchase) private var purchase
    /// Something that can be shown comes on the user's own verse first, then the prices.
    @State private var showsPrices = false
    @State private var choseYearly = false
    @State private var isBuying = false
    @State private var alert: Message?

    private enum Message: String, Identifiable {
        case failed, waiting, nothingFound
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if let want = model.want, want != .nightReminder, !showsPrices {
                    PreviewPage(want: want, showsPrices: $showsPrices)
                        .overlay(alignment: .topTrailing) { RoundButton(symbol: "xmark", label: "Close") { dismiss() }.padding(.horizontal, 24).padding(.top, 10) }
                } else {
                    prices
                }
            }
            .background(Color(hex: 0x120A4D).ignoresSafeArea())
            .overlay(alignment: .top) { UnderClock(color: Color(hex: 0x120A4D)) }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .task { await model.shop.load() }
        .alert(item: $alert) { message in
            switch message {
            case .failed:
                Alert(title: Text("Plus was not bought"), message: Text("You were not charged. The free daily verse keeps working."),
                      primaryButton: .default(Text("Try again")) { buy() }, secondaryButton: .cancel(Text("Not now")))
            case .waiting:
                Alert(title: Text("Waiting for approval"), message: Text("Plus opens by itself once the purchase is approved."))
            case .nothingFound:
                Alert(title: Text("No purchase found"), message: Text("There is no active Plus on this Apple Account."))
            }
        }
    }

    private var prices: some View {
        GeometryReader { g in
            // On an iPhone SE the doors shrink, so the renewal terms show without scrolling.
            let short = g.size.height < 700 && g.size.width <= 600
            ScrollView {
                VStack(spacing: short ? 10 : 16) {
                    HStack(alignment: .top) {
                        Text("A verse for what you face").font(.verse(short ? 24 : 36, relativeTo: .largeTitle)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading).clearOfWindowButtons().accessibilityAddTraits(.isHeader)
                        RoundButton(symbol: "xmark", label: "Close") { dismiss() }
                    }
                    doors(height: g.size.width > 600 ? 190 : short ? 46 : min(110, max(70, g.size.height * 0.13)), spacing: short ? 10 : 16)
                    Spacer(minLength: 0)
                    buying
                }
                .padding(.horizontal, 24).padding(.top, g.safeAreaInsets.top < 10 ? 18 : 6)
                .frame(maxWidth: 620, minHeight: g.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var topics: Int { Topic.allCases.count }
    private var styles: Int { ArchStyle.allCases.count }

    private func doors(height: CGFloat, spacing: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: 4), spacing: spacing) {
            ForEach(Topic.allCases.prefix(8)) { topic in
                VStack(spacing: 8) {
                    Door(style: topic.style).frame(height: height)
                    Text(topic.name).font(.ui(13.5, .semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder private var buying: some View {
        VStack(spacing: 12) {
            VStack(spacing: 5) {
                Text("Verse Archway Plus").font(.ui(18, .bold)).foregroundStyle(Look.gold).multilineTextAlignment(.center)
                Text("A widget that follows your day, all \(topics) topics and \(styles)\u{00A0}styles, a new verse every 3 hours, your own photo and learning by heart")
                    .font(.ui(16.5, .semibold)).foregroundStyle(.white).multilineTextAlignment(.center)
            }
            Text("1 new topic and 1 new style in each monthly update")
                .font(.ui(15, .semibold)).foregroundStyle(Look.gold).multilineTextAlignment(.center)
            if let monthly = model.shop.monthly, let yearly = model.shop.yearly {
                // One above the other when text is very large, so a price is never cut off.
                let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    PriceCard(price: monthly.displayPrice, note: "a month", selected: !choseYearly) { choseYearly = false }
                    PriceCard(price: yearly.displayPrice, note: "a year", selected: choseYearly) { choseYearly = true }
                }
                .fixedSize(horizontal: false, vertical: true)
                Button { buy() } label: {
                    if isBuying {
                        ProgressView().tint(Color(hex: 0x2A14B8))
                    } else {
                        Text(choseYearly ? "Subscribe for \(yearly.displayPrice) a year" : "Subscribe for \(monthly.displayPrice) a month")
                    }
                }
                .buttonStyle(MainButton(fill: .white, text: Color(hex: 0x2A14B8))).disabled(isBuying)
                Text(choseYearly
                    ? "\(yearly.displayPrice) today. Renews every year until you cancel. The daily verse stays free."
                    : "\(monthly.displayPrice) today. Renews every month until you cancel. The daily verse stays free.")
                    .font(.ui(14)).foregroundStyle(.white).multilineTextAlignment(.center)
            } else if model.shop.isLoading {
                ProgressView().tint(.white).frame(height: 160)
            } else {
                Text("The price did not load. Check your internet connection.").font(.ui(16)).foregroundStyle(.white).multilineTextAlignment(.center)
                Button("Try again") { Task { await model.shop.load() } }.buttonStyle(MainButton(fill: .white, text: Color(hex: 0x2A14B8)))
            }
            // Side by side the largest letters broke inside the words.
            let row = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 28))
            row {
                Button {
                    Task { if await model.restore() { model.grantWant(); dismiss() } else { alert = .nothingFound } }
                } label: { smallLink("Restore") }
                Link(destination: Links.terms) { smallLink("Terms") }
                NavigationLink { PrivacyView() } label: { smallLink("Privacy") }
            }
            .font(.ui(14, .semibold)).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    /// Small to read, but as tall to tap as any other button.
    private func smallLink(_ title: LocalizedStringKey) -> some View {
        Text(title).frame(minWidth: 44, minHeight: 44).contentShape(.rect)
    }

    private func buy() {
        guard !isBuying, let product = choseYearly ? model.shop.yearly : model.shop.monthly else { return }
        isBuying = true
        Task {
            let outcome = await model.buy(product, with: purchase)
            isBuying = false
            switch outcome {
            case .bought: dismiss()
            case .cancelled: break
            case .waiting: alert = .waiting
            case .failed: alert = .failed
            }
        }
    }
}

private struct PriceCard: View {
    let price: String
    let note: LocalizedStringKey
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(price).font(.verse(30, bold: true)).foregroundStyle(selected ? Look.gold : .white).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    if selected { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Look.gold) }
                }
                Text(note).font(.ui(14.5, .semibold)).foregroundStyle(.white).multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: .infinity, alignment: .leading)
            .background(selected ? Color(hex: 0x2B1C86) : .clear, in: .rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(selected ? Look.gold : Color(hex: 0x8577C9), lineWidth: selected ? 2.5 : 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Shown once after a plan stops.
struct EndedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.openURL) private var openURL
    @State private var planPage = PlanPage()

    var body: some View {
        ScrollView { message }
            .scrollBounceBehavior(.basedOnSize)
            .manageSubscriptionsSheet(isPresented: $planPage.isShown)
            .presentationDetents(textSize.isAccessibilitySize ? [.large] : [.height(300), .medium])
            .presentationBackground(.white)
            .preferredColorScheme(.light)
    }

    private var message: some View {
        VStack(spacing: 12) {
            Text("Plus has ended").font(.verse(28, bold: true, relativeTo: .title)).foregroundStyle(Look.ink).multilineTextAlignment(.center)
            Text(model.paymentFailed
                ? "Apple could not take your payment. Everything you chose is saved."
                : "You’re back on the free daily verse. Everything you chose is saved.")
                .font(.ui(17)).foregroundStyle(Look.quiet).multilineTextAlignment(.center)
            Button("OK") { dismiss() }.buttonStyle(MainButton()).padding(.top, 8)
            if model.paymentFailed {
                // Fixing the card brings the same plan back. Buying again is not needed.
                Button("Check my payment") { if planPage.press() { openURL(PlanPage.address) } }.buttonStyle(QuietButton())
            } else {
                Button("Get Plus again") {
                    dismiss()
                    // The Plus page can only open after this sheet has gone.
                    Task { try? await Task.sleep(for: .seconds(0.6)); model.openPlus() }
                }
                .buttonStyle(QuietButton())
            }
        }
        .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 8)
    }
}
