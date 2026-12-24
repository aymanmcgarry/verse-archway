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

/// The verse inside the door. Small and large.
struct DoorVerse: View {
    let content: VerseContent
    let large: Bool
    var fullColor = true

    var body: some View {
        let c = ArchColors.of(content.style)
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let step = large ? w * 0.045 : w * 0.038
            let top = large ? h * 0.05 : h * 0.038
            let opening = large ? w * 0.7 : w * 0.76
            ZStack {
                if fullColor { Arches(style: content.style, top: top, step: step, opening: opening) }
                VStack(spacing: large ? 12 : 5) {
                    Text(large ? content.full : content.short)
                        .font(.verse(large ? 23 : 17, bold: !large)).lineSpacing(large ? 1 : -1).minimumScaleFactor(0.5)
                        .foregroundStyle(fullColor ? c.ink : .white)
                    Text(content.verse.ref).font(.ui(large ? 14 : 11.5, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(fullColor ? c.accent : .white).widgetAccentable()
                }
                .multilineTextAlignment(.center)
                .frame(width: fullColor ? opening - (large ? 34 : 14) : w - 28)
                .padding(.top, fullColor ? top + step * 3 + opening * (large ? 0.14 : 0.16) : 14)
                .padding(.bottom, large ? 20 : 9)
            }
            .frame(width: w, height: h)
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
