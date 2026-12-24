import ArchwayCore
import SwiftUI
import WidgetKit

struct VerseContent {
    let verse: Verse
    let bible: Bible
    let style: ArchStyle

    var full: String { verse.text(bible) }
    var short: String { verse.short(bible) }
}

/// Text left, door right.
struct MediumVerse: View {
    let content: VerseContent
    /// False when the iPhone tints widgets in one color.
    var fullColor = true

    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment: .leading) {
                if fullColor {
                    Arches(style: content.style, top: h * 0.1, step: h * 0.07, opening: h * 0.39, centerX: g.size.width * 0.762)
                }
                VStack(alignment: .leading, spacing: 7) {
                    Text(content.full.count <= 95 ? content.full : content.short)
                        .font(.verse(20)).lineSpacing(-1).minimumScaleFactor(0.55)
                    Text(content.verse.ref).font(.ui(13, .semibold)).lineLimit(1).minimumScaleFactor(0.8).widgetAccentable()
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
        .accessibilityLabel(text)
    }
}

/// The verse inside the door. Small and large.
struct DoorVerse: View {
    let content: VerseContent
    let large: Bool
    var fullColor = true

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
                    Arches(style: content.style, top: p.top, step: p.step, opening: p.opening)
                    VStack(spacing: large ? 8 : 3) {
                        VerseInDoor(text: large ? content.full : content.short, opening: p.opening, height: p.text, margin: p.margin, sizes: p.sizes, bold: !large, ink: c.ink)
                        Text(content.verse.ref).font(.ui(large ? 14 : 11.5, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                            .foregroundStyle(c.accent).frame(width: p.opening - 2 * p.margin)
                    }
                    .padding(.top, p.apex)
                }
            } else {
                VStack(spacing: large ? 12 : 5) {
                    Text(large ? content.full : content.short).font(.verse(large ? 23 : 17, bold: !large)).minimumScaleFactor(0.5)
                    Text(content.verse.ref).font(.ui(large ? 14 : 11.5, .semibold)).lineLimit(1).minimumScaleFactor(0.75).widgetAccentable()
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
            Text(content.short).font(.verse(15, bold: true)).lineSpacing(-2).minimumScaleFactor(0.65)
            Text(content.verse.ref).font(.ui(12, .semibold)).lineLimit(1).widgetAccentable()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
