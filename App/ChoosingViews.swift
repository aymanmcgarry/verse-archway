import ArchwayCore
import PhotosUI
import SwiftUI

struct TopicsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let choices = model.inForce, plus = model.plus.isActive, locked = !plus
        let new = Newest.topic
        let kept = choices.keptVerse.flatMap { VerseLibrary.shared.verses([$0]).first }
        let byDay = choices.followsDay && kept == nil, topicNow = byDay || kept != nil ? nil : choices.topic, daily = !byDay && kept == nil && choices.topic == nil
        Page(title: "Topics") {
            CardGroup {
                if let kept {
                    Button { model.stopKeeping() } label: {
                        Row(title: choices.learningSince == nil ? "One verse stays: \(kept.ref)" : "By heart: \(kept.ref)", value: String(localized: "Stop"), symbol: nil)
                    }
                    .buttonStyle(.plain)
                }
                Button { model.pick(topic: nil) } label: {
                    Row(title: "Daily verse", value: String(localized: "Free"), symbol: daily ? "checkmark" : nil, last: true)
                }
                .accessibilityAddTraits(daily ? .isSelected : [])
            }
            DayTile(locked: locked, selected: byDay) { model.pick(.day) }
            if byDay {
                CardGroup { NavigationLink(value: Place.day) { Row(title: "Choose the topics", last: true) } }
            }
            // One tile per row when text is large, so names stay clear of the doors.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 13), count: textSize >= .xxLarge ? 1 : 2), spacing: 13) {
                ForEach(Topic.allCases) { topic in
                    Button { model.pick(topic: topic) } label: { TopicTile(topic: topic, locked: locked, selected: topicNow == topic, isNew: topic == new) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(topic == new ? String(localized: "\(topic.name), new") : topic.name)
                        .accessibilityValue(locked ? "Part of Plus" : "")
                        .accessibilityAddTraits(topicNow == topic ? .isSelected : [])
                }
            }
            CardGroup {
                if locked {
                    Button { model.openPlus() } label: { Row(title: "New verse", value: String(localized: "Once a day"), symbol: "lock", last: true) }
                } else if topicNow == nil {
                    Row(title: "New verse", value: byDay ? String(localized: "4 times a day") : kept != nil ? String(localized: "Never") : String(localized: "Once a day"), symbol: nil, last: true)
                } else {
                    Menu {
                        Picker("New verse", selection: Bindable(model).choices.everyThreeHours) {
                            Text("Every 3 hours").tag(true)
                            Text("Once a day").tag(false)
                        }
                    } label: {
                        Row(title: "New verse", value: choices.everyThreeHours ? String(localized: "Every 3 hours") : String(localized: "Once a day"), symbol: "chevron.up.chevron.down", last: true)
                    }
                }
            }
            Note("Your widgets show verses from the topic you pick.")
        } footer: {
            if plus {
                Button("Done") { dismiss() }.buttonStyle(MainButton())
            } else {
                Button("See Plus") { model.openPlus() }.buttonStyle(MainButton())
            }
        }
        .sensoryFeedback(.selection, trigger: choices)
    }
}

