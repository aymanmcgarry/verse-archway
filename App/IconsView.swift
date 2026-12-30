import ArchwayCore
import SwiftUI

/// The app's icon in the color of each style.
@MainActor enum AppIcon {
    static func name(_ style: ArchStyle) -> String? { style.isFree ? nil : "Icon\(style.rawValue)" }

    static var current: ArchStyle { ArchStyle.allCases.first { name($0) == UIApplication.shared.alternateIconName } ?? .cobalt }

    static func use(_ style: ArchStyle) {
        guard current != style, UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(name(style)) { _ in }
    }
}

struct IconPicture: View {
    let style: ArchStyle
    let size: CGFloat

    var body: some View {
        Image("icon-\(style.rawValue)").resizable().frame(width: size, height: size).clipShape(.rect(cornerRadius: size * 0.225)).accessibilityHidden(true)
    }
}

struct IconsView: View {
    @Environment(AppModel.self) private var model
    @State private var current = AppIcon.current

    var body: some View {
        let plus = model.plus.isActive
        Page(title: "App icon") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 20) {
                // Icons come with the app. A style that an update adds gets its icon in the same update.
                ForEach(ArchStyle.allCases) { style in
                    let locked = !style.isFree && !plus
                    Button {
                        if locked { return model.openPlus(for: .icon(style)) }
                        AppIcon.use(style); current = style; model.didFinishSomething()
                    } label: {
                        VStack(spacing: 9) {
                            IconPicture(style: style, size: 84)
                                .overlay { if style == current { RoundedRectangle(cornerRadius: 25).strokeBorder(Look.accent, lineWidth: 3).padding(-6) } }
                            HStack(spacing: 5) {
                                Text(style.name).font(.ui(16, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                if locked { Image(systemName: "lock").font(.system(size: 13, weight: .semibold)).foregroundStyle(Look.quiet) }
                            }
                            .foregroundStyle(Look.ink)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 6).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(style.name)
                    .accessibilityValue(locked ? "Part of Plus" : "")
                    .accessibilityAddTraits(style == current ? .isSelected : [])
                }
            }
            .padding(.top, 6)
            Note("Changes the icon on your Home Screen.")
        }
        .onAppear { current = AppIcon.current }
    }
}
