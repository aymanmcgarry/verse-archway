import ArchwayCore
import SwiftUI

/// The topic and the light for each part of the day.
struct DayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        Page(title: "Your day") {
            CardGroup {
                ForEach(DayPart.allCases) { part in
                    Menu {
                        Picker(part.name, selection: $model.choices.dayTopics[part.rawValue]) {
                            ForEach(Topic.allCases) { Text($0.name).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Door(style: model.choices.dayLight ? part.style : model.choices.style).frame(width: 40, height: 50)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(part.name).font(.ui(17.5, .semibold)).foregroundStyle(Look.ink)
                                Text("From \(ReminderView.time(part.hour * 60))").font(.ui(14.5)).foregroundStyle(Look.quiet)
                            }
                            Spacer(minLength: 8)
                            Text(model.choices.dayTopics[part.rawValue].name).font(.ui(16, .semibold)).foregroundStyle(Look.accent).lineLimit(1).minimumScaleFactor(0.7)
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 15, weight: .semibold)).foregroundStyle(Look.quiet).accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10).contentShape(.rect)
                        .overlay(alignment: .bottom) { if part != .night { Look.line.frame(height: 1) } }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            CardGroup {
                Toggle(isOn: $model.choices.dayLight) { Text("Colors follow the day").font(.ui(17.5, .semibold)).foregroundStyle(Look.ink) }
                    .tint(Look.accent).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 58)
            }
            Note("Four verses a day, each at its time. The night verse stays until morning.")
        } footer: {
            Button("Done") { dismiss() }.buttonStyle(MainButton())
        }
        .buttonStyle(.plain)
    }
}

/// Four small doors in the light of morning, midday, evening and night.
struct DayDoors: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(DayPart.allCases) { Door(style: $0.style).frame(width: 30, height: 50) }
        }
        .accessibilityHidden(true)
    }
}
