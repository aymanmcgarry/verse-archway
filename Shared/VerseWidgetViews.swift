import AppIntents
import ArchwayCore
import SwiftUI
import WidgetKit

/// A tap on the verse in a Home Screen widget. Runs without opening the app.
struct SwapBibleIntent: AppIntent {
    static let title: LocalizedStringResource = "Read this verse in the other Bible, or show its hidden words"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        await Self.swap(at: .now)
        // iOS renews only the widget that was tapped.
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }

    static func swap(at date: Date) async { AppGroup.store.tapVerse(at: date, plus: await PlusProduct.currentState()) }
}

/// Makes the verse in a real widget a button. In pictures of widgets it stays plain.
struct Tappable<Words: View>: View {
    let on: Bool
    var isLearning = false
    @ViewBuilder let words: Words

    var body: some View {
        if on {
            Button(intent: SwapBibleIntent()) { words.contentShape(.rect) }
                .buttonStyle(.plain)
                .accessibilityHint(isLearning ? "Shows or hides the words" : "Shows this verse in the other Bible")
        } else {
            words
        }
    }
}

/// Where the verse is from and, if there is room, what a tap on it shows.
struct Reference: View {
    let content: VerseContent
    let size: CGFloat
    let tappable: Bool

    var body: some View {
        if tappable {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    ref
                    mark
                    Text(content.tapName).font(.ui(size - 1, .medium)).lineLimit(1)
                }
                HStack(spacing: 5) { ref; mark }
                HStack(spacing: 5) { ref.minimumScaleFactor(0.75); mark }
            }
        } else {
            ref.minimumScaleFactor(0.75)
        }
    }

    private var ref: some View { Text(content.verse.ref).font(.ui(size, .semibold)).lineLimit(1) }
    private var mark: some View { Image(systemName: content.tapSymbol).font(.system(size: size - 3, weight: .bold)).accessibilityHidden(true) }
}

extension VerseContent {
    /// What a tap on the verse shows.
    var tapName: String {
        guard isLearning else { return bible.other.tapName }
        return hiding > 0 ? String(localized: "Show the words") : String(localized: "Hide the words")
    }
    var tapSymbol: String { isLearning ? (hiding > 0 ? "eye" : "eye.slash") : "arrow.left.arrow.right" }
}

/// Text left, door right.
struct MediumVerse: View {
    let content: VerseContent
    /// False when the iPhone tints widgets in one color.
    var fullColor = true
    var tappable = false

    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment: .leading) {
                if fullColor {
                    Arches(style: content.style, top: h * 0.1, step: h * 0.07, opening: h * 0.39, centerX: g.size.width * 0.762, photo: OwnPhoto.image(content.photo, .widget), wordsOnWall: true)
                }
                Tappable(on: tappable, isLearning: content.isLearning) {
                    let long = content.full.count > 95
                    VStack(alignment: .leading, spacing: 7) {
                        Text(long ? content.short : content.full).accessibilityLabel(long ? content.spokenShort : content.spokenFull)
                            .font(.verse(20)).lineSpacing(-1).minimumScaleFactor(0.55)
                        Reference(content: content, size: 13, tappable: tappable).widgetAccentable()
                    }
                }
                .foregroundStyle(.white)
                .frame(maxHeight: h - 28)
                .frame(width: fullColor ? g.size.width * 0.48 : g.size.width - 36, alignment: .leading)
                .padding(.leading, 18)
            }
            .frame(width: g.size.width, height: h, alignment: .leading)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// A verse whose lines follow the arch. Fills the lit opening from its top edge down.
struct VerseInDoor: View {
    let text: String
    let opening: CGFloat
    let height: CGFloat
    let margin: CGFloat
    let sizes: ClosedRange<CGFloat>
    var bold = false
    let ink: Color
    /// What VoiceOver says, if not the text.
    var spoken: String?

    static func fit(_ text: String, opening: CGFloat, height: CGFloat, margin: CGFloat, sizes: ClosedRange<CGFloat>, bold: Bool) -> DoorText {
        let font = UIFont(name: bold ? "Newsreader-SemiBold" : "Newsreader-Medium", size: 100) ?? .systemFont(ofSize: 100)
        return DoorText.fit(text, opening: opening, height: height, margin: margin, sizes: Double(sizes.lowerBound)...Double(sizes.upperBound)) {
            ($0 as NSString).size(withAttributes: [.font: font]).width / 100
        }
    }

