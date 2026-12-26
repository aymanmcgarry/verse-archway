import SwiftUI

struct MainButton: ButtonStyle {
    var fill = Look.accent
    var text = Color.white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(18, .semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(text)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill, in: .rect(cornerRadius: 28))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.rect(cornerRadius: 28))
    }
}

struct QuietButton: ButtonStyle {
    var text = Look.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.multilineTextAlignment(.center)
            .font(.ui(16.5, .semibold))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct RoundButton: View {
    let symbol: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.18), in: .circle)
        }
        .accessibilityLabel(label)
    }
}

/// White rounded group with hairlines between its rows.
struct CardGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(.white)
            .clipShape(.rect(cornerRadius: 22))
    }
}

struct Row: View {
    let title: LocalizedStringKey
    var value = ""
    var symbol: String? = "chevron.forward"
    var last = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // Side by side, very large Arabic words would break in the middle.
        let stacked = Look.isArabic && textSize.isAccessibilitySize
        let words = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 10))
        HStack(spacing: 10) {
            words {
                Text(title).font(.ui(17.5, .semibold)).foregroundStyle(Look.ink).multilineTextAlignment(.leading)
                if !stacked { Spacer(minLength: 8) }
                if !value.isEmpty {
                    Text(value).font(.ui(15.5)).foregroundStyle(Look.quiet).multilineTextAlignment(stacked ? .leading : .trailing)
                }
            }
            if stacked { Spacer(minLength: 8) }
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: symbol == "chevron.forward" ? 13 : 15, weight: symbol == "checkmark" ? .bold : .semibold))
                    .foregroundStyle(symbol == "checkmark" ? Look.accent : Look.quiet)
                    .frame(width: 20)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(minHeight: 54)
        .contentShape(.rect)
        .overlay(alignment: .bottom) { if !last { Look.line.frame(height: 1) } }
        .accessibilityElement(children: .combine)
    }
}

/// The lilac page behind every screen that opens from the main one. Scrolls when text is large.
struct Page<Content: View, Footer: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        ScrollView {
            VStack(spacing: 16) { content }
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            // Without buttons there is nothing to hide the list under.
            if Footer.self != EmptyView.self {
                VStack(spacing: 4) { footer }.padding(.horizontal, 20).padding(.bottom, 6)
                    // Hides the list where it scrolls under the buttons.
                    .background { Look.page.padding(.top, -8).ignoresSafeArea() }
            }
        }
        .background(Look.page.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .preferredColorScheme(.light)
    }
}

extension Page where Footer == EmptyView {
    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title: title, content: content, footer: { EmptyView() })
    }
}

extension View {
    /// On an iPad this app can open in a window, with Apple's window buttons in the top corner. This moves the view beside them.
    @ViewBuilder func clearOfWindowButtons() -> some View {
        if #available(iOS 26.0, *), UIDevice.current.model.hasPrefix("iPad") { containerCornerOffset(.leading) } else { self }
    }
}

/// Keeps words that scroll up from running into the clock.
struct UnderClock: View {
    let color: Color

    var body: some View {
        Color.clear.frame(height: 0).frame(maxWidth: .infinity).background(color, ignoresSafeAreaEdges: .top)
    }
}

struct Note: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).font(.ui(15)).foregroundStyle(Look.quiet).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.horizontal, 8)
    }
}