/// The widget that follows the day, above the topics.
private struct DayTile: View {
    @Environment(\.dynamicTypeSize) private var textSize
    let locked: Bool
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        if selected || locked { Image(systemName: selected ? "checkmark" : "lock").font(.system(size: 15, weight: .bold)) }
                        Text("Follow your day").font(.ui(18.5, .semibold))
                    }
                    Text("A topic and a light for morning, midday, evening and night").font(.ui(14.5)).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                // Very large words need the whole width.
                if !textSize.isAccessibilitySize { DayDoors() }
            }
            .foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: 0x120A4D), in: .rect(cornerRadius: 18)).contentShape(.rect)
            .overlay { if selected { RoundedRectangle(cornerRadius: 23).strokeBorder(Look.accent, lineWidth: 3).padding(-6) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Follow your day")
        .accessibilityHint("A topic and a light for morning, midday, evening and night")
        .accessibilityValue(locked ? "Part of Plus" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TopicTile: View {
    let topic: Topic
    let locked: Bool
    let selected: Bool
    let isNew: Bool

    var body: some View {
        GeometryReader { g in
            Arches(style: topic.style, top: 10, step: 9, opening: 22, centerX: g.size.width - 24)
        }
        .overlay(alignment: .leading) {
            VStack(alignment: .leading) {
                HStack(spacing: 7) {
                    if selected || locked { Image(systemName: selected ? "checkmark" : "lock").font(.system(size: 15, weight: .bold)) }
                    if isNew { NewMark() }
                }
                .frame(height: 20)
                Spacer(minLength: 0)
                Text(topic.name).font(.ui(17.5, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 11)
        }
        .frame(height: 78)
        .clipShape(.rect(cornerRadius: 16))
        .overlay { if selected { RoundedRectangle(cornerRadius: 21).strokeBorder(Look.accent, lineWidth: 3).padding(-6) } }
    }
}

struct NewMark: View {
    var body: some View {
        Text("New").font(.ui(13, .bold)).foregroundStyle(Look.ink)
            .padding(.horizontal, 8).padding(.vertical, 2).background(.white, in: .capsule)
            .dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityHidden(true)
    }
}

struct StylesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var picked: PhotosPickerItem?
    @State private var photoFailed = false

    var body: some View {
        let choices = model.inForce, byDay = choices.followsDay && choices.dayLight && choices.keptVerse == nil
        let current = byDay ? nil : choices.style, plus = model.plus.isActive
        let new = Newest.style
        Page(title: "Styles") {
            photo(choices.photo, plus: plus)
            if byDay { Note("The colors follow your day. Pick a style to keep one all day.") }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 17), GridItem(.flexible())], spacing: 15) {
                ForEach(ArchStyle.allCases) { style in
                    let locked = !style.isFree && !plus
                    Button { model.pick(style: style) } label: {
                        VStack(spacing: 10) {
                            Arches(style: style, top: 12, step: 11, opening: 66)
                                .frame(height: 132)
                                .clipShape(.rect(cornerRadius: 18))
                                .overlay(alignment: .topLeading) { if style == new { NewMark().padding(10) } }
                                .overlay { if style == current { RoundedRectangle(cornerRadius: 23).strokeBorder(Look.accent, lineWidth: 3).padding(-6) } }
                            HStack(spacing: 6) {
                                Text(style.isFree && !plus ? String(localized: "\(style.name) (free)") : style.name).font(.ui(16.5, .semibold))
                                if style == current {
                                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Look.accent)
                                } else if locked {
                                    Image(systemName: "lock").font(.system(size: 13, weight: .semibold)).foregroundStyle(Look.quiet)
                                }
                            }
                            .foregroundStyle(Look.ink)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(style == new ? String(localized: "\(style.name), new") : style.name)
                    .accessibilityValue(locked ? "Part of Plus" : "")
                    .accessibilityAddTraits(style == current ? .isSelected : [])
                }
            }
            .padding(.top, 6)
            Note("Colors the app and your Home Screen widgets. The iPhone shows Lock Screen widgets in one color.")
        } footer: {
            Button("Done") { dismiss() }.buttonStyle(MainButton())
        }
        .sensoryFeedback(.selection, trigger: current)
        .onChange(of: picked) { load() }
        .alert("This photo can’t be opened", isPresented: $photoFailed) {} message: { Text("Please choose another one.") }
    }

    /// Everyone may try a photo. Without Plus the Plus page shows how it would look.
    private func photo(_ name: String?, plus: Bool) -> some View {
        CardGroup {
            PhotosPicker(selection: $picked, matching: .images) {
                HStack(spacing: 14) {
                    ZStack {
                        if let image = OwnPhoto.image(name, .widget) { Image(uiImage: image).resizable().scaledToFill() } else {
                            Look.page
                            Image(systemName: "photo").font(.system(size: 19, weight: .semibold)).foregroundStyle(Look.accent)
                        }
                    }
                    .frame(width: 46, height: 46).clipShape(.rect(cornerRadius: 11)).accessibilityHidden(true)
                    Text(name == nil ? "Your own photo" : "Change the photo").font(.ui(17.5, .semibold)).foregroundStyle(Look.ink)
                    Spacer(minLength: 8)
                    Image(systemName: plus ? "chevron.right" : "lock").font(.system(size: 14, weight: .semibold)).foregroundStyle(Look.quiet).accessibilityHidden(true)
                }
                .padding(.horizontal, 14).padding(.vertical, 9).contentShape(.rect)
                .overlay(alignment: .bottom) { if name != nil { Look.line.frame(height: 1) } }
            }
            .accessibilityLabel(name == nil ? "Your own photo" : "Change the photo").accessibilityValue(plus ? "" : "Part of Plus")
            if name != nil { Button { model.removePhoto() } label: { Row(title: "Remove the photo", symbol: nil, last: true) } }
        }
        .buttonStyle(.plain)
    }

    private func load() {
        guard let item = picked else { return }
        picked = nil
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            // Apple's photo page has to be gone before the Plus page can open.
            try? await Task.sleep(for: .milliseconds(700))
            guard let data, model.pick(photo: data) else { return photoFailed = true }
        }
    }
}

struct ReminderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    private enum Slot { case daily, night }
    /// The reminder for which the page explains the iPhone's question that comes next.
    @State private var explains: Slot?
    /// Set from the tap until the app knows the answer. Without it the switch would jump back, and iOS could count that as switching off.
    @State private var turningOn: Slot?

    static func date(_ minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    static func time(_ minutes: Int) -> String { date(minutes).formatted(date: .omitted, time: .shortened) }

    private func isOn(_ slot: Slot) -> Bool { slot == .daily ? model.inForce.reminderOn : model.inForce.nightReminderOn }

    var body: some View {
        let refused = model.remindersRefused && (isOn(.daily) || isOn(.night))
        Page(title: "Reminder") {
            card(.daily, "Remind me daily", refused: refused)
            card(.night, "And again at night", refused: refused)
            if explains != nil {
                VStack(alignment: .leading, spacing: 12) {
                    Text("A verse at your time").font(.ui(20, .bold)).foregroundStyle(Look.ink)
                    Text("Your iPhone will ask if Verse Archway may send notifications. The app sends only the ones you turn on here, with the verse in them.").font(.ui(16.5)).foregroundStyle(Look.quiet)
                    Button("Continue") {
                        let slot = explains ?? .daily
                        explains = nil
                        ask(slot)
                    }
                    .buttonStyle(MainButton())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20).background(.white, in: .rect(cornerRadius: 22))
            } else if refused {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "bell").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color(hex: 0x8F3A00))
                        .frame(width: 44, height: 44).background(Color(hex: 0xFFE6CF), in: .circle).accessibilityHidden(true)
                    Text("Notifications are off for Verse Archway").font(.ui(20, .bold)).foregroundStyle(Look.ink)
                    Text("Turn them on in iPhone Settings, then come back. Your widgets still change every day.").font(.ui(16.5)).foregroundStyle(Look.quiet)
                    Button("Open iPhone Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(MainButton())
                }
                .padding(20).background(.white, in: .rect(cornerRadius: 22))
            } else {
                Note("Only the verse at the times you pick. Nothing else, ever.")
            }
        }
        .onChange(of: model.turnOnNightReminder, initial: true) { _, wanted in
            guard wanted else { return }
            model.turnOnNightReminder = false
            turnOn(.night)
        }
    }

    private func card(_ slot: Slot, _ title: LocalizedStringKey, refused: Bool) -> some View {
        let on = isOn(slot) && !refused, locked = slot == .night && !model.plus.isActive
        return CardGroup {
            Toggle(isOn: Binding(get: { explains == slot || turningOn == slot || on }, set: { $0 ? turnOn(slot) : turnOff(slot) })) {
                HStack(spacing: 8) {
                    Text(title).font(.ui(19, .semibold)).foregroundStyle(Look.ink)
                    if locked { Image(systemName: "lock").font(.system(size: 14, weight: .semibold)).foregroundStyle(Look.quiet).accessibilityLabel("Part of Plus") }
                }
            }
            .tint(Look.accent).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 64)
            if on {
                DatePicker("Time", selection: Binding(get: { Self.date(slot == .daily ? model.choices.reminderMinutes : model.choices.nightReminderMinutes) }, set: { save($0, slot) }), displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity).frame(height: 160).clipped()
            }
        }
    }

    private func save(_ date: Date, _ slot: Slot) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date), minutes = (c.hour ?? 7) * 60 + (c.minute ?? 0)
        if slot == .daily { model.choices.reminderMinutes = minutes } else { model.choices.nightReminderMinutes = minutes }
    }

    private func turnOn(_ slot: Slot) {
        guard slot == .daily || model.plus.isActive else { return model.openPlus(for: .nightReminder) }
        turningOn = slot
        Task {
            let needsPermission = await model.reminderNeedsPermission()
            guard turningOn == slot else { return }
            if needsPermission {
                explains = slot
                turningOn = nil
            } else { ask(slot) }
        }
    }

    private func ask(_ slot: Slot) {
        turningOn = slot
        Task {
            await model.turnReminderOn(night: slot == .night)
            turningOn = nil
        }
    }

    private func turnOff(_ slot: Slot) {
        explains = nil
        turningOn = nil
        if slot == .daily { model.choices.reminderOn = false } else { model.choices.nightReminderOn = false }
    }
}
