import SwiftUI

struct StepsView: View {
    enum Place { case lockScreen, homeScreen }

    @Environment(AppModel.self) private var model
    let place: Place
    /// On the first day only, the page ends the welcome. Not a closure: SwiftUI can't compare those, so it took the page for a new one
    /// each time it looked, and on iOS 27 it sometimes drew the page again and again for minutes (Dec 29, 2026).
    var endsWelcome = false

    var body: some View {
        let _ = Self._printChanges()
        Page(title: endsWelcome ? "Add the widget" : (place == .lockScreen ? "Add to Lock Screen" : "Add to Home Screen")) {
            if place == .lockScreen {
                Step(title: "1. Hold your Lock Screen", text: "Tap Customize, then Lock Screen.") { MiniPhone(clock: true, mark: .finger) }
                Step(title: "2. Tap the space under the clock", text: "A list of widgets opens.") { MiniPhone(clock: true, mark: .box) }
                Step(title: "3. Choose Verse Archway", text: "Tap the wide one, then Done.") { MiniPhone(clock: true, mark: .widget) }
            } else {
                Step(title: "1. Hold an empty spot", text: "Do this on your Home Screen, until the apps shake.") { MiniPhone(clock: false, mark: .finger) }
                Step(title: "2. Tap Edit, then Add Widget", text: "Search for Verse Archway.") { MiniPhone(clock: false, mark: .box) }
                Step(title: "3. Swipe to pick a size", text: "Tap Add Widget, then Done.") { MiniPhone(clock: false, mark: .widget) }
            }
        } footer: {
            if endsWelcome {
                Button("I’ve added it") { model.finishedWelcome() }.buttonStyle(MainButton())
                Button("Skip for now") { model.finishedWelcome() }.buttonStyle(QuietButton())
            }
        }
    }
}

private struct Step<Picture: View>: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey
    @ViewBuilder let picture: Picture
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let _ = Self._printChanges()
        // Very large words need the full width, or they break in the middle.
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            picture
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.ui(18.5, .bold)).foregroundStyle(Look.ink)
                Text(text).font(.ui(15.5)).foregroundStyle(Look.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }
}

private struct MiniPhone: View {
    enum Mark { case finger, box, widget }
    let clock: Bool
    let mark: Mark

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0x0A5CFF), Color(hex: 0x0A1F86)], startPoint: .top, endPoint: .bottom)
            if clock {
                Text(verbatim: "9:41").font(.system(size: 29, weight: .semibold)).foregroundStyle(.white).padding(.top, 10)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(13), spacing: 6), count: 4), spacing: 6) {
                    ForEach(0..<4, id: \.self) { _ in RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.55)).frame(height: 13) }
                }
                .padding(.top, 20)
            }
            Group {
                switch mark {
                case .finger:
                    Circle().fill(.white.opacity(0.5)).frame(width: 32).background(Circle().fill(.white.opacity(0.25)).frame(width: 46)).padding(.top, 6)
                case .box:
                    RoundedRectangle(cornerRadius: 9).strokeBorder(.white, lineWidth: 2).frame(width: 68, height: 32)
                case .widget:
                    HStack(spacing: 6) {
                        Door(style: .cobalt).frame(width: 20, height: 28)
                        Capsule().fill(Color(hex: 0x9FB2CC)).frame(height: 6)
                    }
                    .padding(.horizontal, 7).frame(width: 68, height: 40).background(.white, in: .rect(cornerRadius: 10))
                }
            }
            .padding(.top, 54)
        }
        .frame(width: 92, height: 112)
        .clipShape(.rect(cornerRadius: 16))
        .accessibilityHidden(true)
    }
}

struct OldStepsView: View {

    let place: StepsView.Place
    /// Set on the first day only, when the page ends the welcome.
    var finish: (() -> Void)?

    var body: some View {
        let _ = Self._printChanges()
        Page(title: finish == nil ? (place == .lockScreen ? "Add to Lock Screen" : "Add to Home Screen") : "Add the widget") {
            if place == .lockScreen {
                Step(title: "1. Hold your Lock Screen", text: "Tap Customize, then Lock Screen.") { MiniPhone(clock: true, mark: .finger) }
                Step(title: "2. Tap the space under the clock", text: "A list of widgets opens.") { MiniPhone(clock: true, mark: .box) }
                Step(title: "3. Choose Verse Archway", text: "Tap the wide one, then Done.") { MiniPhone(clock: true, mark: .widget) }
            } else {
                Step(title: "1. Hold an empty spot", text: "Do this on your Home Screen, until the apps shake.") { MiniPhone(clock: false, mark: .finger) }
                Step(title: "2. Tap Edit, then Add Widget", text: "Search for Verse Archway.") { MiniPhone(clock: false, mark: .box) }
                Step(title: "3. Swipe to pick a size", text: "Tap Add Widget, then Done.") { MiniPhone(clock: false, mark: .widget) }
            }
        } footer: {
            if let finish {
                Button("I’ve added it", action: finish).buttonStyle(MainButton())
                Button("Skip for now", action: finish).buttonStyle(QuietButton())
            }
        }
    }
}