    var body: some View {
        let t = Self.fit(text, opening: opening, height: height, margin: margin, sizes: sizes, bold: bold)
        VStack(spacing: 0) {
            ForEach(Array(t.lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(.custom(bold ? "Newsreader-SemiBold" : "Newsreader-Medium", fixedSize: t.size))
                    .lineLimit(1).minimumScaleFactor(0.8).frame(height: t.lineHeight)
            }
        }
        .foregroundStyle(ink)
        .frame(width: opening - margin)
        .padding(.top, t.top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? text)
    }
}

/// The verse inside the door. Small and large.
struct DoorVerse: View {
    let content: VerseContent
    let large: Bool
    var fullColor = true
    var tappable = false

    /// Where things sit in a widget of this size. The tests use it to check every verse.
    struct Plan {
        let step, top, opening, text, margin: CGFloat
        let sizes: ClosedRange<CGFloat>
        var apex: CGFloat { top + step * 3 }

        init(_ size: CGSize, large: Bool) {
            step = size.width * (large ? 0.045 : 0.038)
            top = size.height * (large ? 0.05 : 0.038)
            opening = size.width * (large ? 0.7 : 0.76)
            text = size.height - top - step * 3 - (large ? 48 : 27)
            margin = large ? 15 : 7
            sizes = large ? 14...23 : 9...17
        }
    }

    var body: some View {
        let c = ArchColors.of(content.style)
        GeometryReader { g in
            if fullColor {
                let p = Plan(g.size, large: large)
                ZStack(alignment: .top) {
                    Arches(style: content.style, top: p.top, step: p.step, opening: p.opening, photo: OwnPhoto.image(content.photo, .widget))
                    Tappable(on: tappable, isLearning: content.isLearning) {
                        VStack(spacing: large ? 8 : 3) {
                            VerseInDoor(text: large ? content.full : content.short, opening: p.opening, height: p.text, margin: p.margin, sizes: p.sizes, bold: !large, ink: c.ink, spoken: large ? content.spokenFull : content.spokenShort)
                            Reference(content: content, size: large ? 14 : 11.5, tappable: tappable)
                                .foregroundStyle(c.accent).frame(width: p.opening - 2 * p.margin)
                        }
                    }
                    .padding(.top, p.apex)
                }
            } else {
                Tappable(on: tappable, isLearning: content.isLearning) {
                    VStack(spacing: large ? 12 : 5) {
                        Text(large ? content.full : content.short).accessibilityLabel(large ? content.spokenFull : content.spokenShort).font(.verse(large ? 23 : 17, bold: !large)).minimumScaleFactor(0.5)
                        Reference(content: content, size: large ? 14 : 11.5, tappable: tappable).widgetAccentable()
                    }
                }
                .foregroundStyle(.white).multilineTextAlignment(.center)
                .padding(14)
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// Under the clock on the Lock Screen.
struct LockVerse: View {
    let content: VerseContent

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(content.short).accessibilityLabel(content.spokenShort).font(.verse(15, bold: true)).lineSpacing(-2).minimumScaleFactor(0.65)
            Text(content.verse.ref).font(.ui(12, .semibold)).lineLimit(1).widgetAccentable()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: VerseEntry

    var body: some View { WidgetDrawing(entry: entry, family: family, fullColor: mode == .fullColor) }
}

/// One entry, in every size the widget comes in. It lives here, not with the widgets, so the tests can reach it.
struct WidgetDrawing: View {
    let entry: VerseEntry
    let family: WidgetFamily
    let fullColor: Bool

    /// The color behind it, where the iPhone paints one.
    static func wall(_ entry: VerseEntry) -> Color { ArchColors.of(entry.content.style).walls[0] }

    var body: some View {
        switch family {
        case .systemSmall:
            DoorVerse(content: entry.content, large: false, fullColor: fullColor, tappable: true)
        case .systemLarge:
            DoorVerse(content: entry.content, large: true, fullColor: fullColor, tappable: true)
        case .accessoryRectangular:
            LockVerse(content: entry.content)
        case .accessoryInline:
            ViewThatFits {
                Text("\(entry.content.short) \(entry.content.verse.ref)")
                Text(entry.content.short)
                Text(entry.content.verse.ref)
            }
        default:
            MediumVerse(content: entry.content, fullColor: fullColor, tappable: true)
        }
    }
}
