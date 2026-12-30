import ArchwayCore
import SwiftUI

/// What was tapped, as the user's own widget would show it now. The price comes on the next page.
struct PreviewPage: View {
    @Environment(AppModel.self) private var model
    let want: Want
    @Binding var showsPrices: Bool

    var body: some View {
        GeometryReader { g in
            let width = min(338, g.size.width - 60), room = g.size.height * 0.52
            VStack(spacing: 14) {
                Spacer(minLength: 0)
                picture(min(width, room / 354 * 338))
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    Text(title).font(.verse(29, relativeTo: .title)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                    Text(detail).font(.ui(17)).foregroundStyle(.white)
                }
                .multilineTextAlignment(.center).minimumScaleFactor(0.6)
                Button("Get it with Plus") { showsPrices = true }.buttonStyle(MainButton(fill: Look.gold, text: Color(hex: 0x2A14B8))).padding(.top, 4)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .frame(maxWidth: 520, maxHeight: .infinity).padding(.horizontal, 24).padding(.top, 60).padding(.bottom, 12)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func picture(_ width: CGFloat) -> some View {
        switch want {
        case .icon(let style): IconPicture(style: style, size: width * 0.5)
        case .day:
            let small = (width - 14) / 2
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(small), spacing: 14), count: 2), spacing: 10) {
                ForEach(DayPart.allCases) { part in
                    VStack(spacing: 6) {
                        widget(Calendar.current.date(bySettingHour: part.hour, minute: 30, second: 0, of: .now) ?? .now, large: false, CGSize(width: small, height: small))
                        Text(part.name).font(.ui(14.5, .semibold)).foregroundStyle(.white)
                    }
                }
            }
            .frame(width: width)
        default: widget(.now, large: true, CGSize(width: width, height: width * 354 / 338))
        }
    }

    /// Drawn like the widget on the Home Screen.
    private func widget(_ date: Date, large: Bool, _ size: CGSize) -> some View {
        DoorVerse(content: model.preview(of: want, at: date), large: large)
            .frame(width: size.width, height: size.height).clipShape(.rect(cornerRadius: large ? 26 : 22))
            .overlay { RoundedRectangle(cornerRadius: large ? 26 : 22).strokeBorder(.white.opacity(0.25), lineWidth: 1) }
    }

    private var title: LocalizedStringKey {
        switch want {
        case .topic(let topic): "\(topic.name) on your widget"
        case .style(let style): "Your verse in \(style.name)"
        case .day, .nightReminder: "One widget that follows your day"
        case .keep: "This verse stays on your widget"
        case .learn: "Learn this verse by heart"
        case .photo: "Your photo behind the verse"
        case .icon(let style): "Your app icon in \(style.name)"
        }
    }

    private var detail: LocalizedStringKey {
        switch want {
        case .topic: "A new verse every 3 hours."
        case .style: "In the app and on your widgets."
        case .day, .nightReminder: "A topic and a light for each part of your day. You choose the topics."
        case .keep: "Until you choose another one."
        case .learn: "Every day more words shrink to their first letter. Tap the widget to see them all."
        case .photo: "It stays on this iPhone."
        case .icon: "\(ArchStyle.allCases.count) colors to choose from."
        }
    }
}
