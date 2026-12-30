import ArchwayCore
import SwiftUI

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var showsSteps = false
    /// Where the words start. The doors end there, because white words can't be read on the pale one.
    @State private var wordsTop: CGFloat = 430
    @Environment(\.dynamicTypeSize) private var textSize
    private let blue = Color(hex: 0x1A0C86)

    var body: some View {
        // A plain switch, not a page that slides in: on iOS 27 the slide could keep the iPhone busy for minutes (Dec 30, 2026).
        ZStack {
            if showsSteps { steps.transition(.opacity) } else { welcome.transition(.opacity) }
        }
        .animation(Debug.variant == "N" ? nil : .easeInOut(duration: 0.25), value: showsSteps)
        .task { if Debug.auto { try? await Task.sleep(for: .seconds(1.5)); showsSteps = true } }
        .preferredColorScheme(showsSteps ? .light : .dark)
    }

    private var steps: some View {
        NavigationStack {
            StepsView(place: .lockScreen, endsWelcome: true)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showsSteps = false } label: { Image(systemName: "chevron.backward").fontWeight(.semibold) }
                            .tint(Look.ink).accessibilityLabel("Back").accessibilityIdentifier("BackButton")
                    }
                }
        }
    }

    private var welcome: some View {
        GeometryReader { g in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("A Bible verse on your Lock Screen, every day")
                        .font(.verse(34, relativeTo: .largeTitle)).foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { wordsTop = $0 }
                    Text("Which Bible would you like?").font(.ui(16.5)).foregroundStyle(.white).padding(.top, 6)
                    ForEach(Bible.allCases, id: \.self) { bible in BibleCard(bible: bible, selected: model.choices.bible == bible) { model.choices.bible = bible } }
                    Button("Continue") { showsSteps = true }
                        .buttonStyle(MainButton(fill: Look.gold, text: Color(hex: 0x2A14B8))).padding(.top, 6)
                    Text("Free to use. No account, no ads.").font(.ui(15)).foregroundStyle(.white).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 26).padding(.bottom, 12)
                .frame(minHeight: g.size.height, alignment: .bottom)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(textSize.isAccessibilitySize ? .top : .bottom)
        }
        .background(alignment: .top) {
            // Very large text fills the page, and white words can't be read on the pale door.
            if !textSize.isAccessibilitySize {
                let size = min(1, max(0, wordsTop / 430))
                Arches(style: .cobalt, top: 84 * size, step: 34 * size, opening: 112 * size)
                    .frame(height: 430 * size)
                    .overlay(alignment: .bottom) { LinearGradient(colors: [blue.opacity(0), blue], startPoint: .top, endPoint: .bottom).frame(height: 180 * size) }
                    .ignoresSafeArea()
            }
        }
        .background(blue.ignoresSafeArea())
        .overlay(alignment: .top) { if textSize.isAccessibilitySize { UnderClock(color: blue) } }
    }
}

private struct BibleCard: View {
    let bible: Bible
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bible.name).font(.ui(18, .semibold)).foregroundStyle(selected ? Look.ink : .white)
                    Text(bible.note).font(.ui(15)).foregroundStyle(selected ? Look.quiet : .white)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 25)).foregroundStyle(selected ? Look.accent : .white)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .background(selected ? .white : .white.opacity(0.12), in: .rect(cornerRadius: 18))
            .overlay { if !selected { RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.5), lineWidth: 1.5) } }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
