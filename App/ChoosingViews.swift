import ArchwayCore
import SwiftUI

struct TopicsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let choices = model.inForce, plus = model.plus.isActive, locked = !plus
        let new = Newest.topic
        Page(title: "Topics") {
            CardGroup {
                Button { model.pick(topic: nil) } label: {
                    Row(title: "Daily verse", value: String(localized: "Free"), symbol: choices.topic == nil ? "checkmark" : nil, last: true)
                }
                .accessibilityAddTraits(choices.topic == nil ? .isSelected : [])
            }
            // One tile per row when text is large, so names stay clear of the doors.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 13), count: textSize >= .xxLarge ? 1 : 2), spacing: 13) {
                ForEach(Topic.allCases) { topic in
                    Button { model.pick(topic: topic) } label: { TopicTile(topic: topic, locked: locked, selected: choices.topic == topic, isNew: topic == new) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(topic == new ? String(localized: "\(topic.name), new") : topic.name)
                        .accessibilityValue(locked ? "Part of Plus" : "")
                        .accessibilityAddTraits(choices.topic == topic ? .isSelected : [])
                }
            }
            CardGroup {
                if locked {
                    Button { model.openPlus() } label: { Row(title: "New verse", value: String(localized: "Once a day"), symbol: "lock", last: true) }
                } else if choices.topic == nil {
                    Row(title: "New verse", value: String(localized: "Once a day"), symbol: nil, last: true)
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
        .sensoryFeedback(.selection, trigger: choices.topic)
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

    var body: some View {
        let current = model.inForce.style, plus = model.plus.isActive
        let new = Newest.style
        Page(title: "Styles") {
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
                                Text(style.isFree && !plus ? String(localized: "\(style.name) (free)") : style.name).font(.ui(16.5, .semibold)).lineLimit(2).minimumScaleFactor(0.5)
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
    }
}

struct ReminderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    /// True while the page explains the iPhone's question that comes next.
    @State private var explains = false
    /// True from the tap until the app knows the answer. Without it the switch would jump back, and iOS could count that as switching off.
    @State private var isTurningOn = false

    static func date(_ minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    static func time(_ minutes: Int) -> String { date(minutes).formatted(date: .omitted, time: .shortened) }

    var body: some View {
        let on = model.inForce.reminderOn, refused = on && model.remindersRefused
        Page(title: "Reminder") {
            CardGroup {
                Toggle(isOn: Binding(get: { explains || isTurningOn || on && !refused }, set: { $0 ? turnOn() : turnOff() })) {
                    HStack(spacing: 8) {
                        Text("Remind me daily").font(.ui(19, .semibold)).foregroundStyle(Look.ink)
                        if !model.plus.isActive {
                            Image(systemName: "lock").font(.system(size: 14, weight: .semibold)).foregroundStyle(Look.quiet).accessibilityLabel("Part of Plus")
                        }
                    }
                }
                .tint(Look.accent).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 64)
            }
            if explains {
                VStack(alignment: .leading, spacing: 12) {
                    Text("A verse at your time").font(.ui(20, .bold)).foregroundStyle(Look.ink)
                    Text("Your iPhone will ask if Verse Archway may send notifications. The app sends one a day, with the verse in it.").font(.ui(16.5)).foregroundStyle(Look.quiet)
                    Button("Continue") {
                        explains = false
                        ask()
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
            } else if on {
                CardGroup {
                    DatePicker("Time", selection: Binding(get: { Self.date(model.choices.reminderMinutes) }, set: save), displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                }
                Note("One notification a day with the verse in it. Nothing else, ever.")
            } else {
                Note("One notification a day with the verse in it, at the time you pick.")
            }
        }
        .onChange(of: model.turnOnReminder, initial: true) { _, wanted in
            guard wanted else { return }
            model.turnOnReminder = false
            turnOn()
        }
    }

    private func save(_ date: Date) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        model.choices.reminderMinutes = (c.hour ?? 7) * 60 + (c.minute ?? 0)
    }

    private func turnOn() {
        guard model.plus.isActive else { return model.openPlus(for: .reminder) }
        isTurningOn = true
        Task {
            let needsPermission = await model.reminderNeedsPermission()
            guard isTurningOn else { return }
            if needsPermission {
                explains = true
                isTurningOn = false
            } else { ask() }
        }
    }

    private func ask() {
        isTurningOn = true
        Task {
            await model.turnReminderOn()
            isTurningOn = false
        }
    }

    private func turnOff() {
        explains = false
        isTurningOn = false
        model.choices.reminderOn = false
    }
}
