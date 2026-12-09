import WidgetKit
import SwiftUI

struct WidgetLesson: Codable { let n: Int; let subject: String; let teacher: String?; let cab: String? }
struct ScheduleEntry: TimelineEntry { let date: Date; let group: String; let lessons: [WidgetLesson] }

struct Provider: TimelineProvider {
    private let defaults = UserDefaults(suiteName: "group.ru.moipary.ios")!
    func placeholder(in context: Context) -> ScheduleEntry { ScheduleEntry(date: .now, group: "Моя группа", lessons: [WidgetLesson(n: 1, subject: "Расписание загружается", teacher: nil, cab: nil)]) }
    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) { completion(read()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let now = Date(); completion(Timeline(entries: [read()], policy: .after(now.addingTimeInterval(900))))
    }
    private func read() -> ScheduleEntry {
        let group = defaults.string(forKey: "widgetGroup") ?? "Выберите группу"
        let lessons = (defaults.data(forKey: "todayLessons").flatMap { try? JSONDecoder().decode([WidgetLesson].self, from: $0) }) ?? []
        return ScheduleEntry(date: .now, group: group, lessons: lessons)
    }
}

struct ScheduleWidgetView: View {
    let entry: ScheduleEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text("Мои пары").font(.headline); Spacer(); Text(entry.group).font(.caption).foregroundStyle(.secondary) }
            if entry.lessons.isEmpty { Text("Пар нет").font(.subheadline) }
            else { ForEach(Array(entry.lessons.prefix(4).enumerated()), id: \.offset) { _, lesson in HStack { Text(lesson.n == 0 ? "РОВ" : "\(lesson.n)").bold().frame(width: 22, alignment: .leading); Text(lesson.subject).lineLimit(1); Spacer(); if let cab = lesson.cab { Text(cab).font(.caption).foregroundStyle(.secondary) } } } }
        }.padding()
    }
}

@main struct ScheduleWidget: Widget {
    let kind = "ScheduleWidget"
    var body: some WidgetConfiguration { StaticConfiguration(kind: kind, provider: Provider()) { ScheduleWidgetView(entry: $0) }.configurationDisplayName("Мои пары").description("Расписание выбранной группы").supportedFamilies([.systemSmall, .systemMedium]) }
}
