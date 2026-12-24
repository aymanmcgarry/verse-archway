import ArchwayCore
import SwiftUI

/// What Plus gains each month: what just opened and what is already on its way.
struct NewEachMonthView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let new = Addition.newThisMonth(at: model.today), coming = Addition.coming(after: model.today)
        Page(title: "New each month") {
            if let new { group("New this month", [new]) }
            if !coming.isEmpty { group("Coming", coming) }
            Note(coming.isEmpty
                ? "The next months arrive with an app update."
                : "Part of Plus. Each one opens on the first day of its month and stays in Plus.")
        }
    }

    private func group(_ title: LocalizedStringKey, _ items: [Addition]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.ui(17.5, .bold)).foregroundStyle(Look.ink).padding(.leading, 4).accessibilityAddTraits(.isHeader)
            CardGroup { ForEach(items) { AdditionRow(item: $0, last: $0.id == items.last?.id) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AdditionRow: View {
    let item: Addition
    let last: Bool

    var body: some View {
        HStack(spacing: 14) {
            Arches(style: item.style, top: 6, step: 5, opening: 22)
                .frame(width: 64, height: 64).clipShape(.rect(cornerRadius: 14)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.start().formatted(.dateTime.month(.wide).year())).font(.ui(14.5, .semibold)).foregroundStyle(Look.accent)
                Text("\(item.topic.name) topic").font(.ui(17.5, .semibold)).foregroundStyle(Look.ink)
                Text("\(VerseLibrary.shared.count(of: item.topic)) verses, and the \(item.style.name) style").font(.ui(15)).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .overlay(alignment: .bottom) { if !last { Look.line.frame(height: 1) } }
        .accessibilityElement(children: .combine)
    }
}

/// Opens the list from the Topics and Styles pages.
struct NewEachMonthLink: View {
    var body: some View {
        CardGroup {
            NavigationLink { NewEachMonthView() } label: { Row(title: "New each month", last: true) }.buttonStyle(.plain)
        }
    }
}

struct NewMark: View {
    var body: some View {
        Text("New").font(.ui(13, .bold)).foregroundStyle(Look.ink)
            .padding(.horizontal, 8).padding(.vertical, 2).background(.white, in: .capsule)
            .dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityHidden(true)
    }
}
