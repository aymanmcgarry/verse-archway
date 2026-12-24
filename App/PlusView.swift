import ArchwayCore
import StoreKit
import SwiftUI

struct PlusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var choseOnce = false
    @State private var isBuying = false
    @State private var alert: Message?

    private enum Message: String, Identifiable {
        case failed, waiting, nothingFound
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                ScrollView {
                    VStack(spacing: 16) {
                        HStack(alignment: .top) {
                            Text("Open eight more topics").font(.verse(36, relativeTo: .largeTitle)).foregroundStyle(.white)
                                .frame(maxWidth: 240, alignment: .leading).accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            RoundButton(symbol: "xmark", label: "Close") { dismiss() }
                        }
                        doors(height: min(116, max(76, g.size.height * 0.15)))
                        Spacer(minLength: 0)
                        buying
                    }
                    .padding(.horizontal, 24).padding(.top, 6)
                    .frame(minHeight: g.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(Color(hex: 0x120A4D).ignoresSafeArea())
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

    private func doors(height: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: 4), spacing: 16) {
            ForEach(Topic.allCases) { topic in
                VStack(spacing: 8) {
                    Door(style: topic.style).frame(height: height)
                    Text(topic.rawValue).font(.ui(13.5, .semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder private var buying: some View {
        VStack(spacing: 12) {
            Text("All 8 topics, a new verse every 3 hours, 6\u{00A0}styles and a daily reminder")
                .font(.ui(17, .semibold)).foregroundStyle(.white).multilineTextAlignment(.center)
            if let yearly = model.shop.yearly, let once = model.shop.once {
                HStack(spacing: 12) {
                    PriceCard(price: yearly.displayPrice, note: "a year", selected: !choseOnce) { choseOnce = false }
                    PriceCard(price: once.displayPrice, note: "once, never expires", selected: choseOnce) { choseOnce = true }
                }
                .fixedSize(horizontal: false, vertical: true)
                Button { buy() } label: {
                    if isBuying { ProgressView().tint(Color(hex: 0x2A14B8)) } else { Text("Open everything") }
                }
                .buttonStyle(MainButton(fill: .white, text: Color(hex: 0x2A14B8))).disabled(isBuying)
                Text(choseOnce
                    ? "One payment, nothing renews. You get a license to use Plus under the Terms below."
                    : "\(yearly.displayPrice) today, then \(yearly.displayPrice) every year until you cancel. The daily verse stays free.")
                    .font(.ui(14)).foregroundStyle(.white).multilineTextAlignment(.center)
            } else if model.shop.isLoading {
                ProgressView().tint(.white).frame(height: 160)
            } else {
                Text("The price did not load. Check your internet connection.").font(.ui(16)).foregroundStyle(.white).multilineTextAlignment(.center)
                Button("Try again") { Task { await model.shop.load() } }.buttonStyle(MainButton(fill: .white, text: Color(hex: 0x2A14B8)))
            }
            HStack(spacing: 28) {
                Button("Restore") {
                    Task { if await model.restore() { model.grantWant(); dismiss() } else { alert = .nothingFound } }
                }
                Link("Terms", destination: Links.terms)
                NavigationLink("Privacy") { PrivacyView() }
            }
            .font(.ui(14, .semibold)).foregroundStyle(.white).frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
    }

    private func buy() {
        guard !isBuying, let product = choseOnce ? model.shop.once : model.shop.yearly else { return }
        isBuying = true
        Task {
            let outcome = await model.buy(product)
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
    let note: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(price).font(.verse(27, bold: true)).foregroundStyle(selected ? Look.gold : .white).lineLimit(1).minimumScaleFactor(0.6)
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

/// Shown once after a yearly plan runs out.
struct EndedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("Plus has ended").font(.verse(28, bold: true, relativeTo: .title)).foregroundStyle(Look.ink)
            Text("You’re back on the free daily verse. Your topic, style and reminder time are saved.")
                .font(.ui(17)).foregroundStyle(Look.quiet).multilineTextAlignment(.center)
            Button("OK") { dismiss() }.buttonStyle(MainButton()).padding(.top, 8)
            Button("Get Plus again") {
                dismiss()
                // The Plus page can only open after this sheet has gone.
                Task { try? await Task.sleep(for: .seconds(0.6)); model.openPlus() }
            }
            .buttonStyle(QuietButton())
        }
        .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 8)
        .presentationDetents([.height(300), .medium])
        .presentationBackground(.white)
        .preferredColorScheme(.light)
    }
}
